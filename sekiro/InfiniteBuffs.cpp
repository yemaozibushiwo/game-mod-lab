#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cwchar>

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
static P effectRow(int id) {
    P repository=readAt<P>(imageBase+0x3d978b0);
    P p=repository?readAt<P>(repository+0x78+0x48ull*15):0; // SpEffectParam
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
static bool writeDuration(P address,float value) {
    DWORD oldProtection=0;
    if(!VirtualProtect((void*)address,sizeof(value),PAGE_READWRITE,&oldProtection))return false;
    bool wrote=false;
    __try {*reinterpret_cast<volatile float*>(address)=value;wrote=true;}
    __except(EXCEPTION_EXECUTE_HANDLER) {}
    DWORD ignored;VirtualProtect((void*)address,sizeof(value),oldProtection,&ignored);
    return wrote;
}

// Only positive, timed buffs from ordinary consumables. Healing-over-time,
// gourd, story, and resurrection effects are deliberately omitted.
struct Effect {int id;float seconds;const char* name;P row=0;bool changed=false;bool warned=false;};
static Effect effects[]={
    {3203,30,"Antidote Powder"},
    {3212,30,"Dousing Powder"},{3214,30,"Ministry Dousing Powder"},
    {3222,30,"Pacifying Agent"},{3231,30,"Eel Liver"},
    {3401,30,"Ako's Sugar"},{3411,30,"Yashariku's Sugar"},
    {3421,30,"Ungo's Sugar"},{3431,30,"Gokan's Sugar"},
    {3441,60,"Gachiin's Sugar"},
    {3451,60,"Divine Confetti"},{3452,60,"Divine Confetti guard effect"},
    {3453,60,"Divine Confetti anti-spirit effect"},
    {3601,150,"Mibu Balloon of Wealth"},{3611,150,"Mibu Balloon of Soul"},
    {3621,150,"Mibu Possession Balloon"},{3631,150,"Mibu Balloon of Spirit"},
    {3641,150,"Mibu Pilgrimage Balloon 1"},{3643,150,"Mibu Pilgrimage Balloon 2"},
    {3645,150,"Mibu Pilgrimage Balloon 3"},{3647,150,"Mibu Pilgrimage Balloon 4"}
};
static void update(bool enabled) {
    for(auto& effect:effects) {
        P row=effectRow(effect.id);
        if(!row){effect.row=0;effect.changed=false;effect.warned=false;continue;}
        if(effect.row!=row){effect.row=row;effect.changed=false;effect.warned=false;}
        P durationAddress=row+8; // SpEffectParam.effectEndurance, float seconds
        float duration=readAt<float>(durationAddress,0.f);
        if(enabled) {
            if(effect.changed||duration==-1.f)continue;
            // Refuse unknown parameter layouts or another mod's duration value.
            if(duration!=effect.seconds) {
                if(!effect.warned) {
                    char line[256];snprintf(line,sizeof(line),"Skipped effect %d (%s): duration %.3f differs from expected %.0f",effect.id,effect.name,duration,effect.seconds);
                    logLine(line);effect.warned=true;
                }
                continue;
            }
            if(writeDuration(durationAddress,-1.f)) {
                effect.changed=true;
                char line[256];snprintf(line,sizeof(line),"Enabled effect %d (%s): %.0f seconds -> infinite",effect.id,effect.name,effect.seconds);
                logLine(line);
            }
        } else if(effect.changed) {
            if(duration==-1.f&&writeDuration(durationAddress,effect.seconds)) {
                char line[256];snprintf(line,sizeof(line),"Restored effect %d (%s): infinite -> %.0f seconds",effect.id,effect.name,effect.seconds);
                logLine(line);
            }
            effect.changed=false;
        }
    }
}
static DWORD WINAPI start(void*) {
    imageBase=(P)GetModuleHandleW(nullptr);
    wchar_t root[MAX_PATH],ini[MAX_PATH],path[MAX_PATH];
    GetModuleFileNameW(nullptr,root,MAX_PATH);
    wchar_t* slash=wcsrchr(root,L'\\');if(!slash)return 0;slash[1]=0;
    wcscpy_s(ini,root);wcscat_s(ini,L"InfiniteBuffs.ini");
    wcscpy_s(path,root);wcscat_s(path,L"InfiniteBuffs.log");
    logFile=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,
                        nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(!supportedGame()){logLine("Unsupported game executable; no changes made");return 0;}
    logLine("InfiniteBuffs 1.0 started; selected timed consumable buffs only");
    for(;;){
        bool enabled=GetPrivateProfileIntW(L"InfiniteBuffs",L"Enabled",1,ini)!=0;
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
