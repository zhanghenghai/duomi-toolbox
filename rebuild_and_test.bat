@echo off
setlocal
title Build WidgetContainer For Test

echo ========================================
echo   Build WidgetContainer For Test
echo ========================================
echo.

powershell -ExecutionPolicy Bypass -File "%~dp0build_widget_container.ps1" -Configuration Debug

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
echo You can now launch the Flutter app for testing.
pause
