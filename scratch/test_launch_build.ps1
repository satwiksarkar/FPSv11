$env:PATH = "C:\Qt\Tools\mingw1310_64\bin;C:\Qt\6.11.1\mingw_64\bin;" + $env:PATH
Set-Location "build\Desktop_Qt_6_11_1_MinGW_64_bit_Debug"
$proc = Start-Process -FilePath ".\FPSLabGame.exe" -PassThru
Start-Sleep -Seconds 2
if (-not $proc.HasExited) {
    Write-Host "SUCCESS: FPSLabGame.exe is running in build dir! Process ID:" $proc.Id
    Stop-Process -Id $proc.Id -Force
    Write-Host "Process terminated cleanly after test."
} else {
    Write-Host "ERROR: Process exited with code" $proc.ExitCode
}
