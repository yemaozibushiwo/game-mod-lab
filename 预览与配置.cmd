@echo off
setlocal
if not exist "%~dp0dist\mod-manager\ModManager.exe" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mod-manager\Build.ps1"
  if errorlevel 1 (pause & exit /b 1)
)
start "" "%~dp0dist\mod-manager\ModManager.exe"
