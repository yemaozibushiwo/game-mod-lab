@echo off
setlocal EnableDelayedExpansion
set "ROOT=%~dp0..\.."
set "BUILD=%ROOT%\build\pbz-delayed-loader"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
for /f "usebackq delims=" %%I in (`"!VSWHERE!" -latest -products * -property installationPath`) do set "VS=%%I"
if not defined VS exit /b 1
call "!VS!\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 exit /b 1
python "%~dp0generate_proxy.py"
if errorlevel 1 exit /b 1
pushd "%BUILD%"
ml64 /nologo /c /Fodwmapi-exports.obj dwmapi.asm
if errorlevel 1 goto :fail
cl /nologo /std:c++17 /EHsc /O2 /W4 /MD /I . /c "%~dp0DelayedLoader.cpp"
if errorlevel 1 goto :fail
link /nologo /DLL /DYNAMICBASE /NXCOMPAT /OUT:dwmapi.dll /DEF:dwmapi.def DelayedLoader.obj dwmapi-exports.obj
if errorlevel 1 goto :fail
popd
exit /b 0
:fail
popd
exit /b 1
