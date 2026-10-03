// Equip-triggered native Great Rune activation, supported ER executable only.
// PlayerGameData layout reference: eldenring crate 0.10.0 (MIT/Apache-2.0).
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cwchar>

using P = uintptr_t;
template<typename T> static bool read(P p, T& value) {
    SIZE_T n=0;
    return p>=0x10000 && ReadProcessMemory(GetCurrentProcess(),(void*)p,&value,sizeof(value),&n) && n==sizeof(value);
}
static bool writeFlag(P address, unsigned char value) {
    SIZE_T n=0;
    return WriteProcessMemory(GetCurrentProcess(),(void*)address,&value,1,&n) && n==1;
}
static DWORD WINAPI worker(void*) {
    P base=(P)GetModuleHandleW(nullptr);
    auto dos=(IMAGE_DOS_HEADER*)base;
    auto nt=(IMAGE_NT_HEADERS64*)(base+dos->e_lfanew);
    if(nt->FileHeader.TimeDateStamp!=0x6A96B418 || nt->OptionalHeader.SizeOfImage!=0x05E0DA00) return 0;
    wchar_t root[MAX_PATH]; GetModuleFileNameW(nullptr,root,MAX_PATH);
    wchar_t* slash=wcsrchr(root,L'\\'); if(!slash) return 0; slash[1]=0;
    wchar_t logPath[MAX_PATH]; wcscpy_s(logPath,root); wcscat_s(logPath,L"GreatRuneAlways.log");
    HANDLE log=CreateFileW(logPath,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    auto report=[&](const char* reason,unsigned id) {
        if(log==INVALID_HANDLE_VALUE) return;
        char line[180]; SYSTEMTIME now; GetLocalTime(&now);
        int size=snprintf(line,sizeof(line),"%02d:%02d:%02d %s; goods=%u\r\n",now.wHour,now.wMinute,now.wSecond,reason,id);
        DWORD done; WriteFile(log,line,(DWORD)size,&done,nullptr);
    };
    report("GreatRuneAlways ready",0);
    P owned=0; unsigned previous=0;
    for(;;) {
        P world=0,net=0,player=0,man=0,pg=0,playerPg=0;
        unsigned rune=0,level=0;
        unsigned char active=0;
        bool valid=read(base+0x3D69FF8,world) && world && read(world+0x10EF8,net) && net && read(net,player) && player &&
                   read(base+0x3D61F98,man) && man && read(man+8,pg) && pg &&
                   read(player+0x580,playerPg) && playerPg==pg &&
                   read(pg+0x68,level) && level>=1 && level<=713 &&
                   read(pg+0xFF,active) && active<=1 && read(pg+0x5C0,rune);
        // EquipItemData contains GaitemHandle (goods category 3), not ItemId.
        unsigned goods=rune & 0x00FFFFFF;
        bool equipped=valid && ((rune >> 28) & 7)==3 && goods>=191 && goods<=196;
        if(equipped) {
            if(active==0 && writeFlag(pg+0xFF,1)) {
                owned=pg;
                report("Activated equipped Great Rune",goods);
            }
            if(rune!=previous) { report("Equipped Great Rune",goods); previous=rune; }
        } else if(valid) {
            // Remove only an activation this DLL supplied, and only for this player.
            if(owned==pg && active==1 && writeFlag(pg+0xFF,0)) report("Removed automatic activation after unequip",0);
            owned=0; previous=0;
        } else {
            // Loading/title screen: never write to a stale character.
            owned=0; previous=0;
        }
        Sleep(50);
    }
}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(module);
        HANDLE thread=CreateThread(nullptr,0,worker,nullptr,0,nullptr);
        if(thread) CloseHandle(thread);
    }
    return TRUE;
}
