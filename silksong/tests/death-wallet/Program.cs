using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Reflection.Emit;
using HarmonyLib;
using ModLab.Silksong;
class Program {
static List<CodeInstruction> Patch(List<CodeInstruction> code) => ((IEnumerable<CodeInstruction>)typeof(KeepWalletOnDeath).GetMethod("Transpiler",BindingFlags.NonPublic|BindingFlags.Static).Invoke(null,new object[]{code})).ToList();
static void Assert(bool ok,string name) {if(!ok)throw new Exception(name);Console.WriteLine("PASS: "+name);}
static List<CodeInstruction> Raw() => new(){ new(OpCodes.Ldfld,typeof(PlayerData).GetField("geo")), new(OpCodes.Stfld,typeof(PlayerData).GetField("geo")),new(OpCodes.Stfld,typeof(PlayerData).GetField("geo"))};
static List<CodeInstruction> Prepatched(){var c=new List<CodeInstruction>{new(OpCodes.Ldstr,"geo"),new(OpCodes.Callvirt,typeof(PlayerData).GetMethod("GetInt"))}; foreach(var op in new[]{OpCodes.Ldloc_0,OpCodes.Ldloc_S}){c.Add(new(OpCodes.Ldstr,"geo"));c.Add(new(op,op==OpCodes.Ldloc_S? (object)(byte)4:null));c.Add(new(OpCodes.Callvirt,typeof(PlayerData).GetMethod("SetInt")));}return c;}
static void Main(){
var raw=Patch(Raw());Assert(raw.Count(x=>x.opcode==OpCodes.Call)==3,"original game death wallet accesses patched");
var input=Prepatched(); var label=new DynamicMethod("label",typeof(void),Type.EmptyTypes).GetILGenerator().DefineLabel();input[1].labels.Add(label);
input.Add(new(OpCodes.Ldstr,"other"));input.Add(new(OpCodes.Callvirt,typeof(PlayerData).GetMethod("GetInt")));var result=Patch(input);
Assert(result.Count(x=>x.opcode==OpCodes.Call)==3,"Prepatcher getter and both setter forms patched");
Assert(result[1].labels.Contains(label),"branch targets preserved");
Assert(result.Last().opcode==OpCodes.Callvirt,"unrelated PlayerData access preserved");
var data=new PlayerData{geo=123};foreach(var x in result.Where(x=>x.opcode==OpCodes.Call)){var m=(MethodInfo)x.operand;object value=m.Name.Contains("Transfer")?m.Invoke(null,new object[]{data,"geo"}):m.Invoke(null,new object[]{data,"geo",0});if(m.Name.Contains("Transfer"))Assert((int)value==0,"death transfer is zero");}
Assert(data.geo==123,"death setters preserve wallet");
try{Patch(new());throw new Exception("missing guard");}catch(TargetInvocationException e)when(e.InnerException is InvalidOperationException){Console.WriteLine("PASS: changed IL rejected");}
}
}
