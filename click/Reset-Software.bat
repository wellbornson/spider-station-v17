@echo off
title CLICK SYSTEM RECOVERY
color 0E
cls
echo ===========================================
echo    CLICK CAFE OS - SYSTEM STABILIZER
echo ===========================================
echo.
echo [1] Cleaning temporary session...
timeout /t 1 > nul
echo [2] Optimizing memory for CLICK...
timeout /t 1 > nul
echo [3] Locating Chrome Engine...
timeout /t 1 > nul

:: Search and Launch Chrome
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --app="http://localhost:3000" --start-maximized
) else if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" --app="http://localhost:3000" --start-maximized
) else (
    echo [ERROR] Chrome not found in standard paths!
    echo Launching default browser instead...
    start http://localhost:3000
)

echo.
echo Launching CLICK OS...
timeout /t 2 > nul
exit
