param([string]$GamePath='D:\SteamLibrary\steamapps\common\Hollow Knight Silksong')
$ErrorActionPreference='Stop'
Add-Type -Path (Join-Path $GamePath 'BepInEx/core/Mono.Cecil.dll')
$asm=[Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $GamePath 'Hollow Knight Silksong_Data/Managed/Assembly-CSharp.dll'))
try {
 $types=@($asm.MainModule.Types)+@($asm.MainModule.Types | ForEach-Object NestedTypes)
 $shop=$types | Where-Object FullName -eq 'ShopItem'
 $getter=@($shop.Methods | Where-Object Name -eq 'get_Cost')
 if($getter.Count -ne 1 -or $getter[0].ReturnType.FullName -ne 'System.Int32'){throw 'ShopItem.Cost changed'}
 $purchase=$shop.Methods | Where-Object Name -eq 'SetPurchased'
 if(!($purchase.Body.Instructions | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.FullName -eq $getter[0].FullName})){throw 'Purchase no longer reads ShopItem.Cost'}
 $simple=@($types | Where-Object {$_.Interfaces.InterfaceType.FullName -contains 'ISimpleShopItem'})
 if($simple.Count -ne 3){throw 'Simple shop implementations changed; inspect before installation'}
 foreach($type in $simple){
  $method=@($type.Methods | Where-Object Name -eq 'GetCost')
  if($method.Count -ne 1 -or $method[0].ReturnType.FullName -ne 'System.Int32'){throw 'Simple shop cost changed'}
 }
 foreach($pair in @(@('ShopItemStats','SetItem','ShopItem','get_Cost'),@('SimpleShopItemDisplay','SetItem','ISimpleShopItem','GetCost'),@('SimpleShopMenu','ConfirmYes','ISimpleShopItem','GetCost'))){
  $type=$types | Where-Object FullName -eq $pair[0]
  $reads=@($type.Methods | Where-Object { $_.HasBody -and $_.Name -eq $pair[1] } | ForEach-Object {$_.Body.Instructions} | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.FullName -eq $pair[2] -and $_.Operand.Name -eq $pair[3]})
  if(!$reads.Count){throw "Price consumer changed: $($pair[0])"}
 }
 Write-Host 'PASS: native shop getter, three simple-shop cost implementations and display/payment consumers.'
}finally{$asm.Dispose()}
