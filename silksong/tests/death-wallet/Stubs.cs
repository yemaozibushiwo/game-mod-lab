using System;
namespace BepInEx {
[AttributeUsage(AttributeTargets.Class)] public class BepInPlugin:Attribute { public BepInPlugin(string a,string b,string c){} }
public class BaseUnityPlugin { public Config Config=new Config(); public Log Logger=new Log(); }
public class Config { public Entry<T> Bind<T>(string a,string b,T c,string d)=>new Entry<T>{Value=c}; }
public class Entry<T>{public T Value;}
public class Log {public void LogInfo(string x){} public void LogError(string x){} }
}
public class PlayerData { public int geo; public int GetInt(string key)=>geo; public void SetInt(string key,int value){geo=value;} }
public class HeroController {}
