@echo off
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
set "MH=%ROOT%\third_party\MinHook"
set "OUT=%ROOT%\dist\elden-ring"
set "BUILD=%ROOT%\build\elden-ring"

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
cl /nologo /std:c++20 /EHsc /O2 /c /I "%MH%\include" "%~dp0CrimsonPool.cpp"
if errorlevel 1 goto :fail
cl /nologo /O2 /c /I "%MH%\include" /I "%MH%\src" "%MH%\src\buffer.c" "%MH%\src\hook.c" "%MH%\src\trampoline.c" "%MH%\src\hde\hde64.c"
if errorlevel 1 goto :fail
link /nologo /DLL /OUT:"%OUT%\CrimsonPool.dll" CrimsonPool.obj buffer.obj hook.obj trampoline.obj hde64.obj
if errorlevel 1 goto :fail
cl /nologo /std:c++20 /EHsc /O2 /c /I "%MH%\include" "%~dp0InfiniteFP.cpp"
if errorlevel 1 goto :fail
link /nologo /DLL /OUT:"%OUT%\InfiniteFP.dll" InfiniteFP.obj buffer.obj hook.obj trampoline.obj hde64.obj
if errorlevel 1 goto :fail
cl /nologo /std:c++20 /EHsc /O2 /c "%~dp0GreatRuneAlways.cpp"
if errorlevel 1 goto :fail
link /nologo /DLL /OUT:"%OUT%\GreatRuneAlways.dll" GreatRuneAlways.obj
if errorlevel 1 goto :fail
popd
call "%~dp0infinite-larval-tears\build.cmd"
if errorlevel 1 exit /b 1
exit /b 0
:fail
popd
exit /b 1
