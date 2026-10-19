$ErrorActionPreference='Stop'
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
Add-Type -Path "$game/BepInEx/core/Mono.Cecil.dll"
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
foreach($dir in @((Resolve-Path 'build/silksong/completionist-map/package/CompletionistMap').Path,"$game/BepInEx/core","$game/Hollow Knight Silksong_Data/Managed")){$resolver.AddSearchDirectory($dir)}
$reader=[Mono.Cecil.ReaderParameters]::new();$reader.AssemblyResolver=$resolver
function Types($items){foreach($type in $items){$type;Types $type.NestedTypes}}
$verified=0
foreach($file in @('CompletionistMapMod')){
 $asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly("build/silksong/completionist-map/package/CompletionistMap/$file.dll",$reader)
 foreach($type in (Types $asm.MainModule.Types)){
  $baseType=$null;$baseName=$null
  foreach($attr in ($type.CustomAttributes | Where-Object {$_.AttributeType.FullName -eq 'HarmonyLib.HarmonyPatch'})){
   foreach($arg in $attr.ConstructorArguments){if($arg.Value -is [Mono.Cecil.TypeReference]){$baseType=$arg.Value};if($arg.Type.FullName -eq 'System.String'){$baseName=[string]$arg.Value}}
  }
  foreach($method in $type.Methods){
   $target=$baseType;$name=$baseName;$hasPatch=$false
   foreach($attr in $method.CustomAttributes){
    if($attr.AttributeType.FullName -eq 'HarmonyLib.HarmonyPatch'){
     $hasPatch=$true
     foreach($arg in $attr.ConstructorArguments){if($arg.Value -is [Mono.Cecil.TypeReference]){$target=$arg.Value};if($arg.Type.FullName -eq 'System.String'){$name=[string]$arg.Value}}
    }
   }
   if($target -and $name -and ($hasPatch -or $method.Name -match '^(Prefix|Postfix|Transpiler)$')){
    $resolved=$target.Resolve();$names=@($name,"get_$name","set_$name")
    if(!($resolved.Methods | Where-Object {$_.Name -in $names})){throw "Missing patch target $target.$name"}
    $verified++
   }
  }
 }
 $asm.Dispose()
}
"Verified $verified named Harmony patch targets"


