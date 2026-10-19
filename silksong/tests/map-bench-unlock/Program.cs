using System;
using ModLab.Silksong;
class Program {
static void Check(bool expected,bool visible,bool locked,bool plugin,bool room,bool encounter,bool current,string name){if(BenchUnlockPolicy.IsEligible(visible,locked,plugin,room,encounter,current)!=expected)throw new Exception(name);Console.WriteLine("PASS: "+name);}
static void Main(){
Check(true,true,false,false,true,false,false,"legacy explored room unlocks without encounter/plugin records");
Check(false,true,false,false,false,false,false,"unexplored room does not unlock");
Check(false,true,true,true,true,true,true,"explicit lock takes priority over all records");
Check(false,false,false,true,true,true,true,"hidden bench cannot be selected");
Check(true,true,false,true,false,false,false,"previous plugin visit remains valid");
Check(true,true,false,false,false,true,false,"encounter record remains valid");
Check(true,true,false,false,false,false,true,"current respawn remains valid");
}
}
