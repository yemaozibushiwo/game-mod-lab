$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$game='D:/SteamLibrary/steamapps/common/Hollow Knight Silksong'
Add-Type -Path "$game/BepInEx/core/Mono.Cecil.dll"
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
foreach($dir in @("$game/BepInEx/core","$game/Hollow Knight Silksong_Data/Managed","$game/BepInEx/plugins/CompletionistMap","$root/dist/silksong/completionist-map-zh")){$resolver.AddSearchDirectory($dir)}
$reader=[Mono.Cecil.ReaderParameters]::new();$reader.AssemblyResolver=$resolver
$original=[Mono.Cecil.AssemblyDefinition]::ReadAssembly("$game/BepInEx/plugins/CompletionistMap/CompletionistMapMod.dll",$reader)
$plugin=[Mono.Cecil.AssemblyDefinition]::ReadAssembly("$root/dist/silksong/completionist-map-zh/SilksongCompletionistMapZh.dll",$reader)
function AllTypes($items){foreach($type in $items){$type;AllTypes $type.NestedTypes}}
try{
 if((Get-FileHash "$game/BepInEx/plugins/CompletionistMap/CompletionistMapMod.dll").Hash -ne 'A3A5B5918B7BF43708FF8675925A8B0E1299EA4355D8BFF861BC38CEE3A1DF1A'){throw 'Unexpected original mod version'}
 $count=0
 foreach($ref in $plugin.MainModule.GetMemberReferences()){
  if($ref.DeclaringType -is [Mono.Cecil.ArrayType] -or $ref.DeclaringType.Scope.Name -match '^(mscorlib|System|netstandard)'){continue}
  if(!$ref.Resolve()){throw "Unresolved: $($ref.FullName)"};$count++
 }
 $types=@(AllTypes $original.MainModule.Types)
 $targets=@{
  'Yorai.CompletionistMap.SimpleMapFilter'=@('get_DisplayNameSingle','get_DisplayNameCategory')
  'Yorai.CompletionistMap.Menu.MapOptionsUI'=@('Build','CreateTextPanel','CreateHoverText','RequestDisplay')
  'Yorai.CompletionistMap.Utils'=@('CreateText')
  'Yorai.CompletionistMap.MapMarkerHoverFeature'=@('UpdateTextFor')
  'Yorai.CompletionistMap.ModOptions'=@('Load')
 }
 foreach($name in $targets.Keys){
  $type=$types | Where-Object FullName -eq $name
  foreach($method in $targets[$name]){if(!($type.Methods | Where-Object Name -eq $method)){throw "Missing target: $name.$method"}}
 }
 $icons=@($types | Where-Object {$_.Interfaces.InterfaceType.FullName -contains 'Yorai.CompletionistMap.MapIcon.IMapIcon'})
 foreach($icon in $icons){if(!($icon.Methods | Where-Object {$_.Name -eq 'get_Localized' -and $_.ReturnType.FullName -eq 'System.String'})){throw "No readable label: $($icon.FullName)"}}
 $body=@(AllTypes $plugin.MainModule.Types | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 $categoryTargets=($plugin.MainModule.Types | Where-Object Name -eq 'CategoryLabels').Methods | Where-Object Name -eq 'TargetMethods'
 # Iterator code lives in a generated nested type, so inspect the entire category patch type.
 $categoryCode=@(AllTypes @($plugin.MainModule.Types | Where-Object Name -eq 'CategoryLabels') | ForEach-Object Methods | Where-Object HasBody | ForEach-Object {$_.Body.Instructions})
 if($categoryCode | Where-Object {$_.OpCode.Name -eq 'ldstr' -and $_.Operand -eq 'DisplayNameCategory'}){throw 'Internal category names must not be patched'}
 $writes=@($body | Where-Object {$_.OpCode.Name -in @('stfld','stsfld') -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp'})
 $mutations=@($body | Where-Object {$_.Operand -is [Mono.Cecil.MethodReference] -and $_.Operand.DeclaringType.Scope.Name -eq 'Assembly-CSharp' -and $_.Operand.Name -match '^(set_|Save|Collect|Consume|Take|SetPlayerData|DoDamage)'})
 if($writes.Count -or $mutations.Count){throw 'Translation contains gameplay mutations'}
 $fontPatch=($plugin.MainModule.Types | Where-Object Name -eq 'ChinesePinFont').Methods | Where-Object Name -eq 'Postfix'
 if(($fontPatch.Parameters | Where-Object Name -eq '__result').ParameterType.FullName -ne 'System.Object'){throw 'TMP runtime rename requires an object result parameter'}
 if($plugin.MainModule.AssemblyReferences.Name -contains 'Unity.TextMeshPro'){throw 'Do not statically bind the font adapter to a renamed TMP assembly'}
 $hover=($types | Where-Object FullName -eq 'Yorai.CompletionistMap.Menu.MapOptionsUI').Methods | Where-Object Name -eq 'RequestDisplay'
 if(($hover.Parameters.Name -join ',') -ne 'requestMaker,text'){throw 'Category hover signature changed'}
 $journalType=[Mono.Cecil.AssemblyDefinition]::ReadAssembly("$game/Hollow Knight Silksong_Data/Managed/Assembly-CSharp.dll",$reader)
 try{foreach($field in @('_instance','recordList')){if(!(($journalType.MainModule.Types | Where-Object Name -eq 'EnemyJournalManager').Fields | Where-Object Name -eq $field)){throw "Journal lookup field missing: $field"}}}finally{$journalType.Dispose()}
 $filterType=$types | Where-Object FullName -eq 'Yorai.CompletionistMap.MapFilters'
 $labels=Get-Content "$PSScriptRoot/Labels.cs" -Raw
 $cctor=($filterType.Methods | Where-Object Name -eq '.cctor').Body.Instructions
 $categories=@()
 for($i=0;$i -lt $cctor.Count;$i++){
  if($cctor[$i].OpCode.Name -eq 'newobj' -and $cctor[$i].Operand.DeclaringType.Name -eq 'SimpleMapFilter'){
   $key=[string]$cctor[$i-1].Operand
   if(!$labels.Contains('"'+$key+'",')){throw "Missing category translation: $key"}
   $categories+=$key
  }
 }
 if($categories.Count -ne 36){throw 'Category coverage changed'}
 $bindings=@(Select-String -Path "$PSScriptRoot/NativeNames.generated.cs" -Pattern '^  \{ ').Count
 if($bindings -ne 244){throw 'Native item mapping count changed'}
 "PASS: $count external references, $($icons.Count) icon getters, all 36 categories, 244 native-name bindings; no game-state writes or mutation calls."
}finally{$plugin.Dispose();$original.Dispose();$resolver.Dispose()}
