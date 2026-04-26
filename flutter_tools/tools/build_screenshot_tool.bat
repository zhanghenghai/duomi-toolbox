@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "SOURCE_FILE=%SCRIPT_DIR%ScreenCaptureTool.cs"
set "OUTPUT_FILE=%SCRIPT_DIR%ScreenCaptureTool.exe"
set "CSC_PATH=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"

echo Building ScreenCaptureTool.exe...

if not exist "%CSC_PATH%" (
    echo ERROR: C# compiler not found: %CSC_PATH%
    exit /b 1
)

if not exist "%SOURCE_FILE%" (
    echo ERROR: Source file not found: %SOURCE_FILE%
    exit /b 1
)

"%CSC_PATH%" /target:winexe ^
    /out:"%OUTPUT_FILE%" ^
    /reference:System.Drawing.dll ^
    /reference:System.Windows.Forms.dll ^
    /optimize+ ^
    /platform:anycpu ^
    "%SOURCE_FILE%"

if errorlevel 1 (
    echo ERROR: ScreenCaptureTool build failed.
    exit /b 1
)

echo OK: %OUTPUT_FILE%
exit /b 0
