using System.Drawing;
using System.Numerics;
using System.Security.Cryptography;
using System.Text.Json;
using SoulsFormats;

const long WallEvent = 90005525;
const int Glow = 803300; // Game's looping treasure light, also used by common event 90005560.
const short FrontDummy = 950, BackDummy = 951;

if (args.Length < 2) throw new ArgumentException("Usage: RuneWallQol scan <extracted-game> | build <extracted-game> <current-regulation> <goods-paramdef> <output-mod>");
var root = Path.GetFullPath(args[1]);
var eventPath = Path.Combine(root, "event", "common_func.emevd.dcx");
var common = EMEVD.Read(eventPath);
var wall = common.Events.Single(e => e.ID == WallEvent);
// Exact game behavior: check the saved flag, await a hit, play animation 1, hide the wall.
// IF Player Is In World Type / IF Damage Type instruction IDs are validated below from the original.
if (wall.Instructions.Count != 8 ||
    wall.Instructions[0].Bank != 1003 || wall.Instructions[0].ID != 101 ||
    wall.Instructions[1].Bank != 3 || wall.Instructions[1].ID != 26 ||
    wall.Instructions[2].Bank != 3 || wall.Instructions[2].ID != 23 ||
    wall.Instructions[3].Bank != 0 || wall.Instructions[3].ID != 0 ||
    wall.Instructions[4].Bank != 2003 || wall.Instructions[4].ID is not (66 or 69) ||
    wall.Instructions[5].Bank != 2003 || wall.Instructions[5].ID != 18 ||
    wall.Instructions[7].Bank != 2005 || wall.Instructions[7].ID != 3 ||
    BitConverter.ToInt32(wall.Instructions[5].ArgData, 4) != 1 ||
    BitConverter.ToInt32(wall.Instructions[7].ArgData, 4) != 0 ||
    !wall.Parameters.Any(p => p.InstructionIndex == 2 && p.SourceStartByte == 4 && p.TargetStartByte == 4))
    throw new InvalidDataException("Illusory-wall event changed; refusing to patch.");

var models = new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
var walls = new List<object>();
var missingWalls = new List<object>();
var localScripts = new Dictionary<string,EMEVD>();
var localWallIds = new Dictionary<string,HashSet<long>>();
foreach (var path in Directory.EnumerateFiles(Path.Combine(root,"event"), "m*.emevd.dcx"))
{
    var script=EMEVD.Read(path);
    var localIds=script.Events.Where(IsLocalWall).Select(e=>e.ID).ToHashSet();
    var calls = script.Events.SelectMany(e => e.Instructions)
        .Where(i => i.Bank == 2000 && i.ArgData.Length >= 16 &&
          ((i.ID == 6 && BitConverter.ToInt32(i.ArgData,4) == WallEvent) ||
           (i.ID == 0 && localIds.Contains(BitConverter.ToInt32(i.ArgData,4))))).ToArray();
    if (calls.Length == 0) continue;
    var mapName = Path.GetFileName(path).Split('.')[0];
    if(localIds.Count>0) { localScripts[mapName]=script; localWallIds[mapName]=localIds; }
    var map = MSBE.Read(Path.Combine(root,"map","mapstudio",mapName + ".msb.dcx"));
    foreach (var call in calls)
    {
        var flag = BitConverter.ToUInt32(call.ArgData,8);
        var entity = BitConverter.ToUInt32(call.ArgData,12);
        var matches = map.Parts.Assets.Where(a => a.EntityID == entity).ToArray();
        if(matches.Length == 0)
        {
            // World-state variants (for example the Royal Capital) share event scripts.
            matches=Directory.EnumerateFiles(Path.Combine(root,"map","mapstudio"),mapName[..6]+"*.msb.dcx")
                .SelectMany(p=>MSBE.Read(p).Parts.Assets).Where(a=>a.EntityID == entity).ToArray();
        }
        if(matches.Length == 0) { missingWalls.Add(new {map=mapName,entity,flag}); continue; }
        if(matches.Select(a=>a.ModelName).Distinct().Count() != 1) throw new InvalidDataException($"Ambiguous wall model: {mapName}/{entity}");
        var asset = matches[0];
        models.Add(asset.ModelName.ToLowerInvariant());
        walls.Add(new { map = mapName, entity, flag, model = asset.ModelName, position = asset.Position.ToString() });
    }
}
if (models.Count == 0) throw new InvalidDataException("No illusory walls found.");
Console.WriteLine($"Illusory walls: {walls.Count}; models: {models.Count}");
Console.WriteLine($"Unused or unresolved wall calls: {missingWalls.Count}");
foreach (var model in models) Console.WriteLine(model);
if (args[0] == "scan") return;
if (args[0] != "build" || args.Length != 5) throw new ArgumentException("Invalid build arguments.");
var regulationPath = Path.GetFullPath(args[2]);
var output = Path.GetFullPath(args[4]);
if (Path.GetFullPath(regulationPath).Equals(Path.Combine(output,"regulation.bin"),StringComparison.OrdinalIgnoreCase))
    throw new ArgumentException("Output must not overwrite the source regulation.");
Directory.CreateDirectory(output);

// refId_default is a goods invocation reference, not an equipped passive trigger.
// Remove our earlier ineffective references; activation is supplied by GreatRuneAlways.dll.
var binder = SFUtil.DecryptERRegulation(regulationPath);
if (binder.Version != "11711000") throw new InvalidDataException($"Unsupported regulation {binder.Version}; expected 11711000.");
var goodsFile = binder.Files.Single(f => Path.GetFileName(f.Name.Replace('\\','/')) == "EquipParamGoods.param");
var originalHashes = binder.Files.ToDictionary(f => f.ID, f => SHA256.HashData(f.Bytes));
var goods = PARAM.Read(goodsFile.Bytes);
var def = PARAMDEF.XmlDeserialize(args[3]);
if (!goods.ApplyParamdefCarefully(def)) throw new InvalidDataException("Goods schema mismatch.");
var originalValues = goods.Rows.ToDictionary(r => r.ID, r => r.Cells.Select(c => JsonSerializer.Serialize(c.Value)).ToArray());
var effects = new Dictionary<int,int> { [191]=600,[192]=610,[193]=620,[194]=630,[195]=640,[196]=650 };
foreach (var (id,effect) in effects)
{
    var row = goods.Rows.Single(r => r.ID == id);
    if (Convert.ToInt32(row["goodsType"].Value) != 15 || Convert.ToInt32(row["refCategory"].Value) != 2)
        throw new InvalidDataException($"Unexpected rune goods {id}.");
    var existing = Convert.ToInt32(row["refId_default"].Value);
    if (existing != -1 && existing != effect) throw new InvalidDataException($"Rune {id} has a conflicting passive effect.");
    row["refId_default"].Value = -1;
    if (id == 196)
    {
        var secondary = Convert.ToInt32(row["refId_1"].Value);
        if (secondary != -1 && secondary != 651) throw new InvalidDataException("Malenia secondary passive conflicts.");
        row["refId_1"].Value = -1;
    }
}
goodsFile.Bytes = goods.Write();
var resultPath = Path.Combine(output,"regulation.bin");
SFUtil.EncryptERRegulation(resultPath,binder);
var verified = SFUtil.DecryptERRegulation(resultPath);
if (verified.Version != binder.Version || verified.Files.Count != binder.Files.Count) throw new InvalidDataException("Binder metadata changed.");
foreach (var f in verified.Files.Where(f => f.ID != goodsFile.ID))
    if (!SHA256.HashData(f.Bytes).SequenceEqual(originalHashes[f.ID])) throw new InvalidDataException($"Unrelated param changed: {f.Name}");
var checkGoods = PARAM.Read(verified.Files.Single(f=>f.ID == goodsFile.ID).Bytes);
checkGoods.ApplyParamdef(def);
if (checkGoods.Rows.Count != goods.Rows.Count) throw new InvalidDataException("Goods row count changed.");
foreach (var row in checkGoods.Rows)
    for (var index = 0; index < row.Cells.Count; index++)
    {
        var cell = row.Cells[index];
        var allowed = effects.ContainsKey(row.ID) && (cell.Def.InternalName == "refId_default" || (row.ID == 196 && cell.Def.InternalName == "refId_1"));
        if (allowed)
        {
            var value = -1;
            if (Convert.ToInt32(cell.Value) != value) throw new InvalidDataException("Rune effect verification failed.");
        }
        else if (JsonSerializer.Serialize(cell.Value) != originalValues[row.ID][index]) throw new InvalidDataException($"Unrelated goods cell changed: {row.ID}/{cell.Def.InternalName}");
    }

// Dedicated attachment points put the light on both faces, independently of the
// original asset's dummy IDs. Merely adding dummies has no effect on ordinary assets.
foreach (var model in models)
{
    var relative = Path.Combine("asset","aeg",model[..6],model + ".geombnd.dcx");
    var bnd = BND4.Read(Path.Combine(root,relative));
    var changed = 0;
    foreach (var file in bnd.Files.Where(f => f.Name.EndsWith(".flver",StringComparison.OrdinalIgnoreCase)))
    {
        var flver = FLVER2.Read(file.Bytes);
        var originalFlver = flver.Write();
        if (flver.Dummies.Any(d => d.ReferenceID == FrontDummy || d.ReferenceID == BackDummy))
            throw new InvalidDataException($"Marker dummies already exist: {model}");
        var min = flver.Header.BoundingBoxMin;
        var max = flver.Header.BoundingBoxMax;
        var center = (min+max)*0.5f;
        if (!float.IsFinite(center.X) || !float.IsFinite(center.Y) || !float.IsFinite(center.Z)) throw new InvalidDataException("Invalid model bounds.");
        var front = center;
        var back = center;
        if (max.X-min.X < max.Z-min.Z) { front.X=min.X-0.15f; back.X=max.X+0.15f; }
        else { front.Z=min.Z-0.15f; back.Z=max.Z+0.15f; }
        foreach(var (id,position) in new[] { (FrontDummy,front),(BackDummy,back) })
            flver.Dummies.Add(new FLVER.Dummy { ReferenceID=id, Position=position, Forward=Vector3.UnitZ, Upward=Vector3.UnitY, Color=Color.White });
        var dummyCount = flver.Dummies.Count;
        file.Bytes=flver.Write();
        var check=FLVER2.Read(file.Bytes);
        if(check.Dummies.Count != dummyCount || !check.Dummies.Any(d=>d.ReferenceID == FrontDummy) || !check.Dummies.Any(d=>d.ReferenceID == BackDummy)) throw new InvalidDataException("Marker model verification failed.");
        check.Dummies.RemoveAll(d=>d.ReferenceID == FrontDummy || d.ReferenceID == BackDummy);
        if(!check.Write().SequenceEqual(originalFlver)) throw new InvalidDataException($"Unrelated model data changed: {model}");
        changed++;
    }
    if(changed == 0) throw new InvalidDataException($"No FLVER in {model}.");
    var target=Path.Combine(output,relative);
    Directory.CreateDirectory(Path.GetDirectoryName(target)!);
    bnd.Write(target);
    if(BND4.Read(target).Files.Count != bnd.Files.Count) throw new InvalidDataException("Model binder verification failed.");
}

var originalEvents=common.Events.Where(e=>e.ID != WallEvent).ToDictionary(e=>e.ID,e=>EventFingerprint(e));
PatchWall(wall);
var newEventPath=Path.Combine(output,"event","common_func.emevd.dcx");
Directory.CreateDirectory(Path.GetDirectoryName(newEventPath)!);
common.Write(newEventPath);
var checkEvents=EMEVD.Read(newEventPath);
if(checkEvents.Events.Count != common.Events.Count || EventFingerprint(checkEvents.Events.Single(e=>e.ID==WallEvent)) != EventFingerprint(wall)) throw new InvalidDataException("Wall event readback failed.");
foreach(var e in checkEvents.Events.Where(e=>e.ID != WallEvent))
    if(EventFingerprint(e) != originalEvents[e.ID]) throw new InvalidDataException($"Unrelated event changed: {e.ID}");
foreach(var (name,script) in localScripts)
{
    var ids=localWallIds[name];
    var fingerprints=script.Events.Where(e=>!ids.Contains(e.ID)).ToDictionary(e=>e.ID,EventFingerprint);
    foreach(var e in script.Events.Where(e=>ids.Contains(e.ID))) PatchWall(e);
    var target=Path.Combine(output,"event",name+".emevd.dcx");
    script.Write(target);
    var readback=EMEVD.Read(target);
    if(readback.Events.Count != script.Events.Count) throw new InvalidDataException("Local event count changed.");
    foreach(var e in readback.Events)
    {
        var expected=ids.Contains(e.ID) ? EventFingerprint(script.Events.Single(s=>s.ID==e.ID)) : fingerprints[e.ID];
        if(EventFingerprint(e) != expected) throw new InvalidDataException($"Local event readback failed: {name}/{e.ID}");
    }
}
var report = new { regulationVersion=binder.Version, sourceRegulationSha256=Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(regulationPath))), runeGoods=effects, wallCount=walls.Count, modelCount=models.Count, markerSfx=Glow, walls, missingWalls, localWallIds, verified="Unrelated params, goods cells, model geometry and events unchanged; patched files read back successfully.", gameTested=false };
File.WriteAllText(Path.Combine(output,"verification.json"),JsonSerializer.Serialize(report,new JsonSerializerOptions {WriteIndented=true}));
Console.WriteLine($"Verified build: {output}");

static bool IsLocalWall(EMEVD.Event e) => e.Instructions.Count == 10 &&
    e.Instructions[0].Bank == 1003 && e.Instructions[0].ID == 101 &&
    e.Instructions[2].Bank == 3 && e.Instructions[2].ID == 23 &&
    e.Instructions[3].Bank == 3 && e.Instructions[3].ID == 3 &&
    e.Instructions[6].Bank == 2003 && e.Instructions[6].ID is 66 or 69 &&
    e.Instructions[7].Bank == 2003 && e.Instructions[7].ID == 18 && BitConverter.ToInt32(e.Instructions[7].ArgData,4)==1 &&
    e.Instructions[8].Bank == 1014 && e.Instructions[8].ID == 0 &&
    e.Instructions[9].Bank == 2005 && e.Instructions[9].ID == 3 && BitConverter.ToInt32(e.Instructions[9].ArgData,4)==0 &&
    e.Parameters.Any(p=>p.InstructionIndex==2 && p.SourceStartByte==4 && p.TargetStartByte==4);

static void PatchWall(EMEVD.Event wall)
{
var originalParameters=wall.Parameters.ToArray();
var deleteBefore=wall.Instructions.FindIndex(i=>i.Bank==2003 && i.ID is 66 or 69);
if(deleteBefore < 1) throw new InvalidDataException("Missing wall flag setter.");
// Insert after the saved-flag branch, and remove before starting the disappearance.
var newInstructions = new List<EMEVD.Instruction>();
var instructionMap = new Dictionary<int,int>();
for (var index=0;index<wall.Instructions.Count;index++)
{
    if(index == 1)
    {
        foreach(var dummy in new[] {FrontDummy,BackDummy})
        {
            var targetIndex=newInstructions.Count;
            newInstructions.Add(new EMEVD.Instruction(2006,4,new object[] {0,(int)dummy,Glow}));
            wall.Parameters.Add(new EMEVD.Parameter(targetIndex,0,4,4) {UnkID=100+dummy});
        }
    }
    if(index == deleteBefore) newInstructions.Add(new EMEVD.Instruction(2006,5,new object[] {0,1}));
    instructionMap[index]=newInstructions.Count;
    newInstructions.Add(wall.Instructions[index]);
}
// The new substitutions already have final indexes; remap the originals only.
foreach(var p in originalParameters) p.InstructionIndex=instructionMap[(int)p.InstructionIndex];
wall.Parameters.Add(new EMEVD.Parameter(instructionMap[deleteBefore]-1,0,4,4) {UnkID=1052});
wall.Instructions=newInstructions;
}

static string EventFingerprint(EMEVD.Event e) => JsonSerializer.Serialize(new {e.ID,e.RestBehavior,e.Name,instructions=e.Instructions.Select(i=>new{i.Bank,i.ID,i.Layer,args=Convert.ToHexString(i.ArgData)}),parameters=e.Parameters.Select(p=>new {p.InstructionIndex,p.TargetStartByte,p.SourceStartByte,p.ByteCount,p.UnkID})});
