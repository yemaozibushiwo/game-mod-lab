param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader"
)
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assemblyPath = Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($assemblyPath)
try {
    $health = $assembly.MainModule.Types | Where-Object Name -eq 'HealthManager'
    foreach ($name in @('hp', 'initHp')) {
        $field = $health.Fields | Where-Object Name -eq $name
        if (!$field -or $field.FieldType.FullName -ne 'System.Int32' -or $field.IsStatic) {
            throw "HealthManager.$name field changed."
        }
    }
    $damage = @($health.Methods | Where-Object Name -eq 'TakeDamage')
    if ($damage.Count -ne 1 -or $damage[0].Parameters.Count -ne 1 -or
        $damage[0].Parameters[0].ParameterType.Name -ne 'HitInstance') {
        throw 'HealthManager.TakeDamage signature changed.'
    }
    foreach ($name in @('get_SendDamageTo', 'EnumerateActiveEnemies', 'HasTakenDamage')) {
        if (!($health.Methods | Where-Object Name -eq $name)) { throw "HealthManager.$name missing." }
    }
    $title = $assembly.MainModule.Types | Where-Object FullName -eq 'HutongGames.PlayMaker.Actions.DisplayBossTitle'
    if (!($title.Methods | Where-Object {$_.Name -eq 'OnEnter' -and $_.Parameters.Count -eq 0}) -or
        !($title.Fields | Where-Object Name -eq 'bossTitle')) { throw 'Boss title API changed.' }
    $controller = $assembly.MainModule.Types | Where-Object Name -eq 'BossSceneController'
    if (!($controller.Fields | Where-Object Name -eq 'bosses') -or
        !($controller.Methods | Where-Object Name -eq 'get_BossHealthLookup')) { throw 'Boss registry API changed.' }
    Write-Host 'PASS: health fields, damage hook, shared-health routing, enemy enumeration, boss title and registry APIs.'
    Write-Host "Game assembly SHA256: $((Get-FileHash $assemblyPath).Hash)"
} finally { $assembly.Dispose() }
