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
    $iterator = @($hero.NestedTypes | Where-Object Name -like '<Die>d__*')
    if ($iterator.Count -ne 1) { throw 'Death iterator missing or ambiguous.' }
    $moveNext = $iterator[0].Methods | Where-Object Name -eq 'MoveNext'
    $accesses = @($moveNext.Body.Instructions | Where-Object {
        $_.Operand -is [Mono.Cecil.FieldReference] -and
        $_.Operand.DeclaringType.FullName -eq 'PlayerData' -and $_.Operand.Name -eq 'geo'
    })
    $reads = @($accesses | Where-Object {$_.OpCode.Code -eq 'Ldfld'})
    $writes = @($accesses | Where-Object {$_.OpCode.Code -eq 'Stfld'})
    if ($reads.Count -ne 1 -or $writes.Count -ne 2) {
        throw 'Death wallet IL changed: expected one geo read and two writes.'
    }
    $poolWrites = @($moveNext.Body.Instructions | Where-Object {
        $_.OpCode.Code -eq 'Stfld' -and $_.Operand -is [Mono.Cecil.FieldReference] -and
        $_.Operand.DeclaringType.FullName -eq 'PlayerData' -and $_.Operand.Name -eq 'HeroCorpseMoneyPool'
    })
    if ($poolWrites.Count -ne 1) { throw 'Death cocoon money assignment changed.' }
    Write-Host 'PASS: death iterator, one wallet read, two wallet writes, one cocoon money assignment.'
    Write-Host "Game assembly SHA256: $((Get-FileHash $assemblyPath).Hash)"
} finally { $assembly.Dispose() }
