param([string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong', [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader")
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'))
try {
    foreach ($spec in @(@('GameManager','UpdateGameMap','System.Boolean'), @('PlayerData','get_CanUpdateMap','System.Boolean'), @('PlayerData','get_MapCount','System.Int32'), @('CollectableItemManager','IsInHiddenMode','System.Boolean'))) {
        $type = $assembly.MainModule.Types | Where-Object Name -eq $spec[0]
        $method = @($type.Methods | Where-Object { $_.Name -eq $spec[1] -and $_.Parameters.Count -eq 0 -and $_.ReturnType.FullName -eq $spec[2] })
        if ($method.Count -ne 1) { throw "Missing or changed native method: $($spec[0]).$($spec[1])" }
    }
    $gm = $assembly.MainModule.Types | Where-Object Name -eq 'GameManager'
    $update = $gm.Methods | Where-Object Name -eq 'UpdateGameMap'
    foreach ($name in 'UpdateGameMap', 'SetupMap') {
        if (!($update.Body.Instructions | Where-Object { $_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Name -eq 'GameMap' -and $_.Operand.Name -eq $name })) { throw "Native map update no longer calls GameMap.$name" }
    }
    Write-Host 'PASS: native quill ownership, map count, hidden mode and bench map refresh APIs.'
} finally { $assembly.Dispose() }
