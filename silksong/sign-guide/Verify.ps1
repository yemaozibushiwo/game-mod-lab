param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
& python "$PSScriptRoot/Verify-Catalog.py"
if($LASTEXITCODE -ne 0){throw 'Sign catalog validation failed'}
Add-Type -Path (Join-Path $GamePath 'BepInEx/core/Mono.Cecil.dll')
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed'))
$resolver.AddSearchDirectory((Join-Path $GamePath 'BepInEx/core'))
$parameters=[Mono.Cecil.ReaderParameters]::new()
$parameters.AssemblyResolver=$resolver
$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Resolve-Path "$PSScriptRoot/../../dist/silksong/sign-guide/SilksongSignGuide.dll").Path,$parameters)
try {
 $instructions=@($plugin.MainModule.Types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 $refs=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MemberReference] -and $_.Operand.DeclaringType -and ($_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' -or $_.Operand.DeclaringType.Scope.Name -like 'UnityEngine*')} | ForEach-Object Operand | Sort-Object FullName -Unique)
 foreach($ref in $refs){if(!$ref.Resolve()){throw "Unresolved API: $($ref.FullName)"}}
 $writes=@($instructions | Where-Object {$_.OpCode.Name -in @('stfld','stsfld') -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp'})
 $calls=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' -and $_.Operand.Name -match '^set_|Save|SetState|Pause|Take|AddCurrency'})
 if($writes.Count -or $calls.Count){throw 'Unexpected gameplay or menu state mutation'}
 $resources=@($plugin.MainModule.Resources | Where-Object Name -like 'ModLab.Signs.*.png')
 if($resources.Count -ne 20){throw 'Expected 20 embedded sign pictures'}
 Write-Host "PASS: $($refs.Count) game/Unity references resolve; 20 embedded pictures; no game or menu state writes."
}finally{$plugin.Dispose();$resolver.Dispose()}
