@echo off
setlocal
title Stop And Rebuild WidgetContainer

echo ========================================
echo   Stop And Rebuild WidgetContainer
echo ========================================
echo.

powershell -ExecutionPolicy Bypass -File "%~dp0build_widget_container.ps1" -Configuration Debug -KillRunning

if errorlevel 1 (
    echo.
    echo [FAILED] WidgetContainer build failed.
    pause
    exit /b 1
)

echo.
echo Log file:
echo %LocalAppData%\FlutterTools\logs\widget_container.log
echo.
echo You can now restart the Flutter app to verify the changes.
pause
