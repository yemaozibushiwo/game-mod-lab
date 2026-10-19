#include "SortCore.hpp"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <vector>
#include <fstream>
#include <sstream>
#include <tuple>
static int checks=0;
static void check(bool value) { ++checks; if(!value) { std::fprintf(stderr,"Check %d failed\n",checks); std::exit(1); } }
int main(int argc,char** argv) {
    using namespace BuildSort;
    Weapon strength{{80,20,0,0,0},{1,1,1,1,1},{16,9,0,0,0}};
    Weapon dex=strength; dex.scaling={20,80,0,0,0};
    check(rank(strength).group==0 && rank(strength).requirement==16);
    check(rank(dex).group==1 && rank(dex).requirement==9);
    Weapon magic=dex; magic.scaling={20,80,120,0,0}; magic.requirements[2]=24;
    check(rank(magic).group==2 && rank(magic).requirement==24);
    Weapon reinforced=strength; reinforced.scaling={40,35,0,0,0}; reinforced.reinforcement={1,2,1,1,1};
    check(rank(reinforced).group==1);
    Weapon easier=strength; easier.requirements[0]=15; easier.scaling={1,0,0,0,0};
    check(rank(easier).key<rank(strength).key);
    Weapon stronger=strength; stronger.scaling[0]=81;
    check(rank(stronger).key<rank(strength).key);
    Weapon tied=strength; tied.scaling[1]=80;
    check(rank(tied).group==0);
    Weapon none; check(rank(none).group==5);
    Weapon arc; arc.scaling[4]=1; arc.requirements[4]=255;
    check(rank(arc).key<rank(none).key && rank(none).key<invalidKey);
    Weapon corrupt; corrupt.scaling={NAN,INFINITY,-1,0,0};
    check(rank(corrupt).group==5);
    check(persisted(property,20801)==20801);
    check(persisted(property|0x80000000u,104)==(104u|0x80000000u));
    check(persisted(20800,104)==20800);
    check(presented(20801,true,20801)==property);
    check(presented(20801u|0x80000000u,true,20801)==(property|0x80000000u));
    check(presented(20800,true,20801)==20800);
    check(presented(20801,false,20801)==20801);
    int previous=-1;
    for(int group=0;group<5;++group) for(int requirement=0;requirement<=255;++requirement) {
        Weapon value; value.scaling[group]=1100; value.requirements[group]=uint8_t(requirement);
        int smallest=rank(value).key;
        value.scaling[group]=0.01f;
        int largest=rank(value).key;
        check(previous<smallest && smallest<=largest && largest<rank(none).key);
        previous=largest;
    }
    std::printf("%d sorting/session checks passed\n",checks);
    if(argc==2) {
        std::ifstream file(argv[1]); check(bool(file));
        std::string line;
        std::vector<std::tuple<int,int,int,int>> ranks;
        while(std::getline(file,line)) {
            std::istringstream fields(line); Weapon weapon;
            for(auto& value:weapon.scaling) fields>>value;
            for(auto& value:weapon.reinforcement) fields>>value;
            for(auto& value:weapon.requirements) { int v; fields>>v; value=uint8_t(v); }
            int expectedGroup,expectedRequirement; fields>>expectedGroup>>expectedRequirement;
            check(!fields.fail());
            Rank actual=rank(weapon);
            check(actual.group==expectedGroup && actual.requirement==expectedRequirement);
            ranks.emplace_back(actual.key,actual.group,actual.requirement,-int(std::round(actual.scaling*100)));
        }
        check(!ranks.empty());
        std::sort(ranks.begin(),ranks.end());
        for(size_t i=1;i<ranks.size();++i) {
            auto& a=ranks[i-1]; auto& b=ranks[i];
            check(std::tie(std::get<1>(a),std::get<2>(a),std::get<3>(a))<=std::tie(std::get<1>(b),std::get<2>(b),std::get<3>(b)));
        }
        std::printf("%zu actual weapon/upgrade variants verified\n",ranks.size());
    }
}
