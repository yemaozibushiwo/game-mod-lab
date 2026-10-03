@echo off
setlocal EnableDelayedExpansion
set "ROOT=%~dp0..\.."
set "MH=%ROOT%\third_party\MinHook"
set "OUT=%ROOT%\dist\elden-ring"
set "BUILD=%ROOT%\build\infinite-larval-tears\native"
where cl >nul 2>&1
if errorlevel 1 (
  set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
  for /f "usebackq delims=" %%I in (`"!VSWHERE!" -latest -products * -property installationPath`) do set "VS=%%I"
  if not defined VS exit /b 1
  call "!VS!\VC\Auxiliary\Build\vcvars64.bat" >nul
  if errorlevel 1 exit /b 1
)
if not exist "%BUILD%" mkdir "%BUILD%"
if not exist "%OUT%" mkdir "%OUT%"
pushd "%BUILD%"
cl /nologo /MT /std:c++20 /EHsc /O2 /Fe:test_core.exe "%~dp0test_core.cpp"
if errorlevel 1 goto :fail
test_core.exe
if errorlevel 1 goto :fail
cl /nologo /MT /std:c++20 /EHsc /O2 /c /I "%MH%\include" "%~dp0InfiniteLarvalTears.cpp"
if errorlevel 1 goto :fail
cl /nologo /MT /O2 /c /I "%MH%\include" /I "%MH%\src" "%MH%\src\buffer.c" "%MH%\src\hook.c" "%MH%\src\trampoline.c" "%MH%\src\hde\hde64.c"
if errorlevel 1 goto :fail
cl /nologo /MT /std:c++20 /EHsc /O2 /I "%MH%\include" /Fe:test_native.exe "%~dp0test_native.cpp" buffer.obj hook.obj trampoline.obj hde64.obj
if errorlevel 1 goto :fail
test_native.exe
if errorlevel 1 goto :fail
link /nologo /DLL /OUT:"%OUT%\InfiniteLarvalTears.dll" InfiniteLarvalTears.obj buffer.obj hook.obj trampoline.obj hde64.obj
if errorlevel 1 goto :fail
popd
exit /b 0
:fail
popd
exit /b 1
