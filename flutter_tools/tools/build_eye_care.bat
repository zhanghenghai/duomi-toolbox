@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "PROJECT_DIR=%SCRIPT_DIR%.."
set "SOURCE_FILE=%SCRIPT_DIR%EyeCareOverlay.cs"
set "OUTPUT_FILE=%SCRIPT_DIR%EyeCareOverlay.exe"
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"

echo Building EyeCareOverlay.exe...

if not exist "%CSC%" (
    set "CSC=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
)

if not exist "%CSC%" (
    echo ERROR: C# compiler not found.
    exit /b 1
)

if not exist "%SOURCE_FILE%" (
    echo ERROR: Source file not found: %SOURCE_FILE%
    exit /b 1
)

"%CSC%" /target:winexe ^
    /out:"%OUTPUT_FILE%" ^
    /reference:System.Windows.Forms.dll ^
    /reference:System.Drawing.dll ^
    "%SOURCE_FILE%"

if errorlevel 1 (
    echo ERROR: EyeCareOverlay build failed.
    exit /b 1
)

call :copy_to_build Release
call :copy_to_build Debug
echo OK: %OUTPUT_FILE%
exit /b 0

:copy_to_build
set "BUILD_DIR=%PROJECT_DIR%\build\windows\x64\runner\%~1"
if exist "%BUILD_DIR%" (
    copy /y "%OUTPUT_FILE%" "%BUILD_DIR%\" >nul
    echo Copied to %~1 build directory.
)
exit /b 0
