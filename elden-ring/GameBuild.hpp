// Addresses for each eldenring.exe build checked against its machine code.
// Mods activate only on an exact PE timestamp + image size match, and still
// compare the target bytes before hooking anything.
#pragma once
#include <windows.h>
#include <cstdint>

namespace GameBuild {
struct Build {
    const char* version;
    DWORD timestamp, imageSize;
    // Static singletons in .data
    uint32_t gameDataMan, worldChrMan, eventFlagMan, soloParamRepository;
    // CrimsonPool / InfiniteFP: player stat module setters
    uint32_t setMaxHp, recalcHp, setFp;
    // InfiniteLarvalTears: ESD argument builder and its verified call site
    uint32_t esdArguments, esdArgumentsCall;
    // WeaponBuildSort
    uint32_t sortList, sortMessage, sortSelect, sortConfig, sortProperty, sortLookup, sortSetInteger, configOwner;
    // AutoSmithStones
    uint32_t releaseRef, smithBuild, smithPay, smithCount, smithConfirm, smithPopup, smithCompose, smithMessage;
};

inline constexpr Build builds[]{
    {"1.17.1",0x6A96B418,0x05E0DA00,
     0x3D61F98,0x3D69FF8,0x3D6C4B8,0x3D85F58,
     0x438870,0x437F10,0x438900,
     0x208AD90,0x208A755,
     0x8501B0,0x7617C0,0x8F9190,0x81B900,0x86F040,0x86ECF0,0x874C70,0x256330,
     0x1EBC070,0x7879C0,0x786CE0,0x785F90,0x79DED0,0x79E420,0x7A8A30,0x760A20},
    // 2026-10-20 Steam update (file version 2.7.2.0). Mapped from the 1.17.1
    // live code dump: every target is instruction-identical apart from
    // relocated RIP/branch displacements and jump-table bases.
    {"2.7.2.0",0x6AABF7E7,0x05DFD600,
     0x3D64FB8,0x3D6D018,0x3D6F4D8,0x3D88F78,
     0x438900,0x437FA0,0x438990,
     0x208C4C0,0x208BE85,
     0x850660,0x761C70,0x8F9640,0x81BDB0,0x86F4F0,0x86F1A0,0x875120,0x256330,
     0x1EBD760,0x787E70,0x787190,0x786440,0x79E380,0x79E8D0,0x7A8EE0,0x760ED0},
};

inline const IMAGE_NT_HEADERS64* headers(uintptr_t base) {
    auto dos=reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
    return reinterpret_cast<const IMAGE_NT_HEADERS64*>(base+dos->e_lfanew);
}
inline const Build* detect(uintptr_t base) {
    auto nt=headers(base);
    for(auto& build:builds)
        if(nt->FileHeader.TimeDateStamp==build.timestamp && nt->OptionalHeader.SizeOfImage==build.imageSize) return &build;
    return nullptr;
}
}
