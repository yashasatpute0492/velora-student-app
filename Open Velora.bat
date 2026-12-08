@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title Velora Launcher

echo ==================================================
echo   Velora - Make your college days flow.
echo ==================================================
echo.
echo Checking Node.js and starting Vite...

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\launch-velora.ps1" %*
if errorlevel 1 (
  echo.
  echo [!] Velora could not start. Review the error message above.
  pause
  exit /b 1
)
exit /b 0
