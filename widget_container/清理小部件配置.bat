@echo off
chcp 65001 >nul
echo ========================================
echo 清理小部件配置文件
echo ========================================
echo.
echo 此脚本将删除旧的小部件配置文件
echo 删除后，小部件将使用新的默认设置（不置顶）
echo.
pause

set "config_path=%LOCALAPPDATA%\FlutterTools\config\widgets.json"

if exist "%config_path%" (
    echo 找到配置文件: %config_path%
    del "%config_path%"
    if %errorlevel% equ 0 (
        echo [成功] 配置文件已删除
    ) else (
        echo [失败] 无法删除配置文件
    )
) else (
    echo [提示] 配置文件不存在，无需清理
)

echo.
echo ========================================
echo 完成！请重新启动应用测试
echo ========================================
pause
