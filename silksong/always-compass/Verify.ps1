param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader"
)
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assemblyPath = Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($assemblyPath)
try {
    $map = $assembly.MainModule.Types | Where-Object Name -eq 'GameMap'
    $method = @($map.Methods | Where-Object Name -eq 'PositionCompassAndCorpse')
    if ($method.Count -ne 1 -or $method[0].Parameters.Count -ne 0 -or $method[0].IsStatic) {
        throw 'Map positioning method signature changed.'
    }
    $calls = @($method[0].Body.Instructions | Where-Object {
        $_.Operand -is [Mono.Cecil.MethodReference] -and $_.OpCode.Code -in @('Call', 'Callvirt')
    })
    $equipment = @($calls | Where-Object {
        $_.Operand.Name -eq 'get_IsEquipped' -and $_.Operand.DeclaringType.Name -eq 'ToolBase'
    })
    if ($equipment.Count -ne 1 -or $equipment[0].Operand.ReturnType.FullName -ne 'System.Boolean') {
        throw 'Expected exactly one ToolBase.IsEquipped compass check.'
    }
    foreach ($name in @('get_CompassTool', 'UpdateCurrentScene', 'IsLostInAbyssPreMap', 'GetCorpsePosition')) {
        if (@($calls | Where-Object {$_.Operand.Name -eq $name}).Count -ne 1) {
            throw "Expected native map call missing or ambiguous: $name."
        }
    }
    Write-Host 'PASS: compass-only equipment check, scene update, special-area guard and corpse positioning calls.'
    Write-Host "Game assembly SHA256: $((Get-FileHash $assemblyPath).Hash)"
} finally { $assembly.Dispose() }
