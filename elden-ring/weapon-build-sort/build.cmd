@echo off
setlocal EnableDelayedExpansion
set "ROOT=%~dp0..\.."
set "MH=%ROOT%\third_party\MinHook"
set "OUT=%ROOT%\dist\elden-ring"
set "BUILD=%ROOT%\build\weapon-build-sort\native"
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
cl /nologo /std:c++20 /EHsc /O2 /Fe:test_sort.exe "%~dp0test_sort.cpp"
if errorlevel 1 goto :fail
test_sort.exe
if errorlevel 1 goto :fail
cl /nologo /utf-8 /std:c++20 /EHsc /O2 /c /I "%MH%\include" "%~dp0WeaponBuildSort.cpp"
if errorlevel 1 goto :fail
cl /nologo /O2 /c /I "%MH%\include" /I "%MH%\src" "%MH%\src\buffer.c" "%MH%\src\hook.c" "%MH%\src\trampoline.c" "%MH%\src\hde\hde64.c"
if errorlevel 1 goto :fail
link /nologo /DLL /OUT:"%OUT%\WeaponBuildSort.dll" WeaponBuildSort.obj buffer.obj hook.obj trampoline.obj hde64.obj
if errorlevel 1 goto :fail
popd
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Write-Verification.ps1"
if errorlevel 1 exit /b 1
exit /b 0
:fail
popd
exit /b 1

