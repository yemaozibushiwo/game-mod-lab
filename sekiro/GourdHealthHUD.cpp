#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <intrin.h>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <atomic>
#include <algorithm>
#include "MinHook.h"

using P=uintptr_t;
static P base;
static std::atomic<bool> enabled{true};
static std::atomic<unsigned> calls{0};
static std::atomic<int> lastMax{0},lastBase{0},lastOffset{0};
using Offset=int(*)(P);
static Offset original;
template<class T> static T rd(P a,T fallback={}){
 __try{return a>=0x10000?*reinterpret_cast<T*>(a):fallback;}
 __except(EXCEPTION_EXECUTE_HANDLER){return fallback;}
}
static int widthOffset(P gauge){
 P caller=(P)_ReturnAddress()-base;
 int offset=original(gauge);
 // Only the two player-gauge width calculations, never HP or damage logic.
 if(!enabled.load()||(caller!=0xd54a4b&&caller!=0xd54caa)
    ||rd<P>(gauge)!=base+0x2ae5a60||rd<int>(gauge+0x4d8,-1)!=0)return offset;
 P world=rd<P>(base+0x3d7a1e0),player=rd<P>(world+0x88);
 P modules=rd<P>(player+0x1ff8),data=rd<P>(modules+0x18);
 int native=rd<int>(data+0x138),actual=rd<int>(data+0x134);
 int uiMax=rd<int>(gauge+0x3e4);
 if(native<=0||native>100000||actual<native||actual>native*11||uiMax!=actual)return offset;
 // The caller adds uiMax to this offset to compute the outer width.
 // The fill calculation still divides real current HP by real max HP.
 // No writes to game stats, saves, gauge state, or global parameters.
 lastMax=actual;lastBase=native;lastOffset=offset;++calls;
 return offset+native-uiMax;
}
static DWORD WINAPI start(void*){
 base=(P)GetModuleHandleW(nullptr);
 wchar_t root[MAX_PATH],ini[MAX_PATH],path[MAX_PATH];GetModuleFileNameW(nullptr,root,MAX_PATH);
 wchar_t* slash=wcsrchr(root,L'\\');if(!slash)return 0;slash[1]=0;
 wcscpy_s(ini,root);wcscat_s(ini,L"GourdHealthHUD.ini");
 wcscpy_s(path,root);wcscat_s(path,L"GourdHealthHUD.log");
 HANDLE log=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
 auto report=[&](const char* s){DWORD n;if(log!=INVALID_HANDLE_VALUE)WriteFile(log,s,(DWORD)strlen(s),&n,nullptr);};
 enabled=GetPrivateProfileIntW(L"GourdHealthHUD",L"Enabled",1,ini)!=0;
 const unsigned char sig[]={0x40,0x53,0x48,0x83,0xec,0x40,0x48,0xc7,0x44,0x24,0x20,0xfe,0xff,0xff,0xff,0x8b,0x91,0xd8,0x04,0x00,0x00};
 for(int i=0;i<1200&&memcmp((void*)(base+0xd52a60),sig,sizeof(sig));++i)Sleep(50);
 const unsigned char call1[]={0xe8,0x15,0xe0,0xff,0xff,0x03,0xf8};
 const unsigned char call2[]={0xe8,0xb6,0xdd,0xff,0xff,0x03,0xf8};
 if(memcmp((void*)(base+0xd52a60),sig,sizeof(sig))||memcmp((void*)(base+0xd54a46),call1,sizeof(call1))||memcmp((void*)(base+0xd54ca5),call2,sizeof(call2))){report("Unsupported code; no changes made.\r\n");CloseHandle(log);return 0;}
 if(MH_Initialize()!=MH_OK){report("MinHook initialization failed.\r\n");CloseHandle(log);return 0;}
 if(MH_CreateHook((void*)(base+0xd52a60),(void*)widthOffset,(void**)&original)!=MH_OK||MH_EnableHook((void*)(base+0xd52a60))!=MH_OK){MH_Uninitialize();report("Hook failed; no changes active.\r\n");CloseHandle(log);return 0;}
 report("GourdHealthHUD 0.1: player HP bar uses native HP width; actual HP and fill ratio unchanged.\r\n");
 unsigned previous=0;int previousMax=0;bool previousEnabled=enabled;
 for(;;){
  Sleep(1000);enabled=GetPrivateProfileIntW(L"GourdHealthHUD",L"Enabled",1,ini)!=0;
  unsigned n=calls.load();int maximum=lastMax.load();
  if((!previous&&n)||(n!=previous&&maximum!=previousMax)||previousEnabled!=enabled.load()){
   char b[256];snprintf(b,sizeof(b),"enabled=%d widthCalls=%u actualMax=%d displayBase=%d nativeOffset=%d\r\n",enabled.load(),n,maximum,lastBase.load(),lastOffset.load());report(b);
  }
  previous=n;previousMax=maximum;previousEnabled=enabled;
 }
}
BOOL WINAPI DllMain(HINSTANCE h,DWORD reason,LPVOID){
 if(reason==DLL_PROCESS_ATTACH){DisableThreadLibraryCalls(h);HANDLE t=CreateThread(nullptr,0,start,nullptr,0,nullptr);if(t)CloseHandle(t);}return TRUE;
}
