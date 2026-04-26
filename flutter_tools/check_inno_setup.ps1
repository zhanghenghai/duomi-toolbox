# Check Inno Setup Installation

Write-Host "Checking Inno Setup installation..." -ForegroundColor Cyan
Write-Host ""

# Common installation paths
$possiblePaths = @(
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    "C:\Program Files (x86)\Inno Setup 5\ISCC.exe",
    "C:\Program Files\Inno Setup 6\ISCC.exe",
    "C:\Program Files\Inno Setup 5\ISCC.exe"
)

$found = $false

foreach ($path in $possiblePaths) {
    if (Test-Path $path) {
        Write-Host "FOUND: $path" -ForegroundColor Green
        $found = $true
        
        # Get version
        $version = (Get-Item $path).VersionInfo.FileVersion
        Write-Host "Version: $version" -ForegroundColor Yellow
        Write-Host ""
        
        Write-Host "Update build_installer.ps1 to:" -ForegroundColor Cyan
        Write-Host "`$innoSetupPath = `"$path`"" -ForegroundColor White
        break
    }
}

if (-not $found) {
    Write-Host "Inno Setup NOT FOUND in common locations" -ForegroundColor Red
    Write-Host ""
    Write-Host "Searching in all drives (this may take a moment)..." -ForegroundColor Yellow
    
    $drives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -gt 0 }
    foreach ($drive in $drives) {
        $searchPath = $drive.Root
        Write-Host "Searching in $searchPath..." -ForegroundColor Gray
        
        $result = Get-ChildItem -Path $searchPath -Filter "ISCC.exe" -Recurse -ErrorAction SilentlyContinue -Depth 3 | Select-Object -First 1
        
        if ($result) {
            Write-Host "FOUND: $($result.FullName)" -ForegroundColor Green
            Write-Host ""
            Write-Host "Update build_installer.ps1 to:" -ForegroundColor Cyan
            Write-Host "`$innoSetupPath = `"$($result.FullName)`"" -ForegroundColor White
            $found = $true
            break
        }
    }
}

if (-not $found) {
    Write-Host ""
    Write-Host "Inno Setup is NOT installed or cannot be found." -ForegroundColor Red
    Write-Host "Please download and install from: https://jrsoftware.org/isinfo.php" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Press any key to exit..." -ForegroundColor Gray
pause | Out-Null
