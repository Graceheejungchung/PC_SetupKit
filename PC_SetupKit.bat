@echo off
cd /d "%~dp0"
if exist "%~dp0Update.ps1" powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0PC_SetupKit.ps1"
echo.
pause
