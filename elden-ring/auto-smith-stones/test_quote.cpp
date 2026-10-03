#include "QuoteCore.hpp"
#include <cassert>
#include <cstdio>
using namespace AutoSmith;
int main() {
    Quote q; int checks=0;
    Material m[]{ {0x40002774,6,2,200,true}, {0x40002775,2,1,400,true} };
    assert(quote(300,m,2,q) && q.runes==1500 && q.extra==1200 && q.consume[0]==2 && q.buy[0]==4 && q.consume[1]==1); ++checks;
    m[0].held=0; assert(quote(300,m,1,q) && q.runes==1500 && q.consume[0]==0 && q.buy[0]==6); ++checks;
    m[0].held=6; assert(quote(300,m,1,q) && q.runes==300 && !q.changed); ++checks;
    m[0].purchasable=false; assert(quote(300,m,1,q) && q.runes==300); ++checks;
    m[0].held=5; Quote prior=q; assert(!quote(300,m,1,q) && q.runes==prior.runes && !q.changed); ++checks;
    m[0].purchasable=true; m[1].purchasable=false; assert(!quote(300,m,2,q) && q.runes==prior.runes); ++checks;
    m[0].held=999; assert(quote(300,m,1,q) && q.consume[0]==6 && q.runes==300); ++checks;
    m[0].held=0; m[0].unitPrice=INT_MAX; assert(!quote(300,m,1,q)); ++checks;
    m[0].unitPrice=0; assert(!quote(300,m,1,q)); ++checks;
    m[0].unitPrice=200; m[0].held=-1; assert(!quote(300,m,1,q)); ++checks;
    m[0].held=0; m[0].required=1000; assert(!quote(300,m,1,q)); ++checks;
    m[0].required=6; m[1]=m[0]; assert(!quote(300,m,2,q)); ++checks;
    assert(!quote(-1,m,1,q) && !quote(0,m,7,q)); ++checks;
    // Somber 9 has an eligible infinite shop; ancient dragon stones do not.
    Material somber{0x400027d8,1,0,25000,true};
    assert(quote(2000,&somber,1,q) && q.runes==27000); ++checks;
    Material ancient{0x4000279c,1,0,0,false};
    assert(!quote(2000,&ancient,1,q)); ++checks;
    assert(quote(0,nullptr,0,q) && q.runes==0 && !q.changed); ++checks;
    std::printf("%d quote checks passed; native confirmation requires game validation.\n",checks);
}
