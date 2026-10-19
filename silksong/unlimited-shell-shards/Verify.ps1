param([string]$GamePath = 'D:\SteamLibrary\steamapps\common\Hollow Knight Silksong', [string]$LoaderPath = "$PSScriptRoot\..\..\build\silksong\loader")
$ErrorActionPreference = 'Stop'
Add-Type -Path "$LoaderPath\BepInEx\core\Mono.Cecil.dll"
$assembly = [Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll'))
try {
    $gameplay = $assembly.MainModule.Types | Where-Object Name -eq 'Gameplay'
    $cap = @($gameplay.Methods | Where-Object Name -eq 'GetCurrencyCap')
    if ($cap.Count -ne 1 -or !$cap[0].IsStatic -or $cap[0].Parameters.Count -ne 1 -or $cap[0].Parameters[0].Name -ne 'type' -or $cap[0].Parameters[0].ParameterType.Name -ne 'CurrencyType' -or $cap[0].ReturnType.FullName -ne 'System.Int32') { throw 'Currency cap interface changed.' }
    $pd = $assembly.MainModule.Types | Where-Object Name -eq 'PlayerData'
    $add = @($pd.Methods | Where-Object Name -eq 'AddShards')
    if ($add.Count -ne 1 -or $add[0].Parameters.Count -ne 1 -or $add[0].Parameters[0].Name -ne 'amount' -or $add[0].Parameters[0].ParameterType.FullName -ne 'System.Int32') { throw 'Shard addition interface changed.' }
    $calls = @($add[0].Body.Instructions | Where-Object { $_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Name -eq 'Gameplay' -and $_.Operand.Name -eq 'GetCurrencyCap' })
    if ($calls.Count -ne 1 -or $calls[0].Previous.OpCode.Code -ne 'Ldc_I4_1') { throw 'AddShards no longer reads the shard cap.' }
    $currency = $assembly.MainModule.Types | Where-Object Name -eq 'CurrencyType'
    $shard = $currency.Fields | Where-Object Name -eq 'Shard'
    if ($shard.Constant -ne 1) { throw 'Shard enum value changed.' }
    $counter = $assembly.MainModule.Types | Where-Object Name -eq 'CurrencyCounter'
    if (!($counter.Methods | Where-Object Name -eq 'OnEnable')) { throw 'Counter enable hook missing.' }
    foreach ($field in @(@('currencyType','CurrencyType'),@('limitTextMesh','TextBridge'))) {
        $f = @($counter.Fields | Where-Object Name -eq $field[0])
        if ($f.Count -ne 1 -or $f[0].FieldType.Name -ne $field[1]) { throw 'Counter fields changed.' }
    }
    Write-Host 'PASS: shard-only cap API, native addition cap, counter and limit text hooks.'
} finally { $assembly.Dispose() }
