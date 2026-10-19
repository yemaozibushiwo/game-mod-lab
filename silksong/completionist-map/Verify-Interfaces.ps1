$ErrorActionPreference='Stop'
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
$stage=(Resolve-Path 'build/silksong/completionist-map/package/CompletionistMap').Path
Add-Type -Path "$game/BepInEx/core/Mono.Cecil.dll"
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
foreach($directory in @($stage,"$game/BepInEx/core","$game/Hollow Knight Silksong_Data/Managed")){$resolver.AddSearchDirectory($directory)}
$reader=[Mono.Cecil.ReaderParameters]::new();$reader.AssemblyResolver=$resolver
$count=0;$failures=@()
foreach($file in @('CompletionistMapMod.dll')){
 $assembly=[Mono.Cecil.AssemblyDefinition]::ReadAssembly("$stage/$file",$reader)
 foreach($reference in $assembly.MainModule.GetMemberReferences()){
  if($reference.DeclaringType -is [Mono.Cecil.ArrayType]){continue}
  if($reference.DeclaringType.Scope.Name -match '^(mscorlib|System|netstandard)'){continue}
  try{if(!$reference.Resolve()){throw 'Not resolved'};$count++}catch{$failures+="$file : $($reference.FullName) : $_"}
 }
 $assembly.MainModule.Types | Where-Object { $_.CustomAttributes.AttributeType.Name -contains 'BepInPlugin' } | ForEach-Object { $_.CustomAttributes | Where-Object {$_.AttributeType.Name -match 'BepInPlugin|BepInDependency'} | ForEach-Object { "$file : $($_.AttributeType.Name) : $($_.ConstructorArguments.Value -join ', ')" } }
 $assembly.Dispose()
}
"Resolved $count references; failures $($failures.Count)"
$failures
if($failures.Count){exit 1}



