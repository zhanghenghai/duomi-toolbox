@echo off
REM 编译 CatMode.cs 为 CatMode.exe
REM 需要安装 .NET Framework 或 .NET SDK

echo 正在编译 CatMode.cs...

REM 尝试使用 csc.exe (C# 编译器)
where csc.exe >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    echo 使用 csc.exe 编译...
    csc /target:winexe /out:CatMode.exe CatMode.cs
    goto :check_result
)

REM 尝试使用 .NET Framework 4.x 的 csc.exe
set CSC_PATH=C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if exist "%CSC_PATH%" (
    echo 使用 .NET Framework 4.x 编译...
    "%CSC_PATH%" /target:winexe /out:CatMode.exe CatMode.cs
    goto :check_result
)

REM 尝试使用 .NET SDK 的 csc.exe
for /f "delims=" %%i in ('where /r "C:\Program Files\dotnet" csc.dll 2^>nul') do (
    set CSC_DLL=%%i
    goto :found_csc_dll
)
:found_csc_dll
if defined CSC_DLL (
    echo 使用 .NET SDK 编译...
    dotnet "%CSC_DLL%" /target:winexe /out:CatMode.exe CatMode.cs
    goto :check_result
)

echo 错误: 未找到 C# 编译器 (csc.exe)
echo 请安装 .NET Framework 或 .NET SDK
exit /b 1

:check_result
if exist CatMode.exe (
    echo.
    echo ✓ 编译成功！
    echo 输出文件: CatMode.exe
    exit /b 0
) else (
    echo.
    echo ✗ 编译失败！
    exit /b 1
)
