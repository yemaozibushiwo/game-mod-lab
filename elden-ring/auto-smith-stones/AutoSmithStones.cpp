// Verified ER builds (GameBuild.hpp): combine missing, shop-unlocked smithing stones with native upgrade cost.
// No inventory injection, save editing, or global material/price parameter writes.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstdarg>
#include <cstring>
#include <cwchar>
#include "MinHook.h"
#include "QuoteCore.hpp"
#include "../GameBuild.hpp"
using P=uintptr_t;
static P base=0;
static const GameBuild::Build* build=nullptr;
static HANDLE logFile=INVALID_HANDLE_VALUE;
template<class T> static T read(P p,T fallback={}) {
    __try { return p>=0x10000 ? *reinterpret_cast<T*>(p) : fallback; }
    __except(EXCEPTION_EXECUTE_HANDLER) { return fallback; }
}
static void report(const char* fmt,...) {
    if(logFile==INVALID_HANDLE_VALUE) return;
    char line[1024]; SYSTEMTIME t; GetLocalTime(&t);
    int n=snprintf(line,sizeof(line),"%02d:%02d:%02d ",t.wHour,t.wMinute,t.wSecond);
    va_list ap; va_start(ap,fmt); vsnprintf(line+n,sizeof(line)-n-4,fmt,ap); va_end(ap);
    strcat_s(line,"\r\n"); DWORD done; WriteFile(logFile,line,(DWORD)strlen(line),&done,nullptr);
}
static P gameData() {
    P pg=read<P>(read<P>(base+build->gameDataMan)+8);
    P world=read<P>(base+build->worldChrMan), player=read<P>(read<P>(world+0x10EF8));
    unsigned level=read<unsigned>(pg+0x68);
    return pg && player && read<P>(player+0x580)==pg && level>=1 && level<=713 ? pg : 0;
}
static bool flagEnabled(uint32_t flag) {
    // Read-only event tree traversal; layout independently checked on this executable.
    P man=read<P>(base+build->eventFlagMan);
    if(read<unsigned>(man+0x1c)!=1000 || read<unsigned>(man+0x20)!=125) return false;
    P node=read<P>(read<P>(man+0x38)+8);
    unsigned group=flag/1000;
    for(int step=0;node && step<64;++step) {
        if(read<uint8_t>(node+0x19,1)) return false;
        unsigned key=read<unsigned>(node+0x20,UINT32_MAX);
        if(key==group) {
            unsigned mode=read<unsigned>(node+0x28);
            P location=read<P>(node+0x30);
            if(mode==1) {
                if(location>=read<unsigned>(man+0x24)) return false;
                location=read<P>(man+0x28)+location*125;
            } else if(mode!=2) return false;
            if(!location) return false;
            return (read<uint8_t>(location+(flag%1000)/8) & (1u<<(7-(flag%8))))!=0;
        }
        P next=read<P>(node+(key<group?0x10:0));
        if(next==node) return false;
        node=next;
    }
    return false;
}
static P shopRow(int id) {
    P repo=read<P>(base+build->soloParamRepository), e=read<P>(repo+0x88+0x48ull*27);
    e=read<P>(read<P>(e+0x80)+0x80);
    int count=read<uint16_t>(e+0xa);
    if(!e || count<1 || count>60000) return 0;
    int lo=0,hi=count-1;
    while(lo<=hi) {
        int mid=(lo+hi)/2; P row=e+0x40+0x18ull*mid;
        int key=read<int>(row,-1);
        if(key==id) { P off=read<P>(row+8); return off>0x40 && off<0x10000000 ? e+off : 0; }
        if(key<id) lo=mid+1; else hi=mid-1;
    }
    return 0;
}
static bool stonePrice(uint32_t item,int& price) {
    if((item&0xf0000000u)!=0x40000000u) return false;
    unsigned goods=item&0x0fffffffu; int rowId=0; uint32_t expectedFlag=0;
    const int regular[]{101808,101809,101811,101812,101814,101815,101816,101817};
    const int somber[]{101818,101819,101820,101821,101823,101824,101825,101826,101828};
    if(goods>=10100 && goods<=10107) { rowId=regular[goods-10100]; expectedFlag=11109751+(goods-10100)/2; }
    else if(goods>=10160 && goods<=10167) { rowId=somber[goods-10160]; expectedFlag=11109755+(goods-10160)/2; }
    else if(goods==10200) { rowId=somber[8]; expectedFlag=11109759; }
    else return false;
    P row=shopRow(rowId);
    if(!row || read<unsigned>(row)!=goods || read<uint8_t>(row+0x17)!=3 ||
       read<uint8_t>(row+0x18)!=0 || read<int16_t>(row+0x14)!=-1 ||
       read<uint16_t>(row+0x1a)!=1 || read<unsigned>(row+0x10)!=expectedFlag ||
       read<int>(row+0x1c)!=0 || read<float>(row+0x20)!=1.0f || !flagEnabled(expectedFlag)) return false;
    price=read<int>(row+4);
    return price>0 && price<=100000000;
}
using BuildCost=P(*)(P,P);
using Count=int(*)(const uint32_t*);
using Pay=P(*)(P,bool);
static BuildCost originalBuild=nullptr;
static Pay originalPay=nullptr;
static Count nativeCount=nullptr;
struct Detail {
    uint32_t weapon=0;
    int baseCost=0, count=0;
    AutoSmith::Quote quote{};
    AutoSmith::Material materials[6]{};
};
static thread_local Detail lastDetail{};
static bool applyQuote(P cost,P pair) {
    lastDetail={};
    if(!gameData() || read<uint8_t>(cost+8,255)!=0) return false;
    P begin=read<P>(cost+0x18),end=read<P>(cost+0x20);
    if(!begin || end<begin || (end-begin)%0x18 || end-begin>6*0x18) return false;
    int count=int((end-begin)/0x18);
    AutoSmith::Material materials[6]{};
    for(int i=0;i<count;++i) {
        P entry=begin+0x18ull*i;
        materials[i].item=read<uint32_t>(entry+8,UINT32_MAX);
        materials[i].required=read<int>(entry+0xc,-1);
        // Same held-inventory getter used by native affordability checks.
        materials[i].held=nativeCount(&materials[i].item);
        materials[i].purchasable=stonePrice(materials[i].item,materials[i].unitPrice);
    }
    int original=read<int>(cost+0xc,-1);
    AutoSmith::Quote q{};
    if(!AutoSmith::quote(original,materials,count,q) || !q.changed) return false;
    lastDetail.weapon=read<uint32_t>(pair,UINT32_MAX);
    lastDetail.baseCost=original; lastDetail.count=count; lastDetail.quote=q;
    for(int i=0;i<count;++i) lastDetail.materials[i]=materials[i];
    // This is a fresh, owned temporary quote created by the original function.
    // Native affordability, confirmation, payment, and upgrade use these same fields.
    __try {
        for(int i=0;i<count;++i) *reinterpret_cast<int*>(begin+0x18ull*i+0xc)=q.consume[i];
        *reinterpret_cast<int*>(cost+0xc)=q.runes;
    } __except(EXCEPTION_EXECUTE_HANDLER) { return false; }
    static thread_local uint64_t last=0;
    uint32_t weapon=read<uint32_t>(pair,UINT32_MAX);
    uint64_t key=weapon; key=key*1099511628211ull+q.runes;
    for(int i=0;i<count;++i) key=key*1099511628211ull+q.consume[i]+materials[i].item;
    if(key!=last) {
        last=key; report("quote targetWeapon=%u base=%d buyCost=%d total=%d",weapon,original,q.extra,q.runes);
        for(int i=0;i<count;++i) if(q.buy[i]) report("stone goods=%u required=%d held=%d buy=%d unit=%d consume=%d",materials[i].item&0xfffffff,materials[i].required,materials[i].held,q.buy[i],materials[i].unitPrice,q.consume[i]);
    }
    return true;
}
static P hookedBuild(P output,P pair) {
    P result=originalBuild(output,pair);
    applyQuote(result,pair);
    return result;
}
using Confirm=P(*)(P,P,P,P,P);
using Popup=P(*)(P,P,P,P);
using Compose=P(*)(P,P,P);
using Message=P(*)(P,int);
static Confirm originalConfirm=nullptr;
static Popup nativePopup=nullptr;
static Compose nativeCompose=nullptr;
static Message nativeMessage=nullptr;
static void releaseOperation(P& operation) {
    if(!operation) return;
    using Dec=int(*)(P);
    if(((Dec)(base+build->releaseRef))(operation+8)==1) {
        using Destroy=void(*)(P);
        ((Destroy)read<P>(read<P>(operation)))(operation);
    }
    operation=0;
}
static P hookedConfirm(P output,P owner,P beforeItem,P afterItem,P message) {
    // Snapshot the quote made immediately for afterItem by the native reinforcement builder.
    Detail detail=lastDetail;
    P result=originalConfirm(output,owner,beforeItem,afterItem,message);
    if(!detail.quote.changed || detail.weapon!=read<uint32_t>(afterItem+0x4c,UINT32_MAX) ||
       detail.quote.runes!=read<int>(afterItem+0x24,-1)) return result;
    wchar_t text[512]{}; size_t at=0;
    for(int i=0;i<detail.count;++i) {
        if(!detail.quote.buy[i]) continue;
        unsigned goods=detail.materials[i].item&0xfffffff;
        bool somber=goods>=10160;
        unsigned tier=goods==10200?9:goods-(somber?10160:10100)+1;
        int n=swprintf_s(text+at,512-at,L"%s〔%u〕缺%d个：%d卢恩\n",somber?L"失色锻造石":L"锻造石",tier,detail.quote.buy[i],detail.quote.buy[i]*detail.materials[i].unitPrice);
        if(n<0) return result;
        at+=n;
    }
    swprintf_s(text+at,512-at,L"补购%d＋强化%d卢恩\n合计%d卢恩，是否继续？",detail.quote.extra,detail.baseCost,detail.quote.runes);
    // Native message objects hold a non-owning format pointer and an initialized FSString.
    // The popup constructor formats and copies it to owned game UI text before returning.
    alignas(16) unsigned char rawMessage[0x40]{};
    nativeMessage((P)rawMessage,216000);
    if(read<P>((P)rawMessage+0x28)!=7) { report("unexpected native message layout; confirmation left unchanged"); return result; }
    *reinterpret_cast<P*>(rawMessage)=(P)text;
    P extra=0,combined=0;
    nativePopup((P)&extra,owner,afterItem+0x18,(P)rawMessage);
    if(!extra) { report("native detail popup construction failed"); return result; }
    // Same native sequence used for [confirmation -> reinforcement -> feedback].
    // Here: [detail confirmation -> original confirmation], then the existing native tail.
    nativeCompose((P)&extra,(P)&combined,output);
    releaseOperation(extra);
    *reinterpret_cast<P*>(output)=combined;
    report("detail confirmation inserted weapon=%u buyCost=%d forgeCost=%d total=%d",detail.weapon,detail.quote.extra,detail.baseCost,detail.quote.runes);
    return result;
}
static P hookedPay(P cost,bool record) {
    // Observational only: log actual native payment for test/recovery evidence.
    P pg=gameData(), begin=read<P>(cost+0x18),end=read<P>(cost+0x20);
    bool observed=pg && read<uint8_t>(cost+8,255)==0 && end>=begin && end-begin<=6*0x18 && (end-begin)%0x18==0;
    unsigned before=pg?read<unsigned>(pg+0x6c):0;
    if(observed) report("native payment begin runes=%u cost=%d",before,read<int>(cost+0xc));
    P result=originalPay(cost,record);
    if(observed && pg==gameData()) report("native payment end runes=%u delta=%lld",read<unsigned>(pg+0x6c),(long long)before-read<unsigned>(pg+0x6c));
    return result;
}
static bool bytesMatch(P address,const unsigned char* expected,size_t size) {
    unsigned char actual[32]{}; SIZE_T done=0;
    return size<=sizeof(actual) && ReadProcessMemory(GetCurrentProcess(),(void*)address,actual,size,&done) && done==size && memcmp(actual,expected,size)==0;
}
static DWORD WINAPI worker(void*) {
    base=(P)GetModuleHandleW(nullptr);
    wchar_t path[MAX_PATH]; GetModuleFileNameW(nullptr,path,MAX_PATH);
    wchar_t* slash=wcsrchr(path,L'\\'); if(!slash) return 0; slash[1]=0;
    wcscat_s(path,L"AutoSmithStones.log");
    logFile=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    build=GameBuild::detect(base);
    if(!build) { report("unsupported executable; disabled"); return 0; }
    const P buildAt=base+build->smithBuild, payAt=base+build->smithPay, countAt=base+build->smithCount, confirmAt=base+build->smithConfirm;
    const P popupAt=base+build->smithPopup, composeAt=base+build->smithCompose, messageAt=base+build->smithMessage;
    const unsigned char buildSig[]{0x48,0x8b,0xc4,0x48,0x89,0x48,0x08,0x55,0x57,0x41,0x56,0x48,0x8d,0x68,0xa1};
    const unsigned char paySig[]{0x40,0x55,0x56,0x57,0x48,0x8b,0xec,0x48,0x83,0xec,0x30};
    const unsigned char countSig[]{0x40,0x53,0x48,0x83,0xec,0x20};
    const unsigned char confirmSig[]{0x40,0x55,0x53,0x56,0x57,0x41,0x54,0x41,0x55,0x41,0x56,0x41,0x57};
    const unsigned char popupSig[]{0x4c,0x8b,0xdc,0x49,0x89,0x4b,0x08};
    const unsigned char composeSig[]{0x4c,0x89,0x44,0x24,0x18,0x48,0x89,0x54,0x24,0x10};
    const unsigned char messageSig[]{0x48,0x89,0x4c,0x24,0x08,0x53,0x48,0x83,0xec,0x40};
    // Wait for Steam's unpacked code; never patch an unmatched address.
    for(int i=0;i<120;++i) {
        if(bytesMatch(buildAt,buildSig,sizeof(buildSig)) && bytesMatch(payAt,paySig,sizeof(paySig)) && bytesMatch(countAt,countSig,sizeof(countSig))) break;
        Sleep(500);
    }
    if(!bytesMatch(buildAt,buildSig,sizeof(buildSig)) || !bytesMatch(payAt,paySig,sizeof(paySig)) || !bytesMatch(countAt,countSig,sizeof(countSig))) { report("native signature mismatch; disabled"); return 0; }
    if(!bytesMatch(confirmAt,confirmSig,sizeof(confirmSig)) || !bytesMatch(popupAt,popupSig,sizeof(popupSig)) ||
       !bytesMatch(composeAt,composeSig,sizeof(composeSig)) || !bytesMatch(messageAt,messageSig,sizeof(messageSig))) { report("native dialog signature mismatch; disabled"); return 0; }
    nativeCount=(Count)countAt;
    nativePopup=(Popup)popupAt; nativeCompose=(Compose)composeAt; nativeMessage=(Message)messageAt;
    if(MH_Initialize()!=MH_OK || MH_CreateHook((void*)buildAt,hookedBuild,(void**)&originalBuild)!=MH_OK ||
       MH_CreateHook((void*)payAt,hookedPay,(void**)&originalPay)!=MH_OK ||
       MH_CreateHook((void*)confirmAt,hookedConfirm,(void**)&originalConfirm)!=MH_OK) { report("hook setup failed; disabled"); return 0; }
    MH_QueueEnableHook((void*)buildAt); MH_QueueEnableHook((void*)payAt);
    MH_QueueEnableHook((void*)confirmAt);
    if(MH_ApplyQueued()!=MH_OK) { report("hook enable failed; disabled"); return 0; }
    report("AutoSmithStones 0.2.0 ready; game %s; native detail confirmation before reinforcement",build->version);
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH) { DisableThreadLibraryCalls(module); HANDLE t=CreateThread(nullptr,0,worker,nullptr,0,nullptr); if(t) CloseHandle(t); }
    return TRUE;
}
