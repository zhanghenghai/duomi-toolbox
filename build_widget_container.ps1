param(
    [ValidateSet("Debug", "Release")]
    [string]$Configuration = "Debug",

    [string]$Runtime = "win-x64",

    [switch]$KillRunning = $true
)

$ErrorActionPreference = "Stop"

$repoRoot = $PSScriptRoot
$widgetContainerDir = Join-Path $repoRoot "widget_container"
$projectFile = Join-Path $widgetContainerDir "WidgetContainer.csproj"
$toolsDir = Join-Path $repoRoot "flutter_tools\\tools"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Build WidgetContainer" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Configuration : $Configuration"
Write-Host "Runtime       : $Runtime"
Write-Host "Output        : $toolsDir"
Write-Host ""

if (-not (Test-Path $projectFile)) {
    Write-Host "ERROR: Project file not found: $projectFile" -ForegroundColor Red
    exit 1
}

if ($KillRunning) {
    Write-Host "[1/3] Stopping running WidgetContainer.exe..." -ForegroundColor Yellow
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    taskkill /F /IM WidgetContainer.exe *> $null
    $taskKillExitCode = $LASTEXITCODE
    $ErrorActionPreference = $previousPreference

    if ($taskKillExitCode -eq 0) {
        Write-Host "OK: WidgetContainer.exe stopped" -ForegroundColor Green
    } else {
        Write-Host "INFO: WidgetContainer.exe is not running or could not be stopped by current permissions" -ForegroundColor DarkYellow
    }
    Write-Host ""
}

Write-Host "[2/3] Publishing WidgetContainer to flutter_tools\\tools..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null

Push-Location $widgetContainerDir
try {
    dotnet publish $projectFile `
        -c $Configuration `
        -r $Runtime `
        --self-contained true `
        -p:PublishSingleFile=true `
        -o $toolsDir

    if ($LASTEXITCODE -ne 0) {
        Write-Host "ERROR: dotnet publish failed" -ForegroundColor Red
        exit 1
    }
} finally {
    Pop-Location
}

$outputExe = Join-Path $toolsDir "WidgetContainer.exe"
if (-not (Test-Path $outputExe)) {
    Write-Host "ERROR: WidgetContainer.exe was not generated in $toolsDir" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "[3/3] Build completed" -ForegroundColor Yellow
Write-Host "OK: WidgetContainer.exe is ready: $outputExe" -ForegroundColor Green
