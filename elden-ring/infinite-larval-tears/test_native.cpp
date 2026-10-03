// Run the actual detour with a synchronous native argument-builder substitute.
#include "InfiniteLarvalTears.cpp"
#include <cstdlib>
static int checks=0,calls=0,capturedDelta=0,capturedGoods=0;
static bool nativeResult=true;
static void check(bool ok,const char* name) {
    ++checks; if(!ok) { printf("FAIL: %s\n",name); std::exit(1); }
}
static bool capture(const Tears::Event* event,P machine,P context,P output) {
    ++calls;
    check(event->bank==1&&event->id==52&&machine&&context==123&&output==456,"native command/context preserved");
    check(Tears::integer(event->args[1],capturedGoods)&&Tears::integer(event->args[2],capturedDelta),"native expressions remain evaluable");
    return nativeResult;
}
int main() {
    unsigned char zero[]{0x40,0xa1},minus[]{0x3f,0xa1},category[]{0x43,0xa1};
    unsigned char base[]{0x82,0xf9,0x1f,0,0,0xa1},dlc[]{0x82,0xe1,0xa3,0x1e,0,0xa1};
    unsigned char text[]{0x82,0x80,0xb1,0x4f,0x01,0xa1}; // 22000000
    Tears::Arg menuArgs[]{zero,text,minus}; Tears::Event entry[]{{1,19,menuArgs},{1,113,{}}};
    Tears::State state{}; state.entry=entry;
    Tears::Group group{0,std::span<Tears::State>(&state,1),&state};
    alignas(8) unsigned char machine[0x30]{};
    *reinterpret_cast<Tears::Group**>(machine+0x28)=&group;
    Tears::Arg args[]{category,base,minus}; Tears::Event event{1,52,args};
    originalFill=capture;
    check(hookedFill(&event,(P)machine,123,456)&&calls==1&&capturedDelta==0&&capturedGoods==8185,"base tear actual detour");
    args[1]=dlc;
    check(hookedFill(&event,(P)machine,123,456)&&calls==2&&capturedDelta==0&&capturedGoods==2008033,"DLC tear actual detour");
    check(event.args.data()==args&&args[2].data()==minus,"source spans and bytecode untouched");
    int value=0; check(Tears::integer(args[2],value)&&value==-1,"source consumption stays minus one");
    enabled=false; hookedFill(&event,(P)machine,123,456); check(capturedDelta==-1,"disabled actual detour delegates unchanged"); enabled=true;
    state.entry=std::span<Tears::Event>(entry,1); hookedFill(&event,(P)machine,123,456); check(capturedDelta==-1,"Boc-style delivery delegates unchanged"); state.entry=entry;
    *reinterpret_cast<Tears::Group**>(machine+0x28)=(Tears::Group*)1;
    hookedFill(&event,(P)machine,123,456); check(capturedDelta==-1,"inaccessible group caught before modification");
    *reinterpret_cast<Tears::Group**>(machine+0x28)=&group;
    nativeResult=false; unsigned count=prevented.load();
    check(!hookedFill(&event,(P)machine,123,456)&&prevented.load()==count,"native failure result and logging count preserved");
    nativeResult=true;
    int beforeCalls=calls;
    for(int n=0;n<100;++n) { hookedFill(&event,(P)machine,123,456); if(capturedDelta!=0) std::exit(1); }
    check(calls==beforeCalls+100&&Tears::integer(args[2],value)&&value==-1,"100 actual detour calls preserve source");
    printf("PASS: %d native detour checks (including 100 consecutive calls)\n",checks);
}
