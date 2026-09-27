#include "pool_math.h"
#include <cassert>
#include <cstdio>
int main(){
 auto x=gourd::convert(100,100,3,30,0,1);assert(x.maxHp==190&&x.hp==190&&x.charges==3);
 x=gourd::convert(100,50,2,30,0,1);assert(x.maxHp==160&&x.hp==110);
 x=gourd::convert(100,50,0,30,0,1);assert(x.maxHp==100&&x.hp==50&&x.bonus==0);
 x=gourd::convert(480,480,5,40,0,1.2f);assert(x.perCharge==230&&x.maxHp==1630);
 auto first=gourd::convert(100,100,3,30,0,1);
 auto again=gourd::convert(100,100,0,30,0,1);assert(first.bonus==90&&again.bonus==0);
 auto rest=gourd::convert(100,100,3,30,0,1);assert(rest.maxHp==first.maxHp);
 x=gourd::convert(120,120,3,30,0,1);assert(x.maxHp==228);
 assert(gourd::convert(100,0,3,30,0,1).charges==0);
 assert(gourd::convert(100,100,11,30,0,1).charges==0);
 assert(gourd::convert(100,100,3,30,0,0).charges==0);
 assert(gourd::convert(100,100,3,NAN,0,1).charges==0);
 puts("11 arithmetic/edge-case checks passed.");
}
