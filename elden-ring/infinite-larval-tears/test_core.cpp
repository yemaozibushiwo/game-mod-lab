#include "TearCore.hpp"
#include <array>
#include <cstdio>
#include <cstdlib>
static int checks=0;
static void check(bool ok,const char* name) { ++checks; if(!ok) { printf("FAIL: %s\n",name); std::exit(1); } }
static std::array<unsigned char,6> number(int value) {
    std::array<unsigned char,6> data{0x82,0,0,0,0,0xa1}; std::memcpy(data.data()+1,&value,4); return data;
}
int main() {
    using namespace Tears;
    unsigned char goods[]{0x43,0xa1},negative[]{0x3f,0xa1},zero[]{0x40,0xa1};
    auto base=number(8185),dlc=number(2008033),message=number(22000000);
    Arg menuArgs[]{zero,message,negative}; Event menu[]{ {1,19,menuArgs},{1,113,{}} };
    State states[1]{}; states[0].entry=menu; Group group{0,states,states};
    Arg args[]{goods,base,negative}; Event consume{1,52,args}; int item=0;
    check(intercept(true,consume,&group,item)&&item==8185,"base tear rebirth");
    args[1]=dlc; check(intercept(true,consume,&group,item)&&item==2008033,"DLC tear rebirth");
    check(!intercept(false,consume,&group,item),"disabled follows native consumption");
    check(!intercept(true,consume,nullptr,item),"missing context falls through");
    states[0].entry=std::span<Event>(menu,1); check(!intercept(true,consume,&group,item),"Boc/delivery without reallocation excluded");
    states[0].entry=std::span<Event>(menu+1,1); check(!intercept(true,consume,&group,item),"other reallocation menus excluded");
    states[0].entry=menu; args[2]=zero; check(!consumption(consume,item),"zero change untouched");
    auto gain=number(1); args[2]=gain; check(!consumption(consume,item),"picking up tears untouched");
    args[2]=negative; auto stone=number(10100); args[1]=stone; check(!consumption(consume,item),"other materials untouched");
    args[1]=base; auto weapon=number(0); args[0]=weapon; check(!consumption(consume,item),"other item category untouched");
    args[0]=goods; consume.bank=5; check(!consumption(consume,item),"conditional bank untouched");
    consume.bank=1; consume.id=104; check(!consumption(consume,item),"other command untouched"); consume.id=52;
    unsigned char malformed[]{0x3f,0x00},dynamic[]{0x43,0x85,0xa1};
    int parsed=0; check(!integer(malformed,parsed)&&!integer(dynamic,parsed),"invalid and dynamic expressions rejected");
    auto min=number(INT32_MIN),max=number(INT32_MAX); check(integer(min,parsed)&&parsed==INT32_MIN&&integer(max,parsed)&&parsed==INT32_MAX,"full signed integer range");
    consume.args=std::span<Arg>(args,2); check(!consumption(consume,item),"argument count guarded"); consume.args=args;
    // Same local views as the detour: repeated native dispatch receives zero; the
    // source script still contains -1. This tests lifetime and preservation together.
    int inventory=1;
    for(int n=0;n<100;++n) {
        check(intercept(true,consume,&group,item),"repeated rebirth interception");
        Arg replaced[]{args[0],args[1],zero}; Event local{1,52,replaced};
        check(integer(local.args[2],parsed)&&parsed==0,"native quantity argument zero");
        inventory+=parsed;
    }
    check(inventory==1&&integer(consume.args[2],parsed)&&parsed==-1,"100 reuses preserve inventory and original bytecode");
    printf("PASS: %d checks\n",checks);
}
