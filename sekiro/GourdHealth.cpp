#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstdarg>
#include <atomic>
#include <cstring>
#include <algorithm>
#include "MinHook.h"
#include "pool_math.h"

using P=uintptr_t;
static P imageBase;
static HANDLE logHandle=INVALID_HANDLE_VALUE;
static wchar_t iniPath[MAX_PATH];
static std::atomic<bool> enabled{true}, stopRequested{false};
static std::atomic<int> diagnosticCommand{0};
static thread_local int recursion=0;
static int bonus=0;
static P activeData=0, activePlayer=0;
static bool sawDeath=false, pendingRest=false;
static unsigned stableFrames=0;
static int lastCharges=-1;
static ULONGLONG pendingSince=0;
static bool debugCommands=false;

template<class T> static T rd(P a,T fallback={}){
 __try{return a>=0x10000?*reinterpret_cast<T*>(a):fallback;}
 __except(EXCEPTION_EXECUTE_HANDLER){return fallback;}
}
template<class T> static bool wr(P a,T v){
 __try{if(a<0x10000)return false;*reinterpret_cast<T*>(a)=v;return true;}
 __except(EXCEPTION_EXECUTE_HANDLER){return false;}
}
static void log(const char* fmt,...){
 if(logHandle==INVALID_HANDLE_VALUE)return;
 char b[1200];SYSTEMTIME t;GetLocalTime(&t);
 int n=snprintf(b,sizeof(b),"%02u:%02u:%02u ",t.wHour,t.wMinute,t.wSecond);
 va_list args;va_start(args,fmt);vsnprintf(b+n,sizeof(b)-n-2,fmt,args);va_end(args);
 strcat_s(b,"\r\n");DWORD done;WriteFile(logHandle,b,DWORD(strlen(b)),&done,nullptr);
}
static P player(){P w=rd<P>(imageBase+0x3d7a1e0);return w?rd<P>(w+0x88):0;}
static P chrData(P p){P m=rd<P>(p+0x1ff8);return m?rd<P>(m+0x18):0;}
static P gameData(){P g=rd<P>(imageBase+0x3d5aac0);return g?rd<P>(g+8):0;}
static P gourdQuantity(){
 P pg=gameData();if(!pg)return 0;
 P inv=rd<P>(pg+0x5b0);if(!inv)return 0;
 P list=rd<P>(inv+0x18);int used=rd<int>(inv+0x20,-1), capacity=rd<int>(inv+0x14,-1);
 if(!list||used<0||used>0xc00||capacity<used||capacity>0xc00)return 0;
 int found=0;
 for(int i=0;i<capacity&&found<used;++i){P item=list+16ull*i;uint32_t id=rd<uint32_t>(item+4,0xffffffff);
  if(id==0x40000bb8)return item+8;
  if(id!=0xffffffff)++found;
 }
 return 0;
}
static P paramRow(int idx,int id){
 P repo=rd<P>(imageBase+0x3d978b0);if(!repo)return 0;
 P a=rd<P>(repo+0x78+0x48ull*idx);a=a?rd<P>(a+0x70):0;a=a?rd<P>(a+0x70):0;
 if(!a)return 0;int count=rd<uint16_t>(a+10);if(count<=0||count>60000)return 0;
 int lo=0,hi=count-1;
 while(lo<=hi){int mid=(lo+hi)/2;P e=a+0x40+24ull*mid;int key=rd<int>(e,-1);
  if(key==id){uint32_t off=rd<uint32_t>(e+8);return off>0x40&&off<0x10000000?a+off:0;}
  if(key<id)lo=mid+1;else hi=mid-1;
 }return 0;
}
static bool healing(P p,float& percent,int& points,float& multiplier){
 P goods=paramRow(3,3000);if(!goods)return false;
 P effect=paramRow(15,rd<int>(goods,-1));if(!effect)return false;
 percent=-float(rd<int>(effect+0x2f0));points=-rd<int>(effect+0x2f4);multiplier=1;
 P mgr=rd<P>(p+0x11d0);P node=mgr?rd<P>(mgr+8):0;
 for(int i=0;node&&i<256;++i){
  if(!(rd<uint32_t>(node+0x1c)&0x800c0003u)){
   P row=rd<P>(node+0x60);if(row)multiplier*=rd<float>(row+0x300,1.f);
  }
  P next=rd<P>(node+0x70);if(next==node)return false;node=next;
 }
 return !node&&std::isfinite(multiplier)&&percent>0&&points>=0;
}
using Recalc=void(*)(P,bool);static Recalc originalRecalc;
using Flat=int(*)(P);static Flat originalFlat;
using Rest=bool(*)(P,int);static Rest originalRest;
using Copy=void(*)(P,P);static Copy originalCopy;
using SetMax=void(*)(P,int);static SetMax originalSetMax;

static void syncSavedStats(P cd){
 // These are the game's normal current/max HP fields. Base HP at +0x20 is untouched.
 P pg=gameData();if(pg&&cd){wr<int>(pg+0x18,rd<int>(cd+0x130));wr<int>(pg+0x1c,rd<int>(cd+0x134));}
}
static void clearPool(P cd,const char* why){
 int old=bonus;bonus=0;
 if(cd){++recursion;originalRecalc(cd,false);--recursion;syncSavedStats(cd);}
 if(old)log("CLEAR reason=%s oldBonus=%d",why,old);
}
static bool convertNow(P cd,const char* why){
 P p=player(),q=gourdQuantity();int n=q?rd<int>(q,-1):-1;
 if(!p||!cd||!q||n<0||n>10||rd<int>(cd+0x130)<=0)return false;
 if(n==0){pendingRest=false;return true;}
 float percent=0,multiplier=0;int points=0;
 if(!healing(p,percent,points,multiplier))return false;
 int nativeMax=rd<int>(cd+0x134)-bonus;
 int nativeHp=std::min(rd<int>(cd+0x130),nativeMax);
 auto c=gourd::convert(nativeMax,nativeHp,n,percent,points,multiplier);
 if(c.charges!=n||c.bonus<=0)return false;
 // Run on the game thread, with the stack kept intact at quantity zero.
 if(!wr<int>(q,0))return false;
 bonus=c.bonus;activeData=cd;activePlayer=p;
 ++recursion;originalRecalc(cd,false);--recursion;
 wr<int>(cd+0x130,std::min(c.hp,rd<int>(cd+0x134)));
 syncSavedStats(cd);pendingRest=false;sawDeath=false;
 log("CONVERT reason=%s base=%d charges=%d percent=%.4f multiplier=%.4f perCharge=%d bonus=%d HP=%d/%d gourd=%d",why,nativeMax,n,percent,multiplier,c.perCharge,bonus,rd<int>(cd+0x130),rd<int>(cd+0x134),rd<int>(q));
 return true;
}
static int hookedFlat(P m){
 int n=originalFlat(m);P p=player();
 if(enabled.load(std::memory_order_relaxed)&&p&&m==rd<P>(p+0x11d0))n+=bonus;
 return n;
}
static void hookedRecalc(P cd,bool healDifference){
 P p=player();if(!p||cd!=chrData(p)||recursion){originalRecalc(cd,healDifference);return;}
 if(activeData&&activeData!=cd){bonus=0;pendingRest=false;sawDeath=false;log("Player instance changed; clearing stale pool");}
 activeData=cd;activePlayer=p;
 int hp=rd<int>(cd+0x130);
 if(!enabled.load(std::memory_order_relaxed)){
  if(bonus)clearPool(cd,"disabled");originalRecalc(cd,healDifference);return;
 }
 if(hp<=0){if(bonus)clearPool(cd,"death");sawDeath=true;pendingRest=false;}
 originalRecalc(cd,healDifference);
 if(sawDeath&&rd<int>(cd+0x130)>0){sawDeath=false;convertNow(cd,"resurrection");}
 if(pendingRest&&rd<int>(cd+0x130)>0){
  P q=gourdQuantity();int n=q?rd<int>(q,-1):-1;
  stableFrames=n==lastCharges?stableFrames+1:0;lastCharges=n;
  if(stableFrames>=3&&GetTickCount64()-pendingSince>=150){
   if(!convertNow(cd,"rest")&&GetTickCount64()-pendingSince>5000){pendingRest=false;log("Rest conversion skipped: data unavailable; no charges consumed");}
  }
 }
 if(bonus)syncSavedStats(cd);
 if(debugCommands){int command=diagnosticCommand.exchange(0);
  if(command==1){log("DEBUG rest");clearPool(cd,"debug rest");++recursion;originalRest(p,100);--recursion;pendingRest=true;pendingSince=GetTickCount64();lastCharges=-1;stableFrames=0;}
  else if(command==2){log("DEBUG subtract 100 HP");wr<int>(cd+0x130,std::max(1,rd<int>(cd+0x130)-100));syncSavedStats(cd);}
 }
}
static bool hookedRest(P p,int n){
 if(p!=player()||!enabled.load())return originalRest(p,n);
 P cd=chrData(p);clearPool(cd,"rest begin");
 ++recursion;bool result=originalRest(p,n);--recursion;
 pendingRest=true;pendingSince=GetTickCount64();stableFrames=0;lastCharges=-1;
 log("REST returned=%d remaining=%d HP=%d/%d",result,rd<int>(gourdQuantity(),-1),rd<int>(cd+0x130),rd<int>(cd+0x134));
 return result;
}
static void hookedCopy(P cd,P pg){
 if(pg&&pg==gameData()&&enabled.load()){
  int baseHp=rd<int>(pg+0x20),savedMax=rd<int>(pg+0x1c),savedHp=rd<int>(pg+0x18);
  int q=rd<int>(gourdQuantity(),-1);
  // Vanilla does not provide positive max-HP buffs; only restore a plausible spent-gourd pool.
  // A zero HP save never restores spent healing. Refill events replace, rather than add to, this pool.
  bonus=(q==0&&baseHp>=1&&savedMax>baseHp&&savedMax<=baseHp*11&&savedHp>0)?savedMax-baseHp:0;
  activeData=cd;activePlayer=player();pendingRest=false;sawDeath=savedHp<=0;
  log("LOAD base=%d savedHP=%d/%d charges=%d restoredBonus=%d",baseHp,savedHp,savedMax,q,bonus);
 }
 originalCopy(cd,pg);
}
static void hookedSetMax(P cd,int n){
 if(cd==chrData(player())&&bonus>0&&enabled.load()){
  int effective=rd<int>(cd+0x134);if(n!=effective)n+=bonus;
 }
 originalSetMax(cd,n);
}
static bool install(P off,const unsigned char* bytes,size_t size,void* detour,void** orig){
 if(memcmp((void*)(imageBase+off),bytes,size)!=0){log("UNSUPPORTED code at %llx; plugin disabled",off);return false;}
 auto r=MH_CreateHook((void*)(imageBase+off),detour,orig);log("Hook %llx status=%d",off,r);return r==MH_OK;
}
static DWORD WINAPI start(void*){
 imageBase=(P)GetModuleHandleW(nullptr);wchar_t root[MAX_PATH];GetModuleFileNameW(nullptr,root,MAX_PATH);
 wchar_t* last=wcsrchr(root,L'\\');if(!last)return 0;last[1]=0;
 wcscpy_s(iniPath,root);wcscat_s(iniPath,L"GourdHealth.ini");
 wchar_t logPath[MAX_PATH];wcscpy_s(logPath,root);wcscat_s(logPath,L"GourdHealth.log");
 logHandle=CreateFileW(logPath,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
 enabled=GetPrivateProfileIntW(L"GourdHealth",L"Enabled",1,iniPath)!=0;
 debugCommands=GetPrivateProfileIntW(L"GourdHealth",L"DeveloperCommands",0,iniPath)!=0;
 log("GourdHealth 0.1.0 starting; enabled=%d; Sekiro 1.06 only",enabled.load());
 // Wait for Steam's loader to finish restoring the game's executable code.
 const unsigned char recSig[]={0x48,0x89,0x5c,0x24,0x20,0x55,0x57,0x41,0x56};
 for(int i=0;i<1200&&memcmp((void*)(imageBase+0xbd5ea0),recSig,sizeof(recSig));++i)Sleep(50);
 if(MH_Initialize()!=MH_OK){log("MinHook initialization failed");return 0;}
 const unsigned char flatSig[]={0x48,0x89,0x5c,0x24,0x08,0x57,0x48,0x83,0xec,0x20};
 const unsigned char restSig[]={0x48,0x89,0x5c,0x24,0x08,0x48,0x89,0x6c,0x24,0x10};
 const unsigned char copySig[]={0x48,0x85,0xd2,0x0f,0x84,0x75,0x01,0x00,0x00};
 const unsigned char maxSig[]={0x83,0xfa,0x01,0x89,0x54,0x24,0x10};
 bool ok=install(0xbd5ea0,recSig,sizeof(recSig),(void*)hookedRecalc,(void**)&originalRecalc)
  &&install(0xbfd3b0,flatSig,sizeof(flatSig),(void*)hookedFlat,(void**)&originalFlat)
  &&install(0xa2be40,restSig,sizeof(restSig),(void*)hookedRest,(void**)&originalRest)
  &&install(0xbd6dc0,copySig,sizeof(copySig),(void*)hookedCopy,(void**)&originalCopy)
  &&install(0xbd6550,maxSig,sizeof(maxSig),(void*)hookedSetMax,(void**)&originalSetMax);
 if(!ok){MH_Uninitialize();log("No hooks enabled");return 0;}
 if(MH_EnableHook(MH_ALL_HOOKS)!=MH_OK){MH_Uninitialize();log("Hook enable failed");return 0;}
 log("Ready: conversion waits for next rest or resurrection");
 while(!stopRequested.load()){
  Sleep(1000);enabled=GetPrivateProfileIntW(L"GourdHealth",L"Enabled",1,iniPath)!=0;
  if(debugCommands){int command=GetPrivateProfileIntW(L"GourdHealth",L"Command",0,iniPath);if(command){WritePrivateProfileStringW(L"GourdHealth",L"Command",L"0",iniPath);diagnosticCommand=command;}}
 }
 return 0;
}
BOOL WINAPI DllMain(HINSTANCE h,DWORD why,LPVOID){if(why==DLL_PROCESS_ATTACH){DisableThreadLibraryCalls(h);HANDLE t=CreateThread(nullptr,0,start,nullptr,0,nullptr);if(t)CloseHandle(t);}return TRUE;}
