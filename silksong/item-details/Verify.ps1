param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
Add-Type -Path (Join-Path $GamePath 'BepInEx/core/Mono.Cecil.dll')
$managed=Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed'
$gameDll=Join-Path $managed 'Assembly-CSharp.dll'
$catalog=Get-Content -LiteralPath "$PSScriptRoot/catalog.json" -Raw | ConvertFrom-Json
if((Get-FileHash -LiteralPath $gameDll -Algorithm SHA256).Hash.ToLowerInvariant() -ne $catalog.game_assembly_sha256){throw 'Numeric catalog does not match game assembly'}
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory($managed)
$resolver.AddSearchDirectory((Join-Path $GamePath 'BepInEx/core'))
$params=[Mono.Cecil.ReaderParameters]::new()
$params.AssemblyResolver=$resolver
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly($gameDll,$params)
try {
 $getters=@('InventoryItemNail','InventoryItemTool','InventoryItemCollectable','InventoryToolCrest','InventoryItemBasic','InventoryItemHeartPieces','InventoryItemSpoolPieces','InventoryItemMaterium','CollectableRelicBoardItem','ShopItem')
 foreach($name in $getters) {
  $type=$asm.MainModule.Types | Where-Object Name -eq $name
  $getter=@($type.Methods | Where-Object Name -eq 'get_Description')
  if($getter.Count -ne 1 -or $getter[0].ReturnType.FullName -ne 'System.String' -or $getter[0].HasParameters){throw "Description interface changed: $name"}
 }
 $manager=$asm.MainModule.Types | Where-Object Name -eq 'InventoryItemManager'
 $reads=@($manager.Methods | Where-Object {$_.Name -eq 'SetDisplay' -and $_.HasBody} | ForEach-Object {$_.Body.Instructions} | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.Name -eq 'get_Description'})
 if(!$reads.Count){throw 'Native inventory no longer reads Description'}
 $fields=@{
  ToolItemStatesLiquid=@('bottleCost')
  CollectableItem=@('customMaxAmount','useQuestForCap')
  HeroControllerConfig=@('attackDuration','attackCooldownTime','attackRecoveryTime','quickAttackCooldownTime')
  InventoryItemBasic=@('description')
  DamageEnemies=@('damageAsset')
 }
 foreach($name in $fields.Keys){
  $type=$asm.MainModule.Types | Where-Object Name -eq $name
  foreach($field in $fields[$name]){if(!($type.Fields | Where-Object Name -eq $field)){throw "Read-only reflection field missing: $name.$field"}}
 }
 Write-Host "PASS: assembly fingerprint, $($getters.Count) description getters, native display consumer and reflection fields."
}finally{$asm.Dispose()}
function Get-AllTypes($types){foreach($type in $types){$type; Get-AllTypes $type.NestedTypes}}
$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Resolve-Path "$PSScriptRoot/../../dist/silksong/item-details/SilksongItemDetails.dll").Path,$params)
try {
 $types=@(Get-AllTypes $plugin.MainModule.Types)
 $instructions=@($types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 $writes=@($instructions | Where-Object { $_.OpCode.Name -in @('stfld','stsfld') -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' })
 $calls=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' -and ($_.Operand.Name -match '^set_|^Take|^DoDamage|^TryReplenish|^SetSaved|^Save|^Collect$|^Consume|^GetAmount$|^GetRandom')})
 if($writes.Count -or $calls.Count){throw 'Description plugin contains gameplay mutations or random-value sampling'}
 $refs=@($instructions | Where-Object {$_.Operand -is [Mono.Cecil.MemberReference] -and $_.Operand.DeclaringType -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp'} | ForEach-Object Operand | Sort-Object FullName -Unique)
 foreach($ref in $refs){if(!$ref.Resolve()){throw "Unresolved game API: $($ref.FullName)"}}
 $patches=@($types | ForEach-Object CustomAttributes | Where-Object {$_.AttributeType.FullName -eq 'HarmonyLib.HarmonyPatch'})
 if($patches.Count -ne 10){throw 'Unexpected description patch count'}
 Write-Host "PASS: $($refs.Count) game API references resolve; no gameplay writes, consumption, attacks, random sampling or saving calls (including nested types)."
}finally{$plugin.Dispose();$resolver.Dispose()}
& python "$PSScriptRoot/Test-Catalog.py"
if($LASTEXITCODE -ne 0){throw 'Catalog regression checks failed'}
