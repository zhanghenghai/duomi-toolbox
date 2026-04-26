@echo off
setlocal
title Rebuild WidgetContainer

echo ========================================
echo   Rebuild WidgetContainer
echo ========================================
echo.

powershell -ExecutionPolicy Bypass -File "%~dp0build_widget_container.ps1" -Configuration Debug

if errorlevel 1 (
    echo.
    echo [FAILED] WidgetContainer build failed. Check the output above.
    pause
    exit /b 1
)

echo.
echo [DONE] You can now run: flutter run -d windows
echo.
pause
