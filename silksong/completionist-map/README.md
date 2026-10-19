# Completionist Map 1.0.3

Installed from the author's Thunderstore release:
https://thunderstore.io/c/hollow-knight-silksong/p/Yoraiz0r/Completionist_Map/

The complete original CompletionistMap folder (DLL, PDB, and 18 JSON data files) is installed in the game's BepInEx/plugins/CompletionistMap directory. Original binary is unmodified. Interactive Map and its configuration are archived outside plugins; earlier Pharloom Atlas remains disabled.

Configuration: BepInEx/config/yorai.completionistmap.cfg. Pins appear on the native detailed map in explored areas. All author-default categories remain enabled. The category controls and pin tooltips use the mouse. Some entries may remain in English.

Disabled scene HUD markers, mouse takeover of the native marker-placement cursor, debug teleport, duplicate compass behavior, and early Abyss map access. Existing BonfireTeleport, BetterMap, AlwaysCompass and other plugins are preserved. Native map bench teleport continues using the existing plugin, rather than Completionist Map's debug teleport.

Static validation: 492 external member references resolved; 16 named Harmony patch targets checked (including unused developer QOL targets). The plugin entry point only installs MapPatches; QOLPatches and QOLContent are not activated. All packaged JSON files parse and installed file hashes match. This does not establish runtime compatibility. The game was not started, as requested.

Run Install.ps1 from the repository root while the game is closed. It validates interfaces, backs up configuration and saves, installs the original package, archives Interactive Map, and records hashes and backup location in build/silksong/completionist-map/install-report.json. Package and backup are local build outputs and are not redistributed.
