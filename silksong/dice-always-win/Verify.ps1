param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
& python "$PSScriptRoot/Verify-Scene.py" --game-path $GamePath
if($LASTEXITCODE -ne 0){throw 'Dice scene verification failed'}
Add-Type -Path (Join-Path $GamePath 'BepInEx/core/Mono.Cecil.dll')
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed'))
$resolver.AddSearchDirectory((Join-Path $GamePath 'BepInEx/core'))
$parameters=[Mono.Cecil.ReaderParameters]::new()
$parameters.AssemblyResolver=$resolver
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed/Assembly-CSharp.dll'),$parameters)
try {
 $type=$asm.MainModule.Types | Where-Object FullName -eq 'HutongGames.PlayMaker.Actions.BoolTest'
 $method=@($type.Methods | Where-Object Name -eq 'OnEnter')
 if($method.Count -ne 1 -or $method[0].HasParameters -or $method[0].ReturnType.FullName -ne 'System.Void'){throw 'BoolTest interface changed'}
 foreach($field in @('boolVariable','isTrue')){if(!($type.Fields | Where-Object Name -eq $field)){throw "BoolTest field changed: $field"}}
}finally{$asm.Dispose()}
$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Resolve-Path "$PSScriptRoot/../../dist/silksong/dice-always-win/SilksongDiceAlwaysWin.dll").Path,$parameters)
try {
 $instructions=@($plugin.MainModule.Types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 $refs=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MemberReference] -and $_.Operand.DeclaringType -and $_.Operand.DeclaringType.Scope.Name -in @('Assembly-CSharp','PlayMaker')} | ForEach-Object Operand | Sort-Object FullName -Unique)
 foreach($ref in $refs){if(!$ref.Resolve()){throw "Unresolved API: $($ref.FullName)"}}
 $forbidden=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' -and $_.Operand.Name -match 'AddGeo|TakeGeo|Save|AddCurrency|TakeCurrency|SetPlayerData|SetState'})
 if($forbidden.Count){throw 'Unexpected direct money, save or state-jump call'}
 Write-Host "PASS: BoolTest.OnEnter signature and $($refs.Count) game/PlayMaker references; native payout preserved."
}finally{$plugin.Dispose();$resolver.Dispose()}
