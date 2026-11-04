// Native extra sort choice for the verified ER executables listed in GameBuild.hpp.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstdarg>
#include <cstring>
#include <cwchar>
#include "MinHook.h"
#include "SortCore.hpp"
#include "../GameBuild.hpp"
using P=uintptr_t;
static P base=0;
static const GameBuild::Build* build=nullptr;
static HANDLE logFile=INVALID_HANDLE_VALUE;
template<class T> static T read(P p,T fallback={}) {
    __try { return p>=0x10000 ? *reinterpret_cast<T*>(p) : fallback; }
    __except(EXCEPTION_EXECUTE_HANDLER) { return fallback; }
}
static void report(const char* format,...) {
    if(logFile==INVALID_HANDLE_VALUE) return;
    char line[768]; SYSTEMTIME t; GetLocalTime(&t);
    int n=snprintf(line,sizeof(line),"%02d:%02d:%02d ",t.wHour,t.wMinute,t.wSecond);
    va_list ap; va_start(ap,format); vsnprintf(line+n,sizeof(line)-n-4,format,ap); va_end(ap);
    strcat_s(line,"\r\n"); DWORD done; WriteFile(logFile,line,(DWORD)strlen(line),&done,nullptr);
}
struct Entry { P icon; int message; uint32_t property; };
static_assert(sizeof(Entry)==16);
struct Category {
    Entry entries[33]{};
    int count=0;
    uint32_t fallback=0;
    std::atomic<P> owner{0};
    std::atomic<bool> enabled{false};
};
static Category categories[24];
static SRWLOCK listLock=SRWLOCK_INIT;
using List=P(*)(P,P);
using Message=P(*)(P,int);
using Select=void(*)(P);
using Config=P(*)(P,P,int);
using Property=P(*)(P,P,int);
using Lookup=P(*)(P,const uint32_t*);
using SetInteger=P(*)(P,int,int);
using ConfigOwner=P(*)();
static List originalList;
static Message originalMessage;
static Select originalSelect;
static Config originalConfig;
static Property originalProperty;
static Lookup nativeLookup;
static SetInteger nativeInteger;
static ConfigOwner nativeOwner;
static P hookedList(P descriptor,P output) {
    P result=originalList(descriptor,output);
    int category=read<int>(result+0x10,-1);
    if(category<=0 || category>=24) return result;
    P begin=read<P>(result),end=read<P>(result+8);
    if(!begin || end<begin || (end-begin)%16 || end-begin>32*16) return result;
    int count=int((end-begin)/16);
    bool weapon=false; Entry prototype{};
    uint32_t fallback=0;
    for(int i=0;i<count;++i) {
        Entry entry=read<Entry>(begin+16ull*i);
        weapon|=entry.property==20300; // Native attack-power lists belong to weapons.
        if(entry.property==104 || entry.property==20801) {
            prototype=entry; fallback=entry.property;
        }
    }
    if(!weapon || !fallback || count>=33) return result;
    AcquireSRWLockExclusive(&listLock);
    auto& state=categories[category];
    // The sort dialog retains this pointer in deferred operations. Allocate it
    // once per category for the entire DLL lifetime, never on the stack.
    if(!state.count) {
        for(int i=0;i<count;++i) state.entries[i]=read<Entry>(begin+16ull*i);
        state.entries[count]={prototype.icon,BuildSort::message,BuildSort::property};
        state.fallback=fallback; state.count=count+1;
        report("sort choice added category=%d original=%d fallback=%u",category,count,fallback);
    }
    *reinterpret_cast<P*>(result)=(P)state.entries;
    *reinterpret_cast<P*>(result+8)=(P)(state.entries+state.count);
    ReleaseSRWLockExclusive(&listLock);
    return result;
}
static P hookedMessage(P output,int message) {
    if(message!=BuildSort::message) return originalMessage(output,message);
    P result=originalMessage(output,6105);
    // The native formatter copies this permanent format pointer to UI-owned text.
    *reinterpret_cast<P*>(result)=(P)L"流派／能力需求";
    return result;
}
struct Selection { P dialog; uint32_t property; uint8_t reversed; uint8_t pad[3]; };
static_assert(sizeof(Selection)==16);
static void hookedSelect(P context) {
    Selection selected=read<Selection>(context);
    int category=read<int>(selected.dialog+0x1278,-1);
    if(category<=0 || category>=24 || !categories[category].fallback) {
        originalSelect(context); return;
    }
    auto& state=categories[category];
    bool custom=(selected.property&0x7fffffffu)==BuildSort::property;
    state.owner.store(nativeOwner()+0x1440);
    state.enabled.store(custom);
    if(custom) selected.property=BuildSort::persisted(selected.property,state.fallback);
    report("sort selected category=%d custom=%d reverse=%u native=%u",category,custom,selected.reversed,selected.property);
    // Only a native property goes through the game's persistent settings writer.
    // The getter below presents the virtual choice to current-session UI users.
    originalSelect((P)&selected);
}
static P hookedConfig(P owner,P output,int category) {
    P result=originalConfig(owner,output,category);
    if(category<=0 || category>=24) return result;
    auto& state=categories[category];
    if(state.enabled.load() && state.owner.load()==owner) {
        uint32_t value=read<uint32_t>(result);
        uint32_t presented=BuildSort::presented(value,true,state.fallback);
        if(presented==value) state.enabled.store(false);
        else *reinterpret_cast<uint32_t*>(result)=presented;
    }
    return result;
}
static int weaponKey(P wrapper) {
    P item=read<P>(wrapper+8);
    uint32_t id=read<uint32_t>(item+0x4c,UINT32_MAX);
    if(!item || (id&0xf0000000u) || id==0x0fffffffu) return BuildSort::invalidKey;
    alignas(16) unsigned char lookup[0x40]{};
    nativeLookup((P)lookup,&id);
    P row=read<P>((P)lookup+8),reinforcement=read<P>((P)lookup+0x20);
    if(!row || !reinforcement) return BuildSort::invalidKey;
    const unsigned scalingOffsets[]{0x24,0x28,0x2c,0x30,0x19c};
    const unsigned rateOffsets[]{0x1c,0x20,0x24,0x28,0x60};
    const unsigned requirementOffsets[]{0xf2,0xf3,0xf4,0xf5,0x195};
    BuildSort::Weapon weapon;
    for(int i=0;i<5;++i) {
        weapon.scaling[i]=read<float>(row+scalingOffsets[i]);
        weapon.reinforcement[i]=read<float>(reinforcement+rateOffsets[i]);
        weapon.requirements[i]=read<uint8_t>(row+requirementOffsets[i]);
    }
    auto rank=BuildSort::rank(weapon);
    static std::atomic<int> samples{0};
    if(samples.fetch_add(1)<32) report("rank item=%u group=%d requirement=%d scaling=%.2f key=%d",id,rank.group,rank.requirement,rank.scaling,rank.key);
    return rank.key;
}
static P hookedProperty(P wrapper,P output,int property) {
    if(property!=BuildSort::property) return originalProperty(wrapper,output,property);
    return nativeInteger(output,property,weaponKey(wrapper));
}
struct Binding { uint32_t GameBuild::Build::* rva; const char* signature; void* detour; void** original; };
static Binding bindings[]{
    {&GameBuild::Build::sortList,"\x40\x53\x48\x83\xec\x20\x48\x8b\xda\x8b\x51\x08",(void*)hookedList,(void**)&originalList},
    {&GameBuild::Build::sortMessage,"\x48\x89\x4c\x24\x08\x53\x48\x83\xec\x40\x48\xc7",(void*)hookedMessage,(void**)&originalMessage},
    {&GameBuild::Build::sortSelect,"\x48\x89\x5c\x24\x10\x48\x89\x6c\x24\x18\x56\x57",(void*)hookedSelect,(void**)&originalSelect},
    {&GameBuild::Build::sortConfig,"\x48\x89\x5c\x24\x08\x48\x89\x74\x24\x10\x57\x48",(void*)hookedConfig,(void**)&originalConfig},
    {&GameBuild::Build::sortProperty,"\x48\x8b\xc4\x55\x56\x57\x41\x54\x41\x55\x41\x56",(void*)hookedProperty,(void**)&originalProperty},
    {&GameBuild::Build::sortLookup,"\x48\x89\x5c\x24\x08\x57\x48\x83\xec\x20\xc7\x01",nullptr,nullptr},
    {&GameBuild::Build::sortSetInteger,"\x48\x89\x4c\x24\x08\x53\x48\x83\xec\x30\x48\xc7",nullptr,nullptr},
    // mov rax,[rip+GameDataMan]; mov rax,[rax+60h]; ret -- displacement filled in per build
    {&GameBuild::Build::configOwner,"\x48\x8b\x05\0\0\0\0\x48\x8b\x40\x60\xc3",nullptr,nullptr}
};
static P address(const Binding& binding) { return base+build->*binding.rva; }
static bool signaturesMatch() {
    for(auto& binding:bindings) {
        char expected[12]; memcpy(expected,binding.signature,12);
        if(binding.rva==&GameBuild::Build::configOwner) {
            int32_t rel=int32_t(build->gameDataMan-(build->configOwner+7)); memcpy(expected+3,&rel,4);
        }
        char actual[12]{}; SIZE_T done=0;
        if(!ReadProcessMemory(GetCurrentProcess(),(void*)address(binding),actual,12,&done) || done!=12 || memcmp(actual,expected,12)) return false;
    }
    return true;
}
static DWORD WINAPI worker(void*) {
    base=(P)GetModuleHandleW(nullptr);
    wchar_t path[MAX_PATH]; GetModuleFileNameW(nullptr,path,MAX_PATH);
    wchar_t* slash=wcsrchr(path,L'\\'); if(!slash) return 0; slash[1]=0;
    wcscat_s(path,L"WeaponBuildSort.log");
    logFile=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    build=GameBuild::detect(base);
    if(!build) { report("unsupported executable; disabled"); return 0; }
    for(int i=0;i<120 && !signaturesMatch();++i) Sleep(500);
    if(!signaturesMatch()) { report("native signature mismatch; disabled"); return 0; }
    nativeLookup=(Lookup)(base+build->sortLookup); nativeInteger=(SetInteger)(base+build->sortSetInteger); nativeOwner=(ConfigOwner)(base+build->configOwner);
    if(MH_Initialize()!=MH_OK) { report("hook initialization failed; disabled"); return 0; }
    for(auto& binding:bindings) if(binding.detour) {
        if(MH_CreateHook((void*)address(binding),binding.detour,binding.original)!=MH_OK) {
            MH_Uninitialize(); report("hook creation failed rva=%x; disabled",build->*binding.rva); return 0;
        }
        MH_QueueEnableHook((void*)address(binding));
    }
    if(MH_ApplyQueued()!=MH_OK) {
        MH_DisableHook(MH_ALL_HOOKS); MH_Uninitialize(); report("hook activation failed; disabled"); return 0;
    }
    report("WeaponBuildSort 0.1.0 ready; game %s; session-only extra weapon sort choice",build->version);
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(module); HANDLE thread=CreateThread(nullptr,0,worker,nullptr,0,nullptr); if(thread) CloseHandle(thread);
    }
    return TRUE;
}
