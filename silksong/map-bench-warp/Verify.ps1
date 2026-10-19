param([string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong', [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader")
$ErrorActionPreference='Stop'
Add-Type -Path "$LoaderPath/BepInEx/core/Mono.Cecil.dll"
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed/Assembly-CSharp.dll'))
try{
 $menu=$asm.MainModule.Types|Where-Object Name -eq 'MapMarkerMenu'
 foreach($name in 'PlaceMarker','RemoveMarker','Update','Close'){
  $methods=@($menu.Methods|Where-Object Name -eq $name)
  if($methods.Count -ne 1 -or $methods[0].Parameters.Count -ne 0){throw "Map marker method changed: $name"}
 }
 foreach($name in 'placementBox','placementCursor','actionText'){
  if(!($menu.Fields|Where-Object Name -eq $name)){throw "Map marker field missing: $name"}
 }
 $gm=$asm.MainModule.Types|Where-Object Name -eq 'GameManager'
 foreach($name in 'get_inventoryFSM','SaveGame','LoadGame','RunContinueGame','PauseGameToggle','IsGamePaused'){
  if(!($gm.Methods|Where-Object Name -eq $name)){throw "Native warp API missing: $name"}
 }
 $room=$asm.MainModule.Types|Where-Object Name -eq 'GameMapScene'
 if (!($room.Methods|Where-Object { $_.Name -eq 'get_IsVisited' -and $_.ReturnType.FullName -eq 'System.Boolean' })) { throw 'Native map room visit API missing' }
 $pd=$asm.MainModule.Types|Where-Object Name -eq 'PlayerData'
 if(!($pd.Fields|Where-Object Name -eq 'scenesEncounteredBench')){throw 'Native encountered-bench records missing'}
 Write-Host 'PASS: map confirm/remove/cursor hooks, native inventory close, save/reload and legacy bench record APIs.'
}finally{$asm.Dispose()}
& "$PSScriptRoot/../bench-warp/Verify-Dependencies.ps1" -GamePath $GamePath

$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Resolve-Path "$PSScriptRoot/../../dist/silksong/map-bench-warp/SilksongMapBenchWarp.dll"))
try {
 $references=@($plugin.MainModule.GetMemberReferences())
 if ($references | Where-Object { $_.DeclaringType.Name -eq 'GameManager' -and $_.Name -eq 'LoadGameFromUI' }) { throw 'Unsafe title-menu reload reference remains.' }
 if ($references | Where-Object { $_.DeclaringType.Name -eq 'GameMap' -and $_.Name -eq 'HasMapForScene' }) { throw 'Current-room map gate would block visible destination pins.' }
 foreach ($name in 'LoadGame','RunContinueGame') {
  if (!($references | Where-Object { $_.DeclaringType.Name -eq 'GameManager' -and $_.Name -eq $name })) { throw "Missing repaired in-game reload call: $name" }
 }
 Write-Host 'PASS: compiled map warp uses in-game load/resume, with no title-menu reload call.'
} finally { $plugin.Dispose() }
