@echo off
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
set "MH=%ROOT%\third_party\MinHook"
set "OUT=%ROOT%\dist\sekiro"
set "BUILD=%ROOT%\build\sekiro"

where cl >nul 2>&1
if errorlevel 1 (
  set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
  if not exist "!VSWHERE!" (echo MSVC x64 compiler not found. & exit /b 1)
  for /f "usebackq delims=" %%I in (`"!VSWHERE!" -latest -products * -property installationPath`) do set "VS=%%I"
  if not defined VS (echo Visual Studio not found. & exit /b 1)
  call "!VS!\VC\Auxiliary\Build\vcvars64.bat" >nul
  if errorlevel 1 exit /b 1
)

if not exist "%BUILD%" mkdir "%BUILD%"
if not exist "%OUT%" mkdir "%OUT%"
pushd "%BUILD%"
cl /nologo /O2 /MT /std:c++17 /EHsc "%~dp0tests.cpp" /Fe:tests.exe
if errorlevel 1 goto :fail
tests.exe
if errorlevel 1 goto :fail
cl /nologo /O2 /W4 /MT /LD /std:c++17 /EHsc /I "%MH%\include" "%~dp0GourdHealth.cpp" "%MH%\src\buffer.c" "%MH%\src\hook.c" "%MH%\src\trampoline.c" "%MH%\src\hde\hde64.c" /link /OUT:"%OUT%\GourdHealth.asi"
if errorlevel 1 goto :fail
cl /nologo /O2 /W4 /MT /LD /std:c++17 /EHsc /I "%MH%\include" "%~dp0GourdHealthHUD.cpp" "%MH%\src\buffer.c" "%MH%\src\hook.c" "%MH%\src\trampoline.c" "%MH%\src\hde\hde64.c" /link /OUT:"%OUT%\GourdHealthHUD.asi"
if errorlevel 1 goto :fail
cl /nologo /O2 /W4 /MT /LD /std:c++17 /EHsc "%~dp0InfiniteGoods.cpp" /link /OUT:"%OUT%\InfiniteGoods.asi"
if errorlevel 1 goto :fail
cl /nologo /O2 /W4 /MT /LD /std:c++17 /EHsc "%~dp0InfiniteBuffs.cpp" /link /OUT:"%OUT%\InfiniteBuffs.asi"
if errorlevel 1 goto :fail
popd
exit /b 0
:fail
popd
exit /b 1
