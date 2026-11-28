@echo off
setlocal

set "PATH=C:\Qt\Tools\mingw1310_64\bin;C:\Qt\6.11.1\mingw_64\bin;%PATH%"
cd /d "%~dp0"

set "EXE_PATH=%~dp0FPSLabGame.exe"
if not exist "%EXE_PATH%" (
    if exist "%~dp0build\Desktop_Qt_6_11_1_MinGW_64_bit_Debug\FPSLabGame.exe" (
        set "EXE_PATH=%~dp0build\Desktop_Qt_6_11_1_MinGW_64_bit_Debug\FPSLabGame.exe"
    )
)

echo Starting Project VANGUARD...
start "" "%EXE_PATH%"
endlocal
