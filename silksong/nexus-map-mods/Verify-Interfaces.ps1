param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
 [string[]]$PluginFiles=@('BonfireTeleport/BepInEx/plugins/BonfireTeleport.dll','BetterMap/BepInEx/plugins/BetterMap.dll'))
$ErrorActionPreference='Stop'
$stage=(Resolve-Path "$PSScriptRoot/../../build/silksong/nexus").Path
$core=Join-Path $GamePath 'BepInEx/core'
Add-Type -Path (Join-Path $core 'Mono.Cecil.dll')
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory($core)
$resolver.AddSearchDirectory((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed'))
$reader=[Mono.Cecil.ReaderParameters]::new()
$reader.AssemblyResolver=$resolver
$count=0
foreach($relative in $PluginFiles){
 $asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $stage $relative),$reader)
 try {
  foreach($reference in $asm.MainModule.GetMemberReferences()){
   $scope=$reference.DeclaringType.Scope.Name
   if($scope -match '^(mscorlib|System|netstandard)'){continue}
   if(!$reference.Resolve()){throw "Missing interface: $($asm.Name.Name) -> $($reference.FullName)"}
   $count++
  }
  Write-Host "PASS: $($asm.Name.Name) $($asm.Name.Version)"
 }finally{$asm.Dispose()}
}
Write-Host "Resolved $count external method/field references. Static compatibility only; gameplay still requires verification."
