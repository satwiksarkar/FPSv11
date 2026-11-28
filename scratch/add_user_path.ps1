$oldPath = [Environment]::GetEnvironmentVariable('PATH', 'User')
$qtBin = "C:\Qt\6.11.1\mingw_64\bin"
$mingwBin = "C:\Qt\Tools\mingw1310_64\bin"

if (-not $oldPath.Contains($qtBin)) {
    $newPath = "$oldPath;$qtBin;$mingwBin"
    [Environment]::SetEnvironmentVariable('PATH', $newPath, 'User')
    Write-Host "UPDATED USER PATH SUCCESSFULLY"
} else {
    Write-Host "ALREADY PRESENT"
}

$check = [Environment]::GetEnvironmentVariable('PATH', 'User')
Write-Host "CURRENT USER PATH:" $check
