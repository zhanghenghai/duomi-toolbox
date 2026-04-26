@echo off
chcp 65001 >nul
echo 编译 EyeCareOverlay.exe...

REM 查找最新版本的 csc.exe
for /f "delims=" %%i in ('dir /s /b "C:\Windows\Microsoft.NET\Framework64\v*\csc.exe" 2^>nul ^| sort /r') do (
    set CSC=%%i
    goto :found
)

REM 如果 Framework64 没找到，尝试 Framework
for /f "delims=" %%i in ('dir /s /b "C:\Windows\Microsoft.NET\Framework\v*\csc.exe" 2^>nul ^| sort /r') do (
    set CSC=%%i
    goto :found
)

echo 错误: 未找到 csc.exe
echo 请确保已安装 .NET Framework
exit /b 1

:found
echo 使用编译器: %CSC%

REM 编译为 Windows 应用程序（无控制台窗口），但保留控制台输出能力
"%CSC%" /target:winexe /out:EyeCareOverlay.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll EyeCareOverlay.cs

if %errorlevel% equ 0 (
    echo 编译成功!
    echo.
    
    REM 复制到 build 目录
    echo 复制到 build 目录...
    
    if exist "..\build\windows\x64\runner\Release" (
        copy /y EyeCareOverlay.exe "..\build\windows\x64\runner\Release\"
        echo   已复制到 Release 目录
    )
    
    if exist "..\build\windows\x64\runner\Debug" (
        copy /y EyeCareOverlay.exe "..\build\windows\x64\runner\Debug\"
        echo   已复制到 Debug 目录
    )
    
    echo.
    echo 完成!
) else (
    echo 编译失败!
    exit /b 1
)

pause
