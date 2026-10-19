using System.Security.Cryptography;
using SoulsFormats;

// Offline dashboard: prove that dropping the map override preserves every other param.
if (args.Length == 3 && args[0] == "--verify-map-only")
{
    var active = SFUtil.DecryptERRegulation(args[1]);
    var baseline = SFUtil.DecryptERRegulation(args[2]);
    if (active.Version != baseline.Version || active.Files.Count != baseline.Files.Count)
        throw new InvalidDataException("Regulation versions or file counts differ.");
    int maps = 0;
    foreach (var file in active.Files)
    {
        var original = baseline.Files.Single(f => f.ID == file.ID && f.Name == file.Name);
        if (Path.GetFileName((file.Name ?? "").Replace('\\', '/')) == "WorldMapPointParam.param")
        {
            maps++;
            if (PARAM.Read(file.Bytes).Rows.Count <= PARAM.Read(original.Bytes).Rows.Count)
                throw new InvalidDataException("Expected added map markers.");
        }
        else if (!file.Bytes.SequenceEqual(original.Bytes))
            throw new InvalidDataException($"Unrelated param differs: {file.Name}");
    }
    if (maps != 1) throw new InvalidDataException("Expected exactly one map param.");
    Console.WriteLine("Verified: only WorldMapPointParam differs; baseline is safe for map-off.");
    return 0;
}

if (args.Length != 3)
{
    Console.Error.WriteLine("Usage: MergeNativeMap <current-regulation.bin> <merged-WorldMapPointParam.param> <output-regulation.bin>");
    return 2;
}

var currentPath = Path.GetFullPath(args[0]);
var mapPath = Path.GetFullPath(args[1]);
var outputPath = Path.GetFullPath(args[2]);
if (string.Equals(currentPath, outputPath, StringComparison.OrdinalIgnoreCase))
    throw new ArgumentException("Output must not overwrite the current regulation.bin.");

var current = SFUtil.DecryptERRegulation(currentPath);
var mapFiles = current.Files.Where(f =>
    Path.GetFileName((f.Name ?? "").Replace('\\', '/')).Equals("WorldMapPointParam.param", StringComparison.OrdinalIgnoreCase)).ToArray();
if (mapFiles.Length != 1) throw new InvalidDataException($"Expected one map param, found {mapFiles.Length}.");

var mapFile = mapFiles[0];
var originalMap = PARAM.Read(mapFile.Bytes);
var mergedBytes = File.ReadAllBytes(mapPath);
var mergedMap = PARAM.Read(mergedBytes);
if (originalMap.ParamType != mergedMap.ParamType ||
    originalMap.ParamdefDataVersion != mergedMap.ParamdefDataVersion ||
    originalMap.DetectedSize != mergedMap.DetectedSize)
    throw new InvalidDataException("The map param schema does not match the current game.");
if (mergedMap.Rows.Count <= originalMap.Rows.Count)
    throw new InvalidDataException("No map markers were added.");
var originalIds = originalMap.Rows.Select(r => r.ID).ToHashSet();
var mergedIds = mergedMap.Rows.Select(r => r.ID).ToArray();
if (mergedIds.Distinct().Count() != mergedIds.Length || originalIds.Except(mergedIds).Any())
    throw new InvalidDataException("Merged map rows are missing originals or contain duplicate IDs.");

var originalHashes = current.Files.ToDictionary(f => f.ID, f => SHA256.HashData(f.Bytes));
var originalVersion = current.Version;
mapFile.Bytes = mergedBytes;
SFUtil.EncryptERRegulation(outputPath, current);

var verified = SFUtil.DecryptERRegulation(outputPath);
if (verified.Version != originalVersion || verified.Files.Count != current.Files.Count)
    throw new InvalidDataException("Binder version or file count changed during repack.");
foreach (var file in verified.Files)
{
    if (file.ID == mapFile.ID) continue;
    if (!SHA256.HashData(file.Bytes).SequenceEqual(originalHashes[file.ID]))
        throw new InvalidDataException($"Unrelated param changed: {file.Name}");
}
var verifiedMap = verified.Files.Single(f => f.ID == mapFile.ID);
if (!SHA256.HashData(verifiedMap.Bytes).SequenceEqual(SHA256.HashData(mergedBytes)))
    throw new InvalidDataException("Map param changed during repack.");

Console.WriteLine($"Version: {verified.Version}");
Console.WriteLine($"Binder files: {verified.Files.Count}");
Console.WriteLine($"Map rows: {originalMap.Rows.Count} -> {mergedMap.Rows.Count}");
Console.WriteLine($"Output SHA256: {Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(outputPath)))}");
return 0;
