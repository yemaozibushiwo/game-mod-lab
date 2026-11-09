// PBZ-only DWM forwarding proxy. Load UE4SS after early game initialization.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <string>
#include "exports.generated.h"
#pragma comment(lib,"shell32.lib")
#pragma comment(lib,"user32.lib")
extern "C" { FARPROC mProcs[ExportCount] = {}; }
static HMODULE selfModule;
static std::wstring directory(HMODULE module) {
    wchar_t buffer[32768]{};
    DWORD n=GetModuleFileNameW(module,buffer,32768);
    if(!n || n>=32768) return {};
    std::wstring path(buffer,n);
    auto slash=path.find_last_of(L"\\/");
    return slash==std::wstring::npos ? L"" : path.substr(0,slash+1);
}
static void note(const std::wstring& dir,const char* message) {
    HANDLE file=CreateFileW((dir+L"PBZDelayedUE4SS.log").c_str(),FILE_APPEND_DATA,
        FILE_SHARE_READ|FILE_SHARE_WRITE,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(file==INVALID_HANDLE_VALUE) return;
    DWORD written;
    WriteFile(file,message,static_cast<DWORD>(lstrlenA(message)),&written,nullptr);
    CloseHandle(file);
}
static DWORD WINAPI loadLater(void*) {
    const auto dir=directory(selfModule);
    if(dir.empty() || directory(nullptr)!=dir) return 0;
    wchar_t executable[32768]{};
    GetModuleFileNameW(nullptr,executable,32768);
    const wchar_t* name=wcsrchr(executable,L'\\');
    if(!name || _wcsicmp(name+1,L"PBZ.exe")) return 0;
    int count=0;
    auto args=CommandLineToArgvW(GetCommandLineW(),&count);
    bool disabled=false;
    if(args) {
        for(int i=0;i<count;++i) if(!wcscmp(args[i],L"--disable-ue4ss")) disabled=true;
        LocalFree(args);
    }
    if(disabled) { note(dir,"disabled by command line\r\n"); return 0; }
    // PatternSleuth uses Rayon, separate from UE4SS's SigScannerNumThreads.
    // This changes only this PBZ process, not the user's/system environment.
    if(!SetEnvironmentVariableW(L"RAYON_NUM_THREADS",L"1")) {
        note(dir,"cannot limit scanner thread count; UE4SS not loaded\r\n"); return 0;
    }
    note(dir,"0.1.1: RAYON_NUM_THREADS=1; waiting 10000 ms before loading UE4SS\r\n");
    Sleep(10000);
    if(GetModuleHandleW(L"UE4SS.dll")) {
        note(dir,"UE4SS already loaded; no duplicate load\r\n"); return 0;
    }
    HMODULE loaded=LoadLibraryW((dir+L"ue4ss\\UE4SS.dll").c_str());
    if(loaded) note(dir,"UE4SS LoadLibrary succeeded after delay\r\n");
    else {
        note(dir,"UE4SS LoadLibrary FAILED\r\n");
        MessageBoxW(nullptr,L"UE4SS could not be loaded. Check PBZDelayedUE4SS.log and restore the previous proxy if necessary.",
            L"PBZ delayed mod loader",MB_OK|MB_ICONERROR);
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE instance,DWORD reason,LPVOID) {
    if(reason!=DLL_PROCESS_ATTACH) return TRUE;
    selfModule=instance;
    DisableThreadLibraryCalls(instance);
    wchar_t system[32768]{};
    auto n=GetSystemDirectoryW(system,32768);
    if(!n || n>=32768) return FALSE;
    auto original=LoadLibraryW((std::wstring(system)+L"\\dwmapi.dll").c_str());
    if(!original) return FALSE;
    for(size_t i=0;i<ExportCount;++i) {
        mProcs[i]=GetProcAddress(original,ExportNames[i] ? ExportNames[i] : MAKEINTRESOURCEA(ExportOrdinals[i]));
        if(!mProcs[i]) return FALSE;
    }
    // No waiting under the loader lock; the worker runs after DLL initialization.
    HANDLE worker=CreateThread(nullptr,0,loadLater,nullptr,0,nullptr);
    if(!worker) return FALSE;
    CloseHandle(worker);
    return TRUE;
}
