# Flutter Tools - Automated Build Script
# Purpose: One-click build Windows release and create installer

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Flutter Tools - Automated Build" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

# Configuration
$AppName = "Flutter Tools"
$AppVersion = "1.0.0"
$Publisher = "Flutter Tools Team"
$OutputDir = "installer"
$ReleaseDir = "build\windows\x64\runner\Release"

# Check Flutter installation
Write-Host "[1/7] Checking Flutter environment..." -ForegroundColor Yellow
$flutterVersion = flutter --version 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Flutter not found. Please install Flutter SDK first" -ForegroundColor Red
    pause
    exit 1
}
Write-Host "OK: Flutter environment ready" -ForegroundColor Green
Write-Host ""

# Clean old builds
Write-Host "[2/7] Cleaning old build files..." -ForegroundColor Yellow
if (Test-Path "build") {
    Remove-Item -Recurse -Force "build" -ErrorAction SilentlyContinue
    Write-Host "OK: Cleaned build directory" -ForegroundColor Green
}
if (Test-Path $OutputDir) {
    Remove-Item -Recurse -Force $OutputDir -ErrorAction SilentlyContinue
    Write-Host "OK: Cleaned installer directory" -ForegroundColor Green
}
Write-Host ""

# Get dependencies
Write-Host "[3/7] Getting project dependencies..." -ForegroundColor Yellow
flutter pub get
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Failed to get dependencies" -ForegroundColor Red
    pause
    exit 1
}
Write-Host "OK: Dependencies installed successfully" -ForegroundColor Green
Write-Host ""

# Build WidgetContainer.exe
Write-Host "[4/7] Building WidgetContainer.exe..." -ForegroundColor Yellow
$widgetBuildScript = "..\build_widget_container.ps1"
if (Test-Path $widgetBuildScript) {
    & powershell -ExecutionPolicy Bypass -File $widgetBuildScript -Configuration Release
    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERROR: WidgetContainer build failed" -ForegroundColor Red
        pause
        exit 1
    }
    Write-Host "OK: WidgetContainer.exe copied to tools directory" -ForegroundColor Green
} else {
    Write-Host "WARNING: build_widget_container.ps1 not found, skipping WidgetContainer build" -ForegroundColor Yellow
}
Write-Host ""

# Build helper tools from source so release builds do not rely on committed binaries
Write-Host "[4.5/7] Building helper tools..." -ForegroundColor Yellow
$helperBuildScripts = @(
    "tools\build_screenshot_tool.bat",
    "tools\build_audio_meter.bat",
    "tools\build_eye_care.bat",
    "tools\build_cat_mode.bat"
)

foreach ($script in $helperBuildScripts) {
    if (Test-Path $script) {
        & cmd /c $script
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERROR: Helper tool build failed: $script" -ForegroundColor Red
            pause
            exit 1
        }
    } else {
        Write-Host "WARNING: Helper build script not found: $script" -ForegroundColor Yellow
    }
}
Write-Host "OK: Helper tools built" -ForegroundColor Green
Write-Host ""

# Build Windows release
Write-Host "[5/7] Building Windows release version..." -ForegroundColor Yellow
Write-Host "This may take a few minutes, please wait..." -ForegroundColor Gray
flutter build windows --release
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Build failed" -ForegroundColor Red
    pause
    exit 1
}
Write-Host "OK: Windows release build completed" -ForegroundColor Green
Write-Host ""

# Verify build output
if (-not (Test-Path "$ReleaseDir\flutter_tools.exe")) {
    Write-Host "ERROR: flutter_tools.exe not found" -ForegroundColor Red
    pause
    exit 1
}

# Create ZIP package
Write-Host "[6/7] Creating portable ZIP package..." -ForegroundColor Yellow
$zipFileName = "FlutterTools_v${AppVersion}_Portable.zip"
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$portableStageDir = Join-Path $OutputDir "portable_stage"

if (Test-Path $portableStageDir) {
    Remove-Item -Recurse -Force $portableStageDir -ErrorAction SilentlyContinue
}

New-Item -ItemType Directory -Force -Path $portableStageDir | Out-Null
Copy-Item -Path "$ReleaseDir\*" -Destination $portableStageDir -Recurse -Force

$widgetContainerExe = "tools\WidgetContainer.exe"
$desktopManagerWebDir = "tools\Web"

if (Test-Path $widgetContainerExe) {
    Copy-Item -Path $widgetContainerExe -Destination (Join-Path $portableStageDir "WidgetContainer.exe") -Force
    Write-Host "OK: WidgetContainer.exe copied to portable package" -ForegroundColor Green
} else {
    Write-Host "WARNING: WidgetContainer.exe not found, portable package may miss desktop widgets" -ForegroundColor Yellow
}

if (Test-Path $desktopManagerWebDir) {
    Copy-Item -Path "$desktopManagerWebDir\*" -Destination (Join-Path $portableStageDir "Web") -Recurse -Force
    Write-Host "OK: DesktopManager Web assets copied to portable package" -ForegroundColor Green
} else {
    Write-Host "WARNING: tools\\Web not found, desktop manager popup may render empty in portable package" -ForegroundColor Yellow
}

Compress-Archive -Path "$portableStageDir\*" -DestinationPath "$OutputDir\$zipFileName" -Force
Remove-Item -Recurse -Force $portableStageDir -ErrorAction SilentlyContinue
Write-Host "OK: Portable version created: $OutputDir\$zipFileName" -ForegroundColor Green
Write-Host ""

# Check Inno Setup
Write-Host "[7/7] Creating installer..." -ForegroundColor Yellow
$innoSetupPath = "D:\Inno Setup 6\ISCC.exe"
if (-not (Test-Path $innoSetupPath)) {
    Write-Host "WARNING: Inno Setup not found, skipping installer creation" -ForegroundColor Yellow
    Write-Host "To create installer, install Inno Setup from: https://jrsoftware.org/isinfo.php" -ForegroundColor Yellow
} else {
    # Create installer with Inno Setup
    & $innoSetupPath "installer_config.iss"
    if ($LASTEXITCODE -eq 0) {
        Write-Host "OK: Installer created successfully" -ForegroundColor Green
    } else {
        Write-Host "WARNING: Installer creation failed" -ForegroundColor Yellow
    }
}
Write-Host ""

# Show results
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Build Completed!" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Generated files:" -ForegroundColor Green
if (Test-Path "$OutputDir\$zipFileName") {
    $zipSize = (Get-Item "$OutputDir\$zipFileName").Length / 1MB
    $zipSizeRounded = [math]::Round($zipSize, 2)
    Write-Host "  Portable ZIP: $OutputDir\$zipFileName ($zipSizeRounded MB)" -ForegroundColor White
}
if (Test-Path "$OutputDir\FlutterTools_Setup.exe") {
    $installerSize = (Get-Item "$OutputDir\FlutterTools_Setup.exe").Length / 1MB
    $installerSizeRounded = [math]::Round($installerSize, 2)
    Write-Host "  Installer: $OutputDir\FlutterTools_Setup.exe ($installerSizeRounded MB)" -ForegroundColor White
}
Write-Host ""
Write-Host "Output location: $(Resolve-Path $OutputDir)" -ForegroundColor Cyan
Write-Host ""

# Ask to open output directory
$response = Read-Host "Open output directory? (Y/N)"
if ($response -eq "Y" -or $response -eq "y") {
    Start-Process explorer.exe -ArgumentList (Resolve-Path $OutputDir)
}

Write-Host ""
Write-Host "Press any key to exit..." -ForegroundColor Gray
pause | Out-Null
