#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <atomic>
#include <cstdio>
#include <cwchar>
#include "MinHook.h"
#include "TearCore.hpp"
#include "../GameBuild.hpp"

using P=uintptr_t;
static HANDLE logFile=INVALID_HANDLE_VALUE;
static wchar_t iniPath[MAX_PATH]{};
static std::atomic<bool> enabled{true};
static std::atomic<unsigned> prevented{0};
using FillArguments=bool(*)(const Tears::Event*,P,P,P);
static FillArguments originalFill=nullptr;
static void report(const char* text,unsigned goods=0) {
    if(logFile==INVALID_HANDLE_VALUE) return;
    char line[256]; SYSTEMTIME now; GetLocalTime(&now);
    int n=snprintf(line,sizeof(line),"%02d:%02d:%02d %s; goods=%u\r\n",now.wHour,now.wMinute,now.wSecond,text,goods);
    DWORD done; WriteFile(logFile,line,DWORD(n),&done,nullptr);
}
static bool shouldIntercept(const Tears::Event* event,P machine,int& goods) {
    // A bad/stale game pointer falls back to the original path without modifying it.
    __try {
        if(!event || machine<0x10000) return false;
        const auto* group=*reinterpret_cast<Tears::Group**>(machine+0x28);
        return Tears::intercept(enabled.load(std::memory_order_relaxed),*event,group,goods);
    } __except(EXCEPTION_EXECUTE_HANDLER) { return false; }
}
static bool hookedFill(const Tears::Event* event,P machine,P context,P output) {
    int goods=0;
    if(!shouldIntercept(event,machine,goods)) return originalFill(event,machine,context,output);
    // The original synchronously evaluates expressions into its own argument bag.
    // Use stack-owned views; do not alter ESD memory or short-circuit native dispatch.
    static const unsigned char zero[]{0x40,0xa1};
    Tears::Arg args[]{event->args[0],event->args[1],Tears::Arg(zero)};
    const Tears::Event replacement{event->bank,event->id,args};
    bool result=originalFill(&replacement,machine,context,output);
    if(result) { prevented.fetch_add(1,std::memory_order_relaxed); report("Rebirth consumption changed from -1 to 0",unsigned(goods)); }
    return result;
}
static bool matches(P address,const unsigned char* expected,size_t count) {
    unsigned char actual[32]{}; SIZE_T done=0;
    return count<=sizeof(actual) && ReadProcessMemory(GetCurrentProcess(),(void*)address,actual,count,&done) &&
           done==count && memcmp(actual,expected,count)==0;
}
static DWORD WINAPI worker(void* instance) {
    wchar_t path[MAX_PATH]{}; GetModuleFileNameW((HMODULE)instance,path,MAX_PATH);
    wchar_t* slash=wcsrchr(path,L'\\'); if(!slash) return 0; slash[1]=0;
    wcscpy_s(iniPath,path); wcscat_s(iniPath,L"InfiniteLarvalTears.ini");
    wcscat_s(path,L"InfiniteLarvalTears.log");
    logFile=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    P base=(P)GetModuleHandleW(nullptr);
    const GameBuild::Build* build=GameBuild::detect(base);
    if(!build) {
        report("Unsupported executable; inactive (requires a verified ER build)"); return 0;
    }
    enabled.store(GetPrivateProfileIntW(L"InfiniteLarvalTears",L"Enabled",1,iniPath)!=0);
    const unsigned char signature[]{0x48,0x89,0x5c,0x24,0x10,0x48,0x89,0x6c,0x24,0x18,0x48,0x89,0x74,0x24,0x20,0x57,0x41,0x56,0x41,0x57,0x48,0x83,0xec,0x40};
    P target=base+build->esdArguments;
    // Steam unpacks executable code during startup; no unmatched address is patched.
    for(int attempt=0;attempt<120 && !matches(target,signature,sizeof(signature));++attempt) Sleep(500);
    if(!matches(target,signature,sizeof(signature))) { report("ESD argument builder signature mismatch; inactive"); return 0; }
    int32_t rel=int32_t(build->esdArguments-(build->esdArgumentsCall+5));
    unsigned char call[5]{0xe8}; memcpy(call+1,&rel,4);
    if(!matches(base+build->esdArgumentsCall,call,sizeof(call))) { report("ESD entry call site mismatch; inactive"); return 0; }
    MH_STATUS initialized=MH_Initialize();
    if((initialized!=MH_OK && initialized!=MH_ERROR_ALREADY_INITIALIZED) ||
       MH_CreateHook((void*)target,(void*)hookedFill,(void**)&originalFill)!=MH_OK) {
        report("Hook setup failed; inactive"); return 0;
    }
    if(MH_EnableHook((void*)target)!=MH_OK) { MH_RemoveHook((void*)target); report("Hook enable failed; inactive"); return 0; }
    report("InfiniteLarvalTears 0.1.0 ready; base + DLC tears; native Rebirth only");
    for(;;) {
        enabled.store(GetPrivateProfileIntW(L"InfiniteLarvalTears",L"Enabled",1,iniPath)!=0,std::memory_order_relaxed);
        Sleep(1000);
    }
}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(module);
        HANDLE thread=CreateThread(nullptr,0,worker,module,0,nullptr);
        if(thread) CloseHandle(thread);
    }
    return TRUE;
}
