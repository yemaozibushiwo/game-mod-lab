#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>

namespace gourd {
struct Conversion { int charges, perCharge, bonus, maxHp, hp; };
// Match the game's single-precision healing arithmetic and truncation per use.
inline Conversion convert(int nativeMax, int nativeHp, int charges,
                          float percent, int points, float multiplier) {
    if(nativeMax<=0 || nativeMax>100000 || nativeHp<=0 || charges<0 || charges>10 ||
       !std::isfinite(percent) || !std::isfinite(multiplier) || percent<0 || percent>100 ||
       points<0 || points>10000 || multiplier<=0 || multiplier>10) return {};
    float percentAfter=std::min(100.0f,percent*multiplier);
    float pointAfter=std::min(9999.0f,float(points)*multiplier);
    int per=int(float(nativeMax)*percentAfter/100.0f+pointAfter);
    int64_t bonus=int64_t(per)*charges;
    if(per<=0 || bonus>1000000) return {};
    return {charges,per,int(bonus),nativeMax+int(bonus),
            std::clamp(nativeHp,0,nativeMax)+int(bonus)};
}
}
