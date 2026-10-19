param([string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
$cache=(Resolve-Path "$PSScriptRoot/../../build/silksong/benchwarp-packages").Path
$core=Join-Path $cache 'BepInExPack/BepInExPack/BepInEx/core'
Add-Type -Path (Join-Path $core 'Mono.Cecil.dll')
$packages=Get-Content "$PSScriptRoot/packages.lock.json" -Raw|ConvertFrom-Json
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory($core)
$resolver.AddSearchDirectory((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed'))
$files=@();$names=@{}
foreach($pkg in $packages){foreach($f in $pkg.files){if(!$f.source.EndsWith('.dll') -or !$f.target.StartsWith('BepInEx/')){continue};$path=Join-Path (Join-Path $cache $pkg.folder) $f.source;$files+=$path;$resolver.AddSearchDirectory((Split-Path $path -Parent));$meta=[Mono.Cecil.AssemblyDefinition]::ReadAssembly($path);$names[$meta.Name.Name]=$true;$meta.Dispose()}}
$params2=[Mono.Cecil.ReaderParameters]::new();$params2.AssemblyResolver=$resolver
$checked=0
foreach($path in $files){
 $asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly($path,$params2)
 try{
  if ($asm.Name.Name -notin @('Benchwarp','Silksong.ModMenu','Silksong.DataManager','UnityHelper','AssetHelper','AssetHelperLib','Silksong.FsmUtil','Silksong.I18N','PrepatcherPlugin','SilksongPrepatcher')) { continue }
  foreach($reference in $asm.MainModule.GetTypeReferences()){
   $scope=$reference.Scope.Name
   if(!$names.ContainsKey($scope)){continue}
   if(!$reference.Resolve()){throw "Missing type: $($asm.Name.Name) -> $($reference.FullName)"}
   $checked++
  }
  foreach($reference in $asm.MainModule.GetMemberReferences()){
   $scope=$reference.DeclaringType.Scope.Name
   if(!$names.ContainsKey($scope)){continue}
   if(!$reference.Resolve()){throw "Missing method/field: $($asm.Name.Name) -> $($reference.FullName)"}
   $checked++
  }
 }finally{$asm.Dispose()}
}
Write-Host "PASS: $checked cross-package type/method/field references resolved against the pinned payloads."


