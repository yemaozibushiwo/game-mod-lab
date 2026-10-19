$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../../build/silksong/benchwarp-packages").Path
$core=Join-Path $root 'BepInExPack/BepInExPack/BepInEx/core'
foreach($dll in 'BepInEx.dll','Mono.Cecil.dll','Mono.Cecil.Rocks.dll','MonoMod.Utils.dll') {Add-Type -Path (Join-Path $core $dll)}
[AppDomain]::CurrentDomain.add_AssemblyResolve([ResolveEventHandler]{ param($sender,$eventArgs) $name=([Reflection.AssemblyName]::new($eventArgs.Name)).Name; return [AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { $_.GetName().Name -eq $name } | Select-Object -First 1 })
Add-Type -Path (Join-Path $root 'silksong_modding-SilksongPrepatcher-1.3.0/patchers/SilksongPrepatcher.dll')
$managed='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong\Hollow Knight Silksong_Data\Managed'
$flags=[Reflection.BindingFlags]'NonPublic,Static'
[BepInEx.Paths].GetField('<ManagedPath>k__BackingField',$flags).SetValue($null,$managed)
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory($managed)
$resolver.AddSearchDirectory($core)
$params=[Mono.Cecil.ReaderParameters]::new();$params.AssemblyResolver=$resolver
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $managed 'Assembly-CSharp.dll'),$params)
$patcher=[SilksongPrepatcher.Patchers.PlayerDataPatcher.PlayerDataPatcher]::new()
$contextType=$patcher.GetType().Assembly.GetType('SilksongPrepatcher.Patchers.PlayerDataPatcher.PatchingContext')
$context=[Activator]::CreateInstance($contextType, [object[]]@($asm))
$method=$patcher.GetType().GetMethod('PatchMethod',[Reflection.BindingFlags]'NonPublic,Instance')
$hero=$asm.MainModule.Types|Where-Object Name -eq 'HeroController'
$death=($hero.NestedTypes|Where-Object Name -like '<Die>d__*').Methods|Where-Object Name -eq 'MoveNext'
$compass=($asm.MainModule.Types|Where-Object Name -eq 'GameMap').Methods|Where-Object Name -eq 'PositionCompassAndCorpse'
$damage=$hero.Methods|Where-Object Name -eq 'TakeDamage'
foreach($target in @($death,$compass,$damage)) {
    $args2=[object[]]@($target.PSObject.BaseObject,$context.PSObject.BaseObject,0,0)
    $null=$method.Invoke($patcher,$args2)
    Write-Host "Actual Prepatcher transformed $($target.Name): $($args2[2]) accesses, $($args2[3]) missed"
}
$body=$death.Body.Instructions
$reads=0;$writes=0
for($i=0;$i -lt $body.Count;$i++) {
 if($body[$i].Operand -isnot [Mono.Cecil.MethodReference]) {continue}
 if($body[$i].Operand.DeclaringType.Name -ne 'PlayerData'){continue}
 if($body[$i].Operand.Name -eq 'GetInt' -and $i -ge 1 -and $body[$i-1].Operand -eq 'geo'){$reads++}
 if($body[$i].Operand.Name -eq 'SetInt' -and $i -ge 2 -and $body[$i-2].Operand -eq 'geo' -and $body[$i-1].OpCode.Code.ToString().StartsWith('Ldloc')){$writes++}
}
if($reads -ne 1 -or $writes -ne 2){throw "Prepatched death shape differs: $reads/$writes"}
$compassCalls=@($compass.Body.Instructions|Where-Object { $_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Name -eq 'ToolBase' -and $_.Operand.Name -eq 'get_IsEquipped' })
if($compassCalls.Count -ne 1){throw 'Compass hook changed after prepatcher'}
$anchors=@($damage.Body.Instructions|Where-Object { $_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.Name -eq 'SetAllowNailChargingWhileRelinquished' })
if($anchors.Count -ne 1 -or $anchors[0].Previous.OpCode.Code -ne 'Ldc_I4_0' -or $anchors[0].Previous.Previous.OpCode.Code -ne 'Ldarg_0'){throw 'Enemy damage hook changed after prepatcher'}
Write-Host 'PASS: actual Prepatcher retains expected death, compass and enemy damage hook shapes.'
$asm.Dispose()


