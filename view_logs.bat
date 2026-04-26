@echo off
echo ========================================
echo 查看 WidgetContainer 日志
echo ========================================
echo.
echo 日志文件位置：
echo %LocalAppData%\FlutterTools\logs\widget_container.log
echo.

if exist "%LocalAppData%\FlutterTools\logs\widget_container.log" (
    echo 打开日志文件...
    notepad "%LocalAppData%\FlutterTools\logs\widget_container.log"
) else (
    echo 日志文件不存在！
    echo.
    echo 可能的原因：
    echo 1. WidgetContainer.exe 还没有运行过
    echo 2. 日志目录不存在
    echo.
    pause
)
