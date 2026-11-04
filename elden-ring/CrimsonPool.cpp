#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <algorithm>
#include <atomic>
#include <cstdint>
#include <cmath>
#include <cstdio>
#include <cstdarg>
#include <cwchar>
#include <cstring>
#include <climits>
#include "MinHook.h"
#include "GameBuild.hpp"

using P = uintptr_t;
static P base = 0;
static const GameBuild::Build* build=nullptr;
static HANDLE logFile = INVALID_HANDLE_VALUE;
static wchar_t iniPath[MAX_PATH]{}, statePath[MAX_PATH]{};
static std::atomic<P> activeData{0};
static std::atomic<int> bonus{0}, nativeMax{0};
static std::atomic<bool> enabled{true};
static int lastGoodHp=0, lastQuantity=-1, stableQuantity=0, uiOriginal=0;
static P activeGameData=0;
static uint64_t characterKey=0;
static bool initialized=false, dead=false;
static ULONGLONG lastStateWrite=0;

template<typename T> static T read(P p,T fallback={}){
    __try{return p>=0x10000?*reinterpret_cast<T*>(p):fallback;}
    __except(EXCEPTION_EXECUTE_HANDLER){return fallback;}
}
template<typename T> static bool write(P p,T value){
    __try{if(p<0x10000)return false;*reinterpret_cast<T*>(p)=value;return true;}
    __except(EXCEPTION_EXECUTE_HANDLER){return false;}
}
static void log(const char* fmt,...){
    if(logFile==INVALID_HANDLE_VALUE)return;
    char line[1024]; SYSTEMTIME t;GetLocalTime(&t);
    int n=std::snprintf(line,sizeof(line),"%02d:%02d:%02d ",t.wHour,t.wMinute,t.wSecond);
    va_list ap;va_start(ap,fmt);std::vsnprintf(line+n,sizeof(line)-n-4,fmt,ap);va_end(ap);
    strcat_s(line,"\r\n");DWORD done;WriteFile(logFile,line,(DWORD)std::strlen(line),&done,nullptr);
}
static P gameData(){P g=read<P>(base+build->gameDataMan);return g?read<P>(g+8):0;}
static P player(){P w=read<P>(base+build->worldChrMan);P net=w?read<P>(w+0x10EF8):0;return net?read<P>(net):0;}
static P chrData(P p){P m=read<P>(p+0x190);return m?read<P>(m):0;}
static uint64_t nameKey(P pg){
    uint64_t h=14695981039346656037ull;
    bool any=false;
    for(int i=0;i<32;i++){uint16_t c=read<uint16_t>(pg+0x9C+2*i);if(!c)break;any=true;h^=c;h*=1099511628211ull;}
    return any?h:0;
}
static P flaskQuantity(P pg,int& itemId){
    P inv=read<P>(pg+0x5D0);P list=inv?read<P>(inv+0x10):0;
    int used=inv?read<int>(inv+0x18,-1):-1;
    if(!list||used<0||used>2688)return 0;
    int found=0;
    for(int i=0;i<2688&&found<used;i++){
        P e=list+0x18ull*i;uint32_t id=read<uint32_t>(e+4,0xFFFFFFFFu);
        if(id!=0xFFFFFFFFu){
            ++found;
            int goods=int(id&0x0FFFFFFF);
            if((id&0xF0000000u)==0x40000000u&&goods>=1001&&goods<=1025&&(goods&1)){
                itemId=goods;return e+8;
            }
        }
    }
    return 0;
}
static P paramFile(int index){
    P repo=read<P>(base+build->soloParamRepository);P e=repo?read<P>(repo+0x80+0x48ull*index+8):0;
    e=e?read<P>(e+0x80):0;e=e?read<P>(e+0x80):0;
    int count=read<uint16_t>(e+0xA);
    return count>0&&count<60000?e:0;
}
static P paramRow(P file,int id){
    if(!file)return 0;
    int lo=0,hi=read<uint16_t>(file+0xA)-1;
    while(lo<=hi){int mid=(lo+hi)/2;P e=file+0x40+0x18ull*mid;int key=read<int>(e,-1);
        if(key==id){uint64_t off=read<uint64_t>(e+8);return off>0x40&&off<0x10000000?file+off:0;}
        if(key<id)lo=mid+1;else hi=mid-1;
    }return 0;
}
static int flaskHealing(P p,int goodsId){
    P g=paramRow(paramFile(3),goodsId);if(!g)return 0;
    int ref=read<int>(g+4,-1);
    P e=paramRow(paramFile(15),ref);if(!e)return 0;
    int points=-read<int>(e+0x2F8),rate=-read<int>(e+0x2F4);
    if(points<100||points>2000||rate<0||rate>1000)return 0;
    float multiplier=1.0f;
    P mgr=read<P>(p+0x178),node=mgr?read<P>(mgr+8):0;
    for(int i=0;node&&i<256;i++){
        int effectId=read<int>(node+8,-1);
        P row=paramRow(paramFile(15),effectId);
        if(row){float factor=read<float>(row+0x304,1.0f);
            if(std::isfinite(factor)&&factor>0.1f&&factor<4.0f)multiplier*=factor;
        }
        P next=read<P>(node+0x30);if(next==node)break;node=next;
    }
    if(!std::isfinite(multiplier)||multiplier<0.25f||multiplier>4.0f)return 0;
    // The game's flask effect stores healing as a negative HP delta.
    int n=int(std::lround((points+rate*0.01f*std::max(1,nativeMax.load()))*multiplier));
    return n>=100&&n<=8000?n:0;
}
static void saveState(int amount){
    if(!characterKey)return;
    wchar_t section[32],value[32];
    swprintf_s(section,L"%016llX",(unsigned long long)characterKey);
    swprintf_s(value,L"%d",amount);
    WritePrivateProfileStringW(section,L"Bonus",value,statePath);
    lastStateWrite=GetTickCount64();
}
static int loadState(){
    if(!characterKey)return 0;
    wchar_t section[32];swprintf_s(section,L"%016llX",(unsigned long long)characterKey);
    int b=GetPrivateProfileIntW(section,L"Bonus",0,statePath);
    return b>=0&&b<=120000?b:0;
}
using SetMax=void(*)(P,int);
static SetMax originalSetMax=nullptr;
using Recalc=void(*)(P,bool);
static Recalc originalRecalc=nullptr;
static void hookedSetMax(P cd,int value){
    int b=bonus.load(std::memory_order_relaxed);
    if(enabled.load(std::memory_order_relaxed)&&cd==activeData.load(std::memory_order_relaxed)&&b>0&&value>=1&&value<=20000){
        int cur=read<int>(cd+0x13C);
        if(value!=cur){nativeMax.store(value,std::memory_order_relaxed);value+=b;}
    }
    originalSetMax(cd,value);
}
static void hookedRecalc(P cd,bool update){
    originalRecalc(cd,update);
    int b=bonus.load(std::memory_order_relaxed);
    if(enabled.load(std::memory_order_relaxed)&&b>0&&cd==activeData.load(std::memory_order_relaxed)){
        int max=read<int>(cd+0x13C);
        if(max>=b+100&&max<=524287)write<int>(cd+0x140,max);
    }
}
static void setMax(P cd,int value){
    if(originalSetMax)originalSetMax(cd,value);
    else {write<int>(cd+0x13C,value);write<int>(cd+0x138,std::min(read<int>(cd+0x138),value));}
    write<int>(cd+0x140,value);
}
static void syncSave(P pg,P cd){
    write<int>(pg+0x10,read<int>(cd+0x138));
    write<int>(pg+0x14,read<int>(cd+0x13C));
}
static void adjustUI(int maxHp){
    P row=paramRow(paramFile(143),0);if(!row)return;
    int current=read<int>(row+8);
    if(!uiOriginal&&current>=1000&&current<=10000)uiOriginal=current;
    if(!uiOriginal)return;
    int target=bonus.load()>0?std::max(uiOriginal,maxHp*2):uiOriginal;
    if(target<=500000&&current!=target)write<int>(row+8,target);
}
static void convert(P pg,P p,P cd,P q,int charges,int goodsId){
    int baseHp=nativeMax.load();int heal=flaskHealing(p,goodsId);
    if(baseHp<100||baseHp>20000||charges<=0||charges>14||heal<=0)return;
    int total=heal*charges;
    if(total<=0||total>120000||baseHp+total>524287)return;
    int oldBonus=bonus.load();int oldMax=read<int>(cd+0x13C);
    int oldHp=read<int>(cd+0x138);
    if(oldHp<=0||oldMax<baseHp||oldHp>oldMax)return;
    if(!write<int>(q,0))return;
    bonus.store(total);
    int result=baseHp+total;
    setMax(cd,result);
    // A rest/respawn gives full health. On first load, preserve missing native HP.
    int missing=std::max(0,oldMax-oldHp);
    write<int>(cd+0x138,std::max(1,result-missing));
    syncSave(pg,cd);saveState(total);adjustUI(result);
    log("CONVERT name=%016llx native=%d oldBonus=%d charges=%d item=%d heal=%d bonus=%d hp=%d/%d",
        (unsigned long long)characterKey,baseHp,oldBonus,charges,goodsId,heal,total,read<int>(cd+0x138),read<int>(cd+0x13C));
    lastQuantity=0;stableQuantity=0;lastGoodHp=read<int>(cd+0x138);
}
static void tick(){
    P pg=gameData(),p=player(),cd=chrData(p);
    if(!pg||!p||!cd)return;
    int hp=read<int>(cd+0x138),max=read<int>(cd+0x13C),max2=read<int>(cd+0x140);
    if(max<100||max>524287||hp<0||hp>524287)return;
    int goodsId=0;P q=flaskQuantity(pg,goodsId);
    // The game can remove a flask inventory entry entirely once its quantity reaches zero.
    // Keep maintaining an already converted health pool even when that entry is absent.
    int charges=q?read<int>(q,-1):0;
    int allocated=read<uint8_t>(pg+0x101);
    uint64_t key=nameKey(pg);
    if(!key||charges<0||charges>14||allocated<1||allocated>14)return;
    if(!initialized||key!=characterKey||pg!=activeGameData||cd!=activeData.load()){
        characterKey=key;activeGameData=pg;activeData.store(cd);
        int restored=hp>0?loadState():0;
        if(restored&&charges==allocated){restored=0;saveState(0);}
        int savedHp=read<int>(pg+0x10),savedMax=read<int>(pg+0x14);
        bool liveBoosted=restored>0&&max>restored+100;
        bool saveBoosted=restored>0&&savedMax>restored+100;
        bonus.store(restored);
        if(liveBoosted)nativeMax.store(max-restored);
        else nativeMax.store(max);
        initialized=true;dead=false;lastQuantity=charges;stableQuantity=0;lastGoodHp=hp;
        log("LOAD name=%016llx hp=%d/%d max2=%d flasks=%d/%d restoredBonus=%d",
            (unsigned long long)key,hp,max,max2,charges,allocated,restored);
        if(restored){
            int target=nativeMax.load()+restored;
            if(q&&charges>0)write<int>(q,0);
            if(max!=target)setMax(cd,target);
            int recovered=liveBoosted?hp:(saveBoosted&&savedHp>max?savedHp:hp+restored);
            write<int>(cd+0x138,std::clamp(recovered,1,target));
            syncSave(pg,cd);adjustUI(target);
            lastQuantity=0;lastGoodHp=read<int>(cd+0x138);
            log("RESUME bonus=%d savedHP=%d/%d liveBoosted=%d flaskWas=%d hp=%d/%d",
                restored,savedHp,savedMax,liveBoosted,charges,read<int>(cd+0x138),target);
        }
        return;
    }
    if(!enabled.load()){
        if(bonus.load()){
            int normal=nativeMax.load();
            if(normal>=100&&normal<=20000){
                bonus.store(0);setMax(cd,normal);
                write<int>(cd+0x138,std::min(hp,normal));
                if(q&&charges==0)write<int>(q,allocated);
                syncSave(pg,cd);saveState(0);adjustUI(normal);
                log("DISABLED: restored native max=%d and flask charges=%d",normal,read<int>(q));
            }
        }
        return;
    }
    if(hp==0){
        if(!dead){dead=true;log("DEATH bonus=%d",bonus.load());}
        if(bonus.load()){
            bonus.store(0);saveState(0);
            int normal=nativeMax.load();if(normal>=100&&normal<=20000){setMax(cd,normal);syncSave(pg,cd);}
            adjustUI(normal);
        }
        lastQuantity=charges;stableQuantity=0;lastGoodHp=0;return;
    }
    if(dead){dead=false;log("RESPAWN hp=%d/%d flasks=%d",hp,max,charges);}
    int b=bonus.load();
    if(b>0){
        int native=nativeMax.load();int target=native+b;
        if(max!=target){
            if(max>=100&&max<=20000&&max!=target){native=max;nativeMax.store(native);target=native+b;}
            setMax(cd,target);
            // If a native recalculation clamped HP, recover only that lost excess.
            if(lastGoodHp>native&&hp==native&&lastGoodHp<=target)write<int>(cd+0x138,lastGoodHp);
        }
        if(max2!=target)write<int>(cd+0x140,target);
        syncSave(pg,cd);
        adjustUI(target);
    }else{
        nativeMax.store(max);
        if(uiOriginal)adjustUI(max);
    }
    if(charges==lastQuantity)stableQuantity++;else {lastQuantity=charges;stableQuantity=0;}
    // Only a full refill triggers conversion. Partial field refills do not.
    if(enabled.load()&&q&&charges==allocated&&stableQuantity>=8)convert(pg,p,cd,q,charges,goodsId);
    lastGoodHp=read<int>(cd+0x138);
}
static DWORD WINAPI worker(void*){
    base=(P)GetModuleHandleW(nullptr);
    wchar_t root[MAX_PATH];GetModuleFileNameW(nullptr,root,MAX_PATH);
    wchar_t* slash=wcsrchr(root,L'\\');if(!slash)return 0;slash[1]=0;
    wcscpy_s(iniPath,root);wcscat_s(iniPath,L"CrimsonPool.ini");
    wcscpy_s(statePath,root);wcscat_s(statePath,L"CrimsonPoolState.ini");
    wchar_t logPath[MAX_PATH];wcscpy_s(logPath,root);wcscat_s(logPath,L"CrimsonPool.log");
    logFile=CreateFileW(logPath,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    auto nt=GameBuild::headers(base);
    build=GameBuild::detect(base);
    if(!build){
        log("UNSUPPORTED executable timestamp=%08x image=%08x",nt->FileHeader.TimeDateStamp,nt->OptionalHeader.SizeOfImage);return 0;
    }
    const unsigned char signature[]={0x89,0x54,0x24,0x10,0xC7,0x44,0x24,0x18};
    const unsigned char recalcSignature[]={0x48,0x89,0x74,0x24,0x20,0x41,0x56,0x48,0x83,0xEC,0x50};
    if(std::memcmp((void*)(base+build->setMaxHp),signature,sizeof(signature))||
       std::memcmp((void*)(base+build->recalcHp),recalcSignature,sizeof(recalcSignature))){
        log("UNSUPPORTED max HP setter signature");return 0;
    }
    if(MH_Initialize()!=MH_OK||
       MH_CreateHook((void*)(base+build->setMaxHp),(void*)hookedSetMax,(void**)&originalSetMax)!=MH_OK||
       MH_CreateHook((void*)(base+build->recalcHp),(void*)hookedRecalc,(void**)&originalRecalc)!=MH_OK||
       MH_EnableHook(MH_ALL_HOOKS)!=MH_OK){
        log("Could not hook HP stat functions; plugin inactive");return 0;
    }
    log("CrimsonPool 0.1.4 ready; game %s; timestamp=%08x",build->version,nt->FileHeader.TimeDateStamp);
    while(true){
        enabled.store(GetPrivateProfileIntW(L"CrimsonPool",L"Enabled",1,iniPath)!=0);
        tick();
        Sleep(100);
    }
}
BOOL WINAPI DllMain(HINSTANCE h,DWORD reason,LPVOID){
    if(reason==DLL_PROCESS_ATTACH){DisableThreadLibraryCalls(h);HANDLE t=CreateThread(nullptr,0,worker,nullptr,0,nullptr);if(t)CloseHandle(t);}return TRUE;
}
