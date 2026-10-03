#pragma once
#include <cstdint>
#include <cstddef>
#include <cstring>
#include <span>

namespace Tears {
// ER's loaded ESD representation. Sizes/offsets checked against 1.17.1 code.
using Arg = std::span<const unsigned char>;
struct Event { int bank, id; std::span<Arg> args; };
struct State {
    int id;
    std::span<void*> transitions;
    std::span<Event> entry, exit, tick;
};
struct Group { int id; std::span<State> states; State* initial; };
static_assert(sizeof(Event)==0x18 && offsetof(Event,args)==8);
static_assert(sizeof(State)==0x48 && offsetof(State,entry)==0x18);
static_assert(sizeof(Group)==0x20 && offsetof(Group,states)==8);

inline bool integer(Arg arg, int& result) {
    if(arg.size()==2 && arg[0]<=0x7f && arg[1]==0xa1) {
        result=int(arg[0])-64; return true;
    }
    if(arg.size()==6 && arg[0]==0x82 && arg[5]==0xa1) {
        std::memcpy(&result,arg.data()+1,4); return true;
    }
    return false; // Never evaluate dynamic or malformed expressions ourselves.
}
inline bool consumption(const Event& event, int& goods) {
    if(event.bank!=1 || event.id!=52 || event.args.size()!=3) return false;
    int category=0,delta=0;
    return integer(event.args[0],category) && category==3 &&
           integer(event.args[1],goods) && (goods==8185 || goods==2008033) &&
           integer(event.args[2],delta) && delta==-1;
}
inline bool rebirth(const Group* group) {
    if(!group || group->states.empty() || group->states.size()>1024) return false;
    bool menu=false,reallocate=false;
    for(const State& state:group->states) {
        if(state.entry.size()>128) return false;
        for(const Event& event:state.entry) {
            if(event.bank!=1) continue;
            if(event.id==113 && event.args.empty()) reallocate=true;
            int message=0;
            if(event.id==19 && event.args.size()==3 &&
               integer(event.args[1],message) && message==22000000) menu=true;
        }
    }
    // Rennala's Rebirth menu plus ReallocateAttributes in the same group.
    // Boc's quest hands in the same items; its groups must remain unchanged.
    return menu && reallocate;
}
inline bool intercept(bool enabled,const Event& event,const Group* group,int& goods) {
    return enabled && consumption(event,goods) && rebirth(group);
}
}
