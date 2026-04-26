@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "SOURCE_FILE=%SCRIPT_DIR%CatMode.cs"
set "OUTPUT_FILE=%SCRIPT_DIR%CatMode.exe"

echo Building CatMode.exe...

if not exist "%SOURCE_FILE%" (
    echo ERROR: Source file not found: %SOURCE_FILE%
    exit /b 1
)

where csc.exe >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    csc /target:winexe /out:"%OUTPUT_FILE%" "%SOURCE_FILE%"
    goto :check_result
)

set "CSC_PATH=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if exist "%CSC_PATH%" (
    "%CSC_PATH%" /target:winexe /out:"%OUTPUT_FILE%" "%SOURCE_FILE%"
    goto :check_result
)

for /f "delims=" %%i in ('where /r "C:\Program Files\dotnet" csc.dll 2^>nul') do (
    set "CSC_DLL=%%i"
    goto :found_csc_dll
)

:found_csc_dll
if defined CSC_DLL (
    dotnet "%CSC_DLL%" /target:winexe /out:"%OUTPUT_FILE%" "%SOURCE_FILE%"
    goto :check_result
)

echo ERROR: C# compiler not found.
exit /b 1

:check_result
if exist "%OUTPUT_FILE%" (
    echo OK: %OUTPUT_FILE%
    exit /b 0
)

echo ERROR: CatMode build failed.
exit /b 1
