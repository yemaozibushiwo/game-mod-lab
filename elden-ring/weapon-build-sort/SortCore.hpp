#pragma once
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>

namespace BuildSort {
// Attribute order: STR, DEX, INT, FAI, ARC; 5 denotes no scaling.
struct Weapon {
    std::array<float,5> scaling{};
    std::array<float,5> reinforcement{1,1,1,1,1};
    std::array<uint8_t,5> requirements{};
};
struct Rank { int group=5; int requirement=0; float scaling=0; int key=1280999999; };
inline Rank rank(const Weapon& weapon) {
    Rank result;
    for(int i=0;i<5;++i) {
        float value=weapon.scaling[i]*weapon.reinforcement[i];
        // Invalid modded parameters cannot become a dominant attribute.
        if(std::isfinite(value) && value>result.scaling) {
            result.group=i; result.scaling=value;
            result.requirement=weapon.requirements[i];
        }
    }
    // Each requirement has a disjoint million-wide interval. Finite scaling
    // is quantized to 0.01 param units; the observed ER maximum is < 1100.
    int strength=result.scaling>=9999.99f ? 999999 : int(std::round(result.scaling*100));
    result.key=(result.group*256+result.requirement)*1000000+(999999-strength);
    return result;
}
inline constexpr int invalidKey=std::numeric_limits<int>::max();
inline constexpr uint32_t property=900001;
inline constexpr int message=99009901;
inline uint32_t persisted(uint32_t requested,uint32_t nativeProperty) {
    return (requested&0x7fffffffu)==property ? (requested&0x80000000u)|nativeProperty : requested;
}
inline uint32_t presented(uint32_t nativeValue,bool enabled,uint32_t fallback) {
    return enabled && (nativeValue&0x7fffffffu)==fallback ?
        (nativeValue&0x80000000u)|property : nativeValue;
}
}
