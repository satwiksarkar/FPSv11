@echo off
setlocal EnableDelayedExpansion

set "PATH=C:\Qt\Tools\mingw1310_64\bin;C:\Qt\6.11.1\mingw_64\bin;%PATH%"
cd /d "%~dp0"

set "EXE_PATH=%~dp0FPSLabGame.exe"
if not exist "%EXE_PATH%" (
    if exist "%~dp0build\Desktop_Qt_6_11_1_MinGW_64_bit_Debug\FPSLabGame.exe" (
        set "EXE_PATH=%~dp0build\Desktop_Qt_6_11_1_MinGW_64_bit_Debug\FPSLabGame.exe"
    )
)

echo ========================================================
echo Project VANGUARD -- Dual Player Local Multiplayer Launcher
echo Binary: %EXE_PATH%
echo ========================================================

echo [1/2] Launching Instance 1 (Host Window)...
start "" "%EXE_PATH%"

echo Waiting 2 seconds for Host to initialize...
ping 127.0.0.1 -n 3 >nul

echo [2/2] Launching Instance 2 (Client Window)...
start "" "%EXE_PATH%"

echo ========================================================
echo Both instances launched successfully!
echo Instance 1: Click [HOST SQUAD] in Multiplayer Lobby
echo Instance 2: Click [JOIN SQUAD] and enter 127.0.0.1 or Lobby Code
echo ========================================================

endlocal
