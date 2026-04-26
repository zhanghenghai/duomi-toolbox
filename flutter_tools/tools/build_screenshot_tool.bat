@echo off
REM ========================================
REM ScreenCaptureTool 构建脚本
REM ========================================

echo.
echo ========================================
echo 正在编译 ScreenCaptureTool.exe...
echo ========================================
echo.

REM 查找 .NET Framework 编译器 csc.exe
set CSC_PATH=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe

REM 检查编译器是否存在
if not exist "%CSC_PATH%" (
    echo [错误] 找不到 C# 编译器 csc.exe
    echo.
    echo 请确保已安装 .NET Framework 4.7.2 或更高版本
    echo 编译器路径: %CSC_PATH%
    echo.
    echo 您可以从以下地址下载 .NET Framework:
    echo https://dotnet.microsoft.com/download/dotnet-framework
    echo.
    pause
    exit /b 1
)

echo [信息] 找到 C# 编译器: %CSC_PATH%
echo.

REM 编译 C# 源代码
echo [信息] 开始编译...
"%CSC_PATH%" /target:winexe ^
    /out:ScreenCaptureTool.exe ^
    /reference:System.Drawing.dll ^
    /reference:System.Windows.Forms.dll ^
    /optimize+ ^
    /platform:anycpu ^
    ScreenCaptureTool.cs

REM 检查编译结果
if %ERRORLEVEL% EQU 0 (
    echo.
    echo ========================================
    echo [成功] 编译完成！
    echo ========================================
    echo.
    echo 输出文件: ScreenCaptureTool.exe
    echo 文件位置: %CD%\ScreenCaptureTool.exe
    echo.
    
    REM 显示文件信息
    if exist ScreenCaptureTool.exe (
        for %%F in (ScreenCaptureTool.exe) do (
            echo 文件大小: %%~zF 字节
        )
    )
    echo.
    echo 您现在可以运行以下命令测试工具:
    echo   ScreenCaptureTool.exe --help
    echo   ScreenCaptureTool.exe --mode=fullscreen --base64
    echo.
) else (
    echo.
    echo ========================================
    echo [失败] 编译失败！
    echo ========================================
    echo.
    echo 请检查上面的错误信息
    echo.
    pause
    exit /b 1
)

pause
