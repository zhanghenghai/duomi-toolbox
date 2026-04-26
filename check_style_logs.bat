@echo off
chcp 65001 >nul
echo 查看系统监控样式切换日志...
echo.
powershell -Command "$logPath = Join-Path $env:LocalAppData 'FlutterTools\logs\widget_container.log'; if (Test-Path $logPath) { Get-Content $logPath | Select-String 'SystemMonitor' | Select-Object -Last 50 } else { Write-Host '日志文件不存在: ' $logPath }"
echo.
pause
