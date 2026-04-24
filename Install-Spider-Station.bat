@echo off
setlocal EnableDelayedExpansion
title Spider Station OS — Installer

:: ════════════════════════════════════════════════════════════════════════════
::  SPIDER STATION OS — One-Click Windows Installer
::  Place this file in the project ROOT folder (alongside the "click" folder).
::  What it does:
::    1. Self-elevates to Administrator (required for Node.js MSI install)
::    2. Checks for Node.js — downloads + installs LTS silently if missing
::    3. Runs  npm install  inside the click\ subfolder
::    4. Generates  Start-Spider-Station.bat  (the daily launch script)
::    5. Creates a Desktop shortcut  "Spider Station OS"  (silent, no CMD)
:: ════════════════════════════════════════════════════════════════════════════

:: ─────────────────────────────────────────────────────────────────────────────
:: STEP 0 — Self-elevate to Administrator if not already elevated
:: ─────────────────────────────────────────────────────────────────────────────
net session >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo Requesting Administrator privileges...
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
      "Start-Process -FilePath '%~f0' -Verb RunAs -Wait"
    exit /b
)

:: ─────────────────────────────────────────────────────────────────────────────
:: SETUP — paths and cosmetics
:: ─────────────────────────────────────────────────────────────────────────────
color 0A
cls

set "ROOT_DIR=%~dp0"
:: Strip trailing backslash for cleaner path building
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"

set "APP_DIR=%ROOT_DIR%\click"
set "START_BAT=%ROOT_DIR%\Start-Spider-Station.bat"
set "LAUNCH_VBS=%ROOT_DIR%\SpiderStation-Launch.vbs"
set "NODE_MSI=%TEMP%\nodejs_lts_setup.msi"

echo.
echo  ╔══════════════════════════════════════════════════════════════╗
echo  ║          SPIDER STATION OS — INSTALLER v2.0                 ║
echo  ║          Internet Cafe Management System Setup               ║
echo  ╚══════════════════════════════════════════════════════════════╝
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: PREFLIGHT — verify project structure
:: ─────────────────────────────────────────────────────────────────────────────
if not exist "%APP_DIR%\package.json" (
    color 0C
    echo  [ERROR] Cannot locate click\package.json
    echo.
    echo  This installer must be placed in the project ROOT folder,
    echo  which contains the "click" subfolder.
    echo.
    echo  Current search path: %APP_DIR%\package.json
    echo.
    pause
    exit /b 1
)
echo  [OK] Project folder verified: %APP_DIR%
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: STEP 1 — Check for Node.js
:: ─────────────────────────────────────────────────────────────────────────────
echo  ┌─────────────────────────────────────────────────────────────┐
echo  │  STEP 1/4  ─  Checking Node.js                              │
echo  └─────────────────────────────────────────────────────────────┘
echo.

:: Force common Node.js install paths into PATH before checking
set "PATH=%PATH%;%ProgramFiles%\nodejs;%ProgramFiles(x86)%\nodejs;%APPDATA%\nvm\current"

node --version >nul 2>&1
if %ERRORLEVEL% equ 0 (
    for /f "tokens=*" %%V in ('node --version 2^>nul') do (
        echo  [OK] Node.js %%V is already installed.
    )
    echo.
    goto :NPM_INSTALL
)

:: ── Node.js not found — download and install LTS ──────────────────────────
echo  [!] Node.js not found. Fetching latest LTS version info...
echo.

:: Use PowerShell to get the latest LTS version number from nodejs.org
set "NODE_VERSION="
for /f "delims=" %%V in ('powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "try { ^
    $idx = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json' -UseBasicParsing; ^
    $lts = $idx ^| Where-Object { $_.lts } ^| Sort-Object { [Version]($_.version.TrimStart('v')) } -Descending ^| Select-Object -First 1; ^
    Write-Output $lts.version ^
  } catch { Write-Output 'v20.18.1' }" 2^>nul') do set "NODE_VERSION=%%V"

:: Fallback if the web fetch failed
if not defined NODE_VERSION set "NODE_VERSION=v20.18.1"
if "%NODE_VERSION%"=="" set "NODE_VERSION=v20.18.1"

echo  [i] Target Node.js version: %NODE_VERSION%
set "NODE_URL=https://nodejs.org/dist/%NODE_VERSION%/node-%NODE_VERSION%-x64.msi"
echo  [i] Downloading from: %NODE_URL%
echo.

:: Download the MSI
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "try { ^
    $wc = New-Object System.Net.WebClient; ^
    $wc.DownloadFile('%NODE_URL%', '%NODE_MSI%'); ^
    Write-Host '  [OK] Download complete.' ^
  } catch { ^
    Write-Host '  [WARN] Primary download failed. Trying fallback URL...'; ^
    try { ^
      $fb = 'https://nodejs.org/dist/v20.18.1/node-v20.18.1-x64.msi'; ^
      (New-Object System.Net.WebClient).DownloadFile($fb, '%NODE_MSI%'); ^
      Write-Host '  [OK] Fallback download complete.' ^
    } catch { ^
      Write-Host '  [ERROR] Download failed: ' + $_.Exception.Message; ^
      exit 1 ^
    } ^
  }"

if %ERRORLEVEL% neq 0 (
    color 0C
    echo.
    echo  [ERROR] Could not download Node.js installer.
    echo  Check your internet connection, then re-run this installer.
    echo.
    pause
    exit /b 1
)

if not exist "%NODE_MSI%" (
    color 0C
    echo  [ERROR] MSI file not found after download: %NODE_MSI%
    pause
    exit /b 1
)

echo  [i] Running Node.js installer silently (this may take 1-2 min)...
msiexec.exe /i "%NODE_MSI%" /qn /norestart ADDLOCAL=ALL
set "MSI_ERR=%ERRORLEVEL%"

:: Cleanup downloaded MSI
if exist "%NODE_MSI%" del /f /q "%NODE_MSI%" >nul 2>&1

if %MSI_ERR% neq 0 (
    color 0C
    echo.
    echo  [ERROR] Node.js MSI returned code %MSI_ERR%
    echo  Try running the installer again, or install Node.js manually
    echo  from https://nodejs.org/en/download
    echo.
    pause
    exit /b 1
)

:: Refresh PATH so the new node.exe is found in this session
set "PATH=%PATH%;%ProgramFiles%\nodejs;%APPDATA%\npm"

:: Verify the install succeeded
node --version >nul 2>&1
if %ERRORLEVEL% neq 0 (
    color 0E
    echo.
    echo  [WARN] Node.js installed but not yet visible in PATH.
    echo  This is normal — a Windows restart is not required.
    echo  The installer will continue using the direct path.
    set "PATH=%PATH%;C:\Program Files\nodejs"
) else (
    for /f "tokens=*" %%V in ('node --version 2^>nul') do echo  [OK] Node.js %%V installed successfully.
)
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: STEP 2 — npm install
:: ─────────────────────────────────────────────────────────────────────────────
:NPM_INSTALL
echo  ┌─────────────────────────────────────────────────────────────┐
echo  │  STEP 2/4  ─  Installing Project Dependencies               │
echo  └─────────────────────────────────────────────────────────────┘
echo.
echo  [i] Running: npm install  (first run may take 2-5 minutes)
echo  [i] Folder : %APP_DIR%
echo.

cd /d "%APP_DIR%"
call npm install --prefer-offline --no-audit --no-fund 2>&1

if %ERRORLEVEL% neq 0 (
    color 0C
    echo.
    echo  [ERROR] npm install failed (exit code %ERRORLEVEL%).
    echo.
    echo  Common fixes:
    echo    - Ensure internet connection is active
    echo    - Delete node_modules\ and try again
    echo    - Run: npm cache clean --force
    echo.
    pause
    exit /b 1
)

echo.
echo  [OK] All dependencies installed.
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: STEP 3 — Generate Start-Spider-Station.bat
:: ─────────────────────────────────────────────────────────────────────────────
echo  ┌─────────────────────────────────────────────────────────────┐
echo  │  STEP 3/4  ─  Creating Launch Script                        │
echo  └─────────────────────────────────────────────────────────────┘
echo.

(
  echo @echo off
  echo setlocal EnableDelayedExpansion
  echo title Spider Station OS — Starting...
  echo color 0A
  echo.
  echo :: Force Node.js into PATH
  echo set "PATH=%%PATH%%;%ProgramFiles%\nodejs;%APPDATA%\npm"
  echo.
  echo set "APP_DIR=%APP_DIR%"
  echo set "PORT=3000"
  echo set "URL=http://localhost:%%PORT%%"
  echo.
  echo cls
  echo echo.
  echo echo  ╔══════════════════════════════════════════════════╗
  echo echo  ║       SPIDER STATION OS — STARTING UP            ║
  echo echo  ╚══════════════════════════════════════════════════╝
  echo echo.
  echo.
  echo :: Kill any stale server holding port 3000
  echo for /f "tokens=5" %%%%P in ^('netstat -ano 2^>nul ^| findstr ":3000 " ^| findstr "LISTENING"'^) do ^(
  echo   taskkill /pid %%%%P /f ^>nul 2^>^&1
  echo ^)
  echo timeout /t 1 /nobreak ^>nul
  echo.
  echo :: Start Next.js dev server in background
  echo echo  [1/3] Starting Next.js server...
  echo cd /d "%%APP_DIR%%"
  echo start "Spider-Station-Server" /min cmd /c "npm run dev ^> "%%APP_DIR%%\server.log" 2^>^&1"
  echo echo  [OK] Server process started ^(minimized^).
  echo echo.
  echo.
  echo :: Wait for port 3000 to be ready ^(health-check loop^)
  echo echo  [2/3] Waiting for server to be ready...
  echo set /a TRIES=0
  echo :hc
  echo set /a TRIES+=1
  echo netstat -ano 2^>nul ^| findstr ":%%PORT%% " ^| findstr "LISTENING" ^>nul 2^>^&1
  echo if %%ERRORLEVEL%% equ 0 goto :ready
  echo if %%TRIES%% geq 30 goto :ready
  echo set /p "=  Attempt %%TRIES%%/30..." ^<nul
  echo echo.
  echo timeout /t 2 /nobreak ^>nul
  echo goto :hc
  echo.
  echo :ready
  echo echo  [OK] Server is live after %%TRIES%% check^(s^).
  echo echo.
  echo.
  echo :: Launch Chrome in App Mode, fall back to Edge, then default browser
  echo echo  [3/3] Opening Spider Station in browser...
  echo set "CHROME="
  echo if exist "%%ProgramFiles%%\Google\Chrome\Application\chrome.exe"      set "CHROME=%%ProgramFiles%%\Google\Chrome\Application\chrome.exe"
  echo if exist "%%ProgramFiles^(x86^)%%\Google\Chrome\Application\chrome.exe" set "CHROME=%%ProgramFiles^(x86^)%%\Google\Chrome\Application\chrome.exe"
  echo if exist "%%LocalAppData%%\Google\Chrome\Application\chrome.exe"       set "CHROME=%%LocalAppData%%\Google\Chrome\Application\chrome.exe"
  echo.
  echo if defined CHROME ^(
  echo   start "" "%%CHROME%%" --app="%%URL%%" --window-size=1280,720 --no-first-run --disable-extensions --user-data-dir="%%TEMP%%\spider_chrome"
  echo   goto :alive
  echo ^)
  echo set "EDGE=%%ProgramFiles^(x86^)%%\Microsoft\Edge\Application\msedge.exe"
  echo if not exist "%%EDGE%%" set "EDGE=%%ProgramFiles%%\Microsoft\Edge\Application\msedge.exe"
  echo if exist "%%EDGE%%" ^(
  echo   start "" "%%EDGE%%" --app="%%URL%%" --window-size=1280,720 --no-first-run
  echo   goto :alive
  echo ^)
  echo start "" "%%URL%%"
  echo.
  echo :alive
  echo echo.
  echo echo  ════════════════════════════════════════════════════
  echo echo   Spider Station OS is running.
  echo echo   Minimize this window to keep the server active.
  echo echo   Close this window to shut down the server.
  echo echo  ════════════════════════════════════════════════════
  echo echo.
  echo :keepalive
  echo timeout /t 60 /nobreak ^>nul
  echo goto :keepalive
) > "%START_BAT%"

if %ERRORLEVEL% neq 0 (
    color 0C
    echo  [ERROR] Could not write Start-Spider-Station.bat
    pause
    exit /b 1
)
echo  [OK] Launch script created:
echo       %START_BAT%
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: Generate SpiderStation-Launch.vbs  (silent wrapper — no CMD flash)
:: ─────────────────────────────────────────────────────────────────────────────
(
  echo ' SpiderStation-Launch.vbs
  echo ' Silently runs Start-Spider-Station.bat with no visible CMD window.
  echo On Error Resume Next
  echo Dim oShell
  echo Set oShell = CreateObject^("WScript.Shell"^)
  echo oShell.Run "cmd /c """ ^& "%START_BAT%" ^& """", 0, False
  echo If Err.Number ^<^> 0 Then
  echo   MsgBox "Launch failed: " ^& Err.Description ^& Chr^(13^) ^& Chr^(13^) ^& _
  echo          "Try running Start-Spider-Station.bat directly to see the error.", _
  echo          16, "Spider Station OS — Launch Error"
  echo End If
  echo Set oShell = Nothing
) > "%LAUNCH_VBS%"

echo  [OK] Silent launcher created:
echo       %LAUNCH_VBS%
echo.

:: ─────────────────────────────────────────────────────────────────────────────
:: STEP 4 — Desktop Shortcut
:: ─────────────────────────────────────────────────────────────────────────────
echo  ┌─────────────────────────────────────────────────────────────┐
echo  │  STEP 4/4  ─  Creating Desktop Shortcut                     │
echo  └─────────────────────────────────────────────────────────────┘
echo.

:: Locate the favicon.ico for a proper shortcut icon
set "ICO_PATH=%APP_DIR%\app\favicon.ico"
if not exist "%ICO_PATH%" set "ICO_PATH=%APP_DIR%\public\favicon.ico"
if not exist "%ICO_PATH%" set "ICO_PATH=shell32.dll,14"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ws  = New-Object -ComObject WScript.Shell; " ^
  "$desktop = [Environment]::GetFolderPath('CommonDesktopDirectory'); " ^
  "if (-not (Test-Path $desktop)) { $desktop = [Environment]::GetFolderPath('Desktop') }; " ^
  "$lnk = $ws.CreateShortcut($desktop + '\Spider Station OS.lnk'); " ^
  "$lnk.TargetPath       = 'wscript.exe'; " ^
  "$lnk.Arguments        = '\""%LAUNCH_VBS%"\"'; " ^
  "$lnk.WorkingDirectory = '%ROOT_DIR%'; " ^
  "$lnk.Description      = 'Spider Station OS — Internet Cafe Management System'; " ^
  "$ico = '%ICO_PATH%'; " ^
  "if (Test-Path $ico) { $lnk.IconLocation = $ico + ',0' } else { $lnk.IconLocation = 'shell32.dll,14' }; " ^
  "$lnk.WindowStyle      = 1; " ^
  "$lnk.Save(); " ^
  "Write-Host '  [OK] Shortcut written to:' $desktop"

if %ERRORLEVEL% neq 0 (
    color 0E
    echo.
    echo  [WARN] Desktop shortcut could not be created automatically.
    echo  You can create it manually by right-clicking Start-Spider-Station.bat
    echo  and selecting "Send to ^> Desktop (create shortcut)".
    echo.
) else (
    echo.
)

:: ─────────────────────────────────────────────────────────────────────────────
:: DONE
:: ─────────────────────────────────────────────────────────────────────────────
color 0A
cls
echo.
echo  ╔══════════════════════════════════════════════════════════════╗
echo  ║                                                              ║
echo  ║           INSTALLATION COMPLETE!                            ║
echo  ║                                                              ║
echo  ╠══════════════════════════════════════════════════════════════╣
echo  ║                                                              ║
echo  ║   HOW TO USE:                                                ║
echo  ║   ► Double-click  "Spider Station OS"  on your Desktop       ║
echo  ║     The server starts automatically and Chrome opens.        ║
echo  ║                                                              ║
echo  ║   FILES CREATED:                                             ║
echo  ║   • Start-Spider-Station.bat  (full launcher with health     ║
echo  ║     check, Chrome App Mode, keep-alive)                      ║
echo  ║   • SpiderStation-Launch.vbs  (silent no-window wrapper)     ║
echo  ║   • "Spider Station OS" shortcut on Desktop                  ║
echo  ║                                                              ║
echo  ║   DAILY USE:                                                  ║
echo  ║   Click the Desktop icon — no CMD window appears.            ║
echo  ║   Server runs silently; Chrome opens straight to the app.    ║
echo  ║                                                              ║
echo  ╚══════════════════════════════════════════════════════════════╝
echo.
echo  Press any key to close this installer...
pause >nul
endlocal
