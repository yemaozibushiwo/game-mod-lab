#pragma once
#include <cstdint>
#include <climits>

namespace AutoSmith {
struct Material {
    uint32_t item = 0;
    int required = 0, held = 0, unitPrice = 0;
    bool purchasable = false;
};
struct Quote {
    int runes = 0, extra = 0;
    int consume[6]{};
    int buy[6]{};
    bool changed = false;
};
// All-or-nothing quote. Only the game's native confirmation path pays it.
inline bool quote(int baseCost, const Material* materials, int count, Quote& result) {
    if (baseCost < 0 || count < 0 || count > 6) return false;
    Quote q{};
    int64_t extra = 0;
    for (int i=0; i<count; ++i) {
        const auto& m=materials[i];
        if (m.required<0 || m.required>999 || m.held<0 || m.held>9999) return false;
        for (int j=0; j<i; ++j) if (materials[j].item==m.item) return false;
        q.consume[i]=m.required;
        if (m.held>=m.required) continue;
        if (!m.purchasable || m.unitPrice<=0) return false;
        q.consume[i]=m.held;
        q.buy[i]=m.required-m.held;
        extra+=int64_t(q.buy[i])*m.unitPrice;
        q.changed=true;
    }
    if (extra+baseCost>INT_MAX) return false;
    q.extra=int(extra); q.runes=baseCost+q.extra; result=q;
    return true;
}
}
