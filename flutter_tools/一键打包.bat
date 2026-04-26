@echo off
chcp 65001 >nul
title Flutter Tools 一键打包工具

echo.
echo ========================================
echo   Flutter Tools 一键打包工具
echo ========================================
echo.
echo 正在启动 PowerShell 打包脚本...
echo.

REM 检查 PowerShell 是否可用
where powershell >nul 2>&1
if %errorlevel% neq 0 (
    echo 错误: 未找到 PowerShell
    echo 请确保您使用的是 Windows 7 或更高版本
    pause
    exit /b 1
)

REM 执行 PowerShell 脚本
powershell -ExecutionPolicy Bypass -File "%~dp0build_installer.ps1"

REM 检查执行结果
if %errorlevel% neq 0 (
    echo.
    echo 打包过程中出现错误
    pause
    exit /b 1
)

exit /b 0
