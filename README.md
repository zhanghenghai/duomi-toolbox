# 多秘工具箱

多秘工具箱是一个面向 Windows 的桌面效率工具箱。它把常用工具、桌面小部件、快捷入口、截图录屏、系统辅助和轻量办公能力整合到同一个应用里，目标是成为一个适合日常常驻使用的桌面效率中心。

> 当前仓库是开源版本，天气、翻译、更新、通知、应用状态和远程统计能力默认不绑定私有服务。相关能力需要通过构建参数或本地配置接入你自己的服务。

## 功能概览

- 桌面小部件：时钟、系统监控、倒计时、天气、翻译、便签、截图录屏、音频可视化等
- 工具中心：JSON、正则、API 测试、UUID、Base64、二维码、哈希、URL 编解码、时间戳转换等
- 图片与文件：图片压缩、裁剪、旋转、格式转换、加水印、图片转 PDF、PDF 合并、文件搜索、批量重命名等
- 系统与网络：进程管理、网络连接、端口扫描、Ping、IP 工具、系统信息等
- 办公与日常：Markdown、笔记、字数统计、计算器、单位换算、日期计算、纪念日、喝水提醒、番茄钟等

## 技术栈

- Flutter / Dart
- Windows Desktop
- .NET 6 / WPF
- WebView2
- TCP IPC

## 项目结构

```text
duomi-toolbox/
|- flutter_tools/             Flutter 主应用
|  |- lib/                    页面、组件、服务逻辑
|  |- windows/                Windows Runner
|  |- tools/                  原生辅助程序源码与发布资源
|
|- widget_container/          C# / WPF 桌面小部件容器
|  |- Widgets/                小部件窗口
|  |- Services/               IPC 与容器服务
|  |- Web/DesktopManager/     桌面管理 WebView2 资源
|
|- server_proxies/            可选的自托管代理服务示例
|- docs/                      文档与开源审计记录
```

## 本地运行

### 环境要求

- Windows 10 或更高版本
- Flutter SDK
- Dart SDK
- .NET 6 SDK

### 运行 Flutter 主应用

```powershell
cd flutter_tools
flutter pub get
flutter run -d windows
```

### 构建小部件容器

在仓库根目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\build_widget_container.ps1 -Configuration Debug
```

输出位置：

```text
flutter_tools/tools/WidgetContainer.exe
```

### 构建安装包

在 `flutter_tools/` 目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\build_installer.ps1
```

构建脚本会在打包前重新生成所需的原生辅助程序。仓库不会直接提交编译后的 `.exe`、`bin/`、`obj/` 等产物。

## 配置远程服务

开源版本不会内置作者私有接口。需要远程服务的功能可以通过 `--dart-define` 注入：

```powershell
flutter build windows `
  --dart-define=DUOMI_TRANSLATE_URL=https://example.com/api/translate `
  --dart-define=DUOMI_WEATHER_URL=https://example.com/api/weather `
  --dart-define=DUOMI_UPDATE_URL=https://example.com/tools/app-update.json `
  --dart-define=DUOMI_NOTIFICATION_URL=https://example.com/tools/app-notification.json `
  --dart-define=DUOMI_APP_STATUS_URL=https://example.com/tools/app-status.json
```

百度统计默认关闭。如需自行启用：

```powershell
flutter build windows `
  --dart-define=DUOMI_BAIDU_ANALYTICS_ENABLED=true `
  --dart-define=DUOMI_BAIDU_ANALYTICS_SITE_ID=your-site-id
```

Widget 容器侧的天气与翻译可以使用环境变量：

```powershell
$env:DUOMI_TRANSLATE_URL = "https://example.com/api/translate"
$env:DUOMI_WEATHER_URL = "https://example.com/api/weather"
```

也可以在 `WidgetContainer.exe` 同目录放置本地私有配置文件 `proxy-api.local.json`：

```json
{
  "translateUrl": "https://example.com/api/translate",
  "weatherUrl": "https://example.com/api/weather"
}
```

更多接口约定见 [docs/PROXY_API.md](docs/PROXY_API.md)。

## 发布说明

建议公开仓库使用以下发布方式：

- 默认分支：`main`
- 首个版本标签：`v0.1.0`
- Release 标题：`多秘工具箱 v0.1.0`
- Windows 安装包命名：`duomi-toolbox-windows-x64-v0.1.0.exe`

发布前建议确认：

- `LICENSE` 已存在
- README 中没有本地绝对路径或私有服务地址
- 私有域名、密钥、统计 ID、证书未被提交
- `.exe`、`bin/`、`obj/`、IDE 配置和缓存文件未被 Git 跟踪
- 安装包可以从源码重新构建
- 至少完成一次 Windows 启动冒烟测试

## 开源状态

本仓库包含开源审计记录：[docs/OPEN_SOURCE_AUDIT.md](docs/OPEN_SOURCE_AUDIT.md)。

当前已完成：

- 天气、翻译、更新、通知、应用状态改为配置驱动
- 百度统计默认关闭，站点 ID 由构建参数提供
- 删除私有接口文档，改为通用代理接口说明
- 清理构建产物、二进制文件、IDE 配置和缓存
- 补充 `.gitignore`，避免再次提交本地产物

## 贡献

欢迎提交 Issue、反馈 Bug、提出功能建议或发起 Pull Request。

## 许可证

本项目使用 [MIT License](LICENSE) 开源。
