@echo off
echo 编译 AudioPeakMeter.exe...
for /f "delims=" %%i in ('dir /s /b "C:\Windows\Microsoft.NET\Framework64\v*\csc.exe" 2^>nul ^| sort /r') do (
    set CSC=%%i
    goto :found
)
echo 错误: 未找到 csc.exe
exit /b 1

:found
echo 使用编译器: %CSC%
"%CSC%" /target:exe /out:AudioPeakMeter.exe AudioPeakMeter.cs
if %errorlevel% equ 0 (
    echo 编译成功!
    echo 复制到 build 目录...
    if exist "..\build\windows\x64\runner\Release" (
        copy /y AudioPeakMeter.exe "..\build\windows\x64\runner\Release\"
        echo 已复制到 Release 目录
    )
    if exist "..\build\windows\x64\runner\Debug" (
        copy /y AudioPeakMeter.exe "..\build\windows\x64\runner\Debug\"
        echo 已复制到 Debug 目录
    )
) else (
    echo 编译失败!
)
pause
