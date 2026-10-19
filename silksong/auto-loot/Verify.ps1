param(
    [string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong',
    [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader"
)
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assemblyPath = Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($assemblyPath)
try {
    $currency = $assembly.MainModule.Types | Where-Object Name -eq 'CurrencyObjectBase'
    if (!$currency) { throw 'CurrencyObjectBase missing.' }
    $magnet = @($currency.Methods | Where-Object Name -eq 'MagnetToolIsEquipped')
    if ($magnet.Count -ne 1 -or $magnet[0].ReturnType.FullName -ne 'System.Boolean' -or
        $magnet[0].Parameters.Count -ne 0 -or $magnet[0].IsStatic) {
        throw 'MagnetToolIsEquipped signature changed.'
    }
    $awake = @($currency.Methods | Where-Object Name -eq 'Awake')
    if ($awake.Count -ne 1 -or $awake[0].Parameters.Count -ne 0 -or $awake[0].IsStatic) {
        throw 'CurrencyObjectBase.Awake signature changed.'
    }
    $range = $currency.Fields | Where-Object Name -eq 'magnetToolRange'
    if (!$range -or $range.FieldType.FullName -ne 'AlertRange' -or $range.IsStatic) {
        throw 'magnetToolRange field changed.'
    }
    foreach ($name in @('GeoControl', 'ShellShard')) {
        $type = $assembly.MainModule.Types | Where-Object Name -eq $name
        if (!$type -or $type.BaseType.Name -ne 'CurrencyObject`1') {
            throw "$name currency inheritance changed."
        }
    }
    $getter = $currency.NestedTypes | Where-Object Name -like '<Getter>*'
    $moveNext = $getter.Methods | Where-Object Name -eq 'MoveNext'
    $rangeUses = @($moveNext.Body.Instructions | Where-Object {
        $_.Operand -is [Mono.Cecil.FieldReference] -and $_.Operand.Name -eq 'magnetToolRange'
    })
    if (!$moveNext -or $rangeUses.Count -eq 0) { throw 'Native Getter range logic changed.' }
    Write-Host 'PASS: magnet method, Awake, range field, currency classes, native Getter range usage.'
    Write-Host "Game assembly SHA256: $((Get-FileHash $assemblyPath -Algorithm SHA256).Hash)"
} finally {
    $assembly.Dispose()
}
