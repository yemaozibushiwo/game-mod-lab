#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstring>

using P=uintptr_t;
static P imageBase;
static HANDLE logFile=INVALID_HANDLE_VALUE;

template<class T> static T readAt(P address,T fallback={}) {
    __try { return address>=0x10000?*reinterpret_cast<T*>(address):fallback; }
    __except(EXCEPTION_EXECUTE_HANDLER) { return fallback; }
}
static void logLine(const char* line) {
    if(logFile==INVALID_HANDLE_VALUE)return;
    SYSTEMTIME now;GetLocalTime(&now);
    char output[512];
    int length=snprintf(output,sizeof(output),"%02u:%02u:%02u %s\r\n",now.wHour,now.wMinute,now.wSecond,line);
    if(length>0){DWORD written;WriteFile(logFile,output,(DWORD)length,&written,nullptr);}
}
static bool supportedGame() {
    if(readAt<uint16_t>(imageBase)!=0x5a4d)return false;
    P nt=imageBase+readAt<uint32_t>(imageBase+0x3c);
    return readAt<uint32_t>(nt)==0x4550 &&
           readAt<uint32_t>(nt+8)==0x5fa3e066 &&
           readAt<uint32_t>(nt+0x50)==0x42d2000;
}
static P goodsRow(int id) {
    P repository=readAt<P>(imageBase+0x3d978b0);
    P p=repository?readAt<P>(repository+0x78+0x48ull*3):0;
    p=p?readAt<P>(p+0x70):0;p=p?readAt<P>(p+0x70):0;
    if(!p)return 0;
    int count=readAt<uint16_t>(p+0xa);
    if(count<=0||count>10000)return 0;
    int lo=0,hi=count-1;
    while(lo<=hi) {
        int mid=(lo+hi)/2;P entry=p+0x40+24ull*mid;
        int key=readAt<int>(entry,-1);
        if(key==id) {
            uint32_t offset=readAt<uint32_t>(entry+8);
            return offset>0x40&&offset<0x10000000?p+offset:0;
        }
        if(key<id)lo=mid+1;else hi=mid-1;
    }
    return 0;
}
static bool writeFlag(P address,uint8_t value) {
    DWORD oldProtection=0;
    if(!VirtualProtect((void*)address,1,PAGE_READWRITE,&oldProtection))return false;
    bool wrote=false;
    __try {*reinterpret_cast<volatile uint8_t*>(address)=value;wrote=true;}
    __except(EXCEPTION_EXECUTE_HANDLER) {}
    DWORD ignored;VirtualProtect((void*)address,1,oldProtection,&ignored);
    return wrote;
}
static int carriedCount(int goodsId) {
    P manager=readAt<P>(imageBase+0x3d5aac0);
    P playerData=manager?readAt<P>(manager+8):0;
    P inventory=playerData?readAt<P>(playerData+0x5b0):0;
    if(!inventory)return -1;
    P list=readAt<P>(inventory+0x18);
    int used=readAt<int>(inventory+0x20,-1);
    int capacity=readAt<int>(inventory+0x14,-1);
    if(!list||used<0||used>0xc00||capacity<used||capacity>0xc00)return -1;
    int found=0;
    uint32_t itemId=0x40000000u|uint32_t(goodsId);
    for(int i=0;i<capacity&&found<used;++i) {
        P entry=list+16ull*i;
        uint32_t id=readAt<uint32_t>(entry+4,0xffffffff);
        if(id==itemId) {
            uint32_t quantity=readAt<uint32_t>(entry+8);
            return quantity<1000000?int(quantity):-1;
        }
        if(id!=0xffffffff)++found;
    }
    return 0;
}

// EquipParamGoods row IDs from the Sekiro 1.06 item table. Deliberately exclude
// Healing Gourd, Rice/Fine Snow, quest goods, resurrection items and Spirit Emblems.
struct Item {int id;const char* name;P row=0;bool changed=false;};
static Item items[]={
    {3020,"Pellet"},{3040,"Divine Grass"},
    {3050,"Red Lump"},{3051,"Red Lump variant"},{3052,"Red Lump variant 2"},{3053,"Academics' Red Lump"},
    {3200,"Antidote Powder"},{3210,"Dousing Powder"},{3211,"Ministry Dousing Powder"},
    {3220,"Pacifying Agent"},{3230,"Eel Liver"},{3250,"Contact Medicine"},
    {3400,"Ako's Sugar"},{3410,"Yashariku's Sugar"},{3420,"Ungo's Sugar"},
    {3430,"Gokan's Sugar"},{3440,"Gachiin's Sugar"},{3450,"Divine Confetti"},
    {3500,"Ceramic Shard"},{3510,"Fistful of Ash"},{3520,"Oil"},{3530,"Snap Seed"},
    {3580,"Five-color Rice"},
    {3600,"Mibu Balloon of Wealth"},{3610,"Mibu Balloon of Soul"},
    {3620,"Mibu Possession Balloon"},{3630,"Mibu Balloon of Spirit"},{3640,"Mibu Pilgrimage Balloon"}
};
static void update(bool enabled) {
    for(auto& item:items) {
        P row=goodsRow(item.id);
        if(!row){item.row=0;item.changed=false;continue;}
        if(item.row!=row){item.row=row;item.changed=false;}
        P flagAddress=row+0x44; // bit 7 of row byte 68: isConsume
        uint8_t flags=readAt<uint8_t>(flagAddress);
        int quantity=carriedCount(item.id);
        if(enabled&&quantity>0) {
            if(!(flags&0x80))continue;
            if(writeFlag(flagAddress,uint8_t(flags&~0x80))) {
                item.changed=true;
                char line[256];snprintf(line,sizeof(line),"Enabled item %d (%s): isConsume 1 -> 0",item.id,item.name);
                logLine(line);
            }
        } else if(item.changed&&(!enabled||quantity==0)) {
            if(!(flags&0x80)&&writeFlag(flagAddress,uint8_t(flags|0x80))) {
                char line[256];snprintf(line,sizeof(line),"Restored item %d (%s): isConsume 0 -> 1",item.id,item.name);
                logLine(line);
            }
            item.changed=false;
        }
    }
}
static DWORD WINAPI start(void*) {
    imageBase=(P)GetModuleHandleW(nullptr);
    wchar_t root[MAX_PATH],ini[MAX_PATH],path[MAX_PATH];
    GetModuleFileNameW(nullptr,root,MAX_PATH);
    wchar_t* slash=wcsrchr(root,L'\\');if(!slash)return 0;slash[1]=0;
    wcscpy_s(ini,root);wcscat_s(ini,L"InfiniteGoods.ini");
    wcscpy_s(path,root);wcscat_s(path,L"InfiniteGoods.log");
    logFile=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,
                        nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(!supportedGame()){logLine("Unsupported game executable; no changes made");return 0;}
    logLine("InfiniteGoods 0.2 started; only items with positive carried quantity are protected");
    for(;;){
        bool enabled=GetPrivateProfileIntW(L"InfiniteGoods",L"Enabled",1,ini)!=0;
        update(enabled);
        Sleep(1000);
    }
}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH){
        DisableThreadLibraryCalls(module);
        HANDLE thread=CreateThread(nullptr,0,start,nullptr,0,nullptr);
        if(thread)CloseHandle(thread);
    }
    return TRUE;
}
