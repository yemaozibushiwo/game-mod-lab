param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader"
)
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assemblyPath = Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($assemblyPath)
try {
    $hero = $assembly.MainModule.Types | Where-Object Name -eq 'HeroController'
    $method = @($hero.Methods | Where-Object Name -eq 'TakeDamage')
    if ($method.Count -ne 1 -or $method[0].Parameters.Count -ne 5) { throw 'Hero damage method changed.' }
    $types = @('UnityEngine.GameObject', 'GlobalEnums.CollisionSide', 'System.Int32', 'GlobalEnums.HazardType', 'GlobalEnums.DamagePropertyFlags')
    for ($i = 0; $i -lt 5; $i++) {
        if ($method[0].Parameters[$i].ParameterType.FullName -ne $types[$i]) { throw "Damage parameter $i changed." }
    }
    $body = $method[0].Body.Instructions
    $anchors = @()
    $healthCalls = @()
    $modifierCalls = @()
    for ($i = 0; $i -lt $body.Count; $i++) {
        $operand = $body[$i].Operand
        if ($operand -isnot [Mono.Cecil.MethodReference]) { continue }
        if ($operand.Name -eq 'SetAllowNailChargingWhileRelinquished') { $anchors += $i }
        if ($operand.Name -eq 'TakeHealth') { $healthCalls += $i }
        if ($operand.Name -eq 'get_BarbedWireDamageTakenMultiplier') { $modifierCalls += $i }
    }
    if ($anchors.Count -ne 1 -or $anchors[0] -lt 2 -or
        $body[$anchors[0]-2].OpCode.Code -ne 'Ldarg_0' -or $body[$anchors[0]-1].OpCode.Code -ne 'Ldc_I4_0') {
        throw 'Post-modifier damage insertion anchor changed.'
    }
    if ($healthCalls.Count -ne 1 -or $healthCalls[0] -le $anchors[0] -or
        $modifierCalls.Count -ne 1 -or $modifierCalls[0] -ge $anchors[0]) {
        throw 'Damage modifier/health deduction order changed.'
    }
    Write-Host 'PASS: five-argument damage method; insertion after damage multiplier and before health deduction.'
    Write-Host "Game assembly SHA256: $((Get-FileHash $assemblyPath).Hash)"
} finally { $assembly.Dispose() }
