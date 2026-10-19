param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
Add-Type -Path (Join-Path $GamePath 'BepInEx/core/Mono.Cecil.dll')
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed/Assembly-CSharp.dll'))
try {
 $type=$asm.MainModule.Types | Where-Object Name -eq 'InventoryItemToolManager'
 $methods=@($type.Methods | Where-Object Name -eq 'CanChangeEquips')
 $location=@($methods | Where-Object {$_.Parameters.Count -eq 0})
 $typed=@($methods | Where-Object {$_.Parameters.Count -eq 2})
 if($location.Count -ne 1 -or $location[0].ReturnType.FullName -ne 'System.Boolean' -or !$location[0].HasBody){throw 'Equipment location interface changed'}
 $bench=@($location[0].Body.Instructions | Where-Object {$_.Operand -is [Mono.Cecil.FieldReference] -and $_.Operand.Name -eq 'atBench' -and $_.OpCode.Name -eq 'ldfld'})
 if($bench.Count -ne 1){throw 'Location method is not the expected bench check'}
 if($typed.Count -ne 1){throw 'Typed equipment validation interface changed'}
 $curse=@($typed[0].Body.Instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.Name -eq 'get_IsHeroCursed'})
 $delegate=@($typed[0].Body.Instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.Name -eq 'CanChangeEquips' -and $_.Operand.Parameters.Count -eq 0})
 if(!$curse.Count -or !$delegate.Count){throw 'Typed validation no longer preserves curse and delegates location checks'}
 $consumers=@($asm.MainModule.Types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions} | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Name -eq 'InventoryItemToolManager' -and $_.Operand.Name -eq 'CanChangeEquips' -and $_.Operand.Parameters.Count -eq 0})
 if($consumers.Count -lt 3){throw 'Equipment/crest consumer routes changed'}
 Write-Host "PASS: exact no-argument bench check; typed curse validation retained; $($consumers.Count) inventory/crest call sites."
}finally{$asm.Dispose()}
$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Resolve-Path "$PSScriptRoot/../../dist/silksong/equip-anywhere/SilksongEquipAnywhere.dll").Path)
try {
 $type=$plugin.MainModule.Types | Where-Object Name -eq 'EquipmentLocationCheck'
 $patch=@($type.CustomAttributes | Where-Object {$_.AttributeType.FullName -eq 'HarmonyLib.HarmonyPatch'})
 if($patch.Count -ne 1 -or $patch[0].ConstructorArguments.Count -ne 3 -or $patch[0].ConstructorArguments[2].Value.Count -ne 0){throw 'Patch must target only the no-argument overload'}
 $instructions=@($plugin.MainModule.Types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 $writes=@($instructions | Where-Object {$_.OpCode.Name -in @('stfld','stsfld') -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp'})
 if($writes.Count){throw 'Unexpected game field writes'}
 $postfix=$type.Methods | Where-Object Name -eq 'Postfix'
 $ops=@($postfix.Body.Instructions | Where-Object {$_.OpCode.Name -ne 'nop'} | ForEach-Object {$_.OpCode.Name})
 if(($ops -join ',') -ne 'ldarg.0,ldc.i4.1,stind.i1,ret'){throw 'Unexpected location result adjustment'}
 Write-Host 'PASS: only the location result is set true; no player bench flag, save or resource changes.'
}finally{$plugin.Dispose()}
