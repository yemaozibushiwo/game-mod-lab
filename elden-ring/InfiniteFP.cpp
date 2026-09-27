#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cwchar>
#include "MinHook.h"

using P = uintptr_t;
static P base = 0;
static HANDLE logFile = INVALID_HANDLE_VALUE;
static wchar_t iniPath[MAX_PATH]{};
static std::atomic<P> activeData{0};
static std::atomic<bool> enabled{true};
static std::atomic<unsigned> blocked{0};

template<typename T> static T read(P p, T fallback={}) {
    __try { return p>=0x10000 ? *reinterpret_cast<T*>(p) : fallback; }
    __except(EXCEPTION_EXECUTE_HANDLER) { return fallback; }
}
template<typename T> static bool write(P p, T value) {
    __try { if(p<0x10000) return false; *reinterpret_cast<T*>(p)=value; return true; }
    __except(EXCEPTION_EXECUTE_HANDLER) { return false; }
}
static void log(const char* text, int a=0, int b=0) {
    if(logFile==INVALID_HANDLE_VALUE) return;
    char line[256]; SYSTEMTIME t; GetLocalTime(&t);
    int n=std::snprintf(line,sizeof(line),"%02d:%02d:%02d ",t.wHour,t.wMinute,t.wSecond);
    std::snprintf(line+n,sizeof(line)-n,"%s (%d, %d)\r\n",text,a,b);
    DWORD done; WriteFile(logFile,line,(DWORD)std::strlen(line),&done,nullptr);
}
static P player() {
    P world=read<P>(base+0x3D69FF8);
    P net=world?read<P>(world+0x10EF8):0;
    return net?read<P>(net):0;
}
static P chrData(P p) {
    P module=read<P>(p+0x190);
    return module?read<P>(module):0;
}

using SetFP=void(*)(P,int);
static SetFP originalSetFP=nullptr;
static void hookedSetFP(P cd,int value) {
    if(enabled.load(std::memory_order_relaxed)&&cd==activeData.load(std::memory_order_relaxed)) {
        const int current=read<int>(cd+0x148);
        const int maximum=read<int>(cd+0x14C);
        if(current>0&&current<=maximum&&maximum<=100000&&value<current) {
            blocked.fetch_add(1,std::memory_order_relaxed);
            return;
        }
    }
    originalSetFP(cd,value);
}
static DWORD WINAPI worker(void*) {
    base=(P)GetModuleHandleW(nullptr);
    wchar_t root[MAX_PATH]; GetModuleFileNameW(nullptr,root,MAX_PATH);
    wchar_t* slash=wcsrchr(root,L'\\'); if(!slash) return 0; slash[1]=0;
    wcscpy_s(iniPath,root); wcscat_s(iniPath,L"InfiniteFP.ini");
    wchar_t logPath[MAX_PATH]; wcscpy_s(logPath,root); wcscat_s(logPath,L"InfiniteFP.log");
    logFile=CreateFileW(logPath,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,
                        nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    auto dos=(IMAGE_DOS_HEADER*)base;
    auto nt=(IMAGE_NT_HEADERS64*)(base+dos->e_lfanew);
    if(nt->FileHeader.TimeDateStamp!=0x6A96B418||nt->OptionalHeader.SizeOfImage!=0x05E0DA00) {
        log("Unsupported Elden Ring executable"); return 0;
    }
    constexpr unsigned char signature[]={
        0x48,0x89,0x5C,0x24,0x18,0x48,0x89,0x74,0x24,0x20,0x89,0x54,0x24,0x10,0x57
    };
    if(std::memcmp((void*)(base+0x438900),signature,sizeof(signature))) {
        log("FP setter signature mismatch; inactive"); return 0;
    }
    if(MH_Initialize()!=MH_OK||
       MH_CreateHook((void*)(base+0x438900),(void*)hookedSetFP,(void**)&originalSetFP)!=MH_OK||
       MH_EnableHook((void*)(base+0x438900))!=MH_OK) {
        log("Could not hook FP setter; inactive"); return 0;
    }
    log("InfiniteFP 0.1.0 ready");
    P previous=0; bool previousEnabled=false; unsigned previousBlocked=0;
    for(;;) {
        bool on=GetPrivateProfileIntW(L"InfiniteFP",L"Enabled",1,iniPath)!=0;
        enabled.store(on,std::memory_order_relaxed);
        P cd=chrData(player());
        int current=read<int>(cd+0x148),maximum=read<int>(cd+0x14C);
        if(!cd||maximum<1||maximum>100000||current<0||current>100000) cd=0;
        activeData.store(cd,std::memory_order_relaxed);
        if(cd!=previous||on!=previousEnabled) {
            log(on?"Active player FP":"FP lock disabled",current,maximum);
            previous=cd; previousEnabled=on;
        }
        if(on&&cd&&current<maximum) {
            // A fallback for direct FP writes that bypass the setter hook.
            write<int>(cd+0x148,maximum);
        }
        unsigned count=blocked.load(std::memory_order_relaxed);
        if(count!=previousBlocked) { log("FP decreases prevented",(int)count,0); previousBlocked=count; }
        Sleep(50);
    }
}
BOOL WINAPI DllMain(HINSTANCE instance,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(instance);
        HANDLE thread=CreateThread(nullptr,0,worker,nullptr,0,nullptr);
        if(thread) CloseHandle(thread);
    }
    return TRUE;
}
