using System;
using ModLab.Silksong;
class Program {
static void Check(int current,int input,int expected){var actual=ShardPolicy.LimitAddition(current,input);if(actual!=expected)throw new Exception($"{current}+{input}: {actual} != {expected}");if(input>0 && (long)current+actual>int.MaxValue)throw new Exception("overflow");}
static void Main(){Check(999,10,10);Check(1000000,30,30);Check(int.MaxValue-2,10,2);Check(int.MaxValue,1,0);Check(0,int.MaxValue,int.MaxValue);Check(100,0,0);Check(100,-1,-1);Console.WriteLine("PASS: 7 shard addition cases, including integer boundary and ordinary additions.");}
}
