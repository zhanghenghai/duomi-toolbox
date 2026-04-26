# Flutter Tools 打包与 WidgetContainer 构建说明

## 目标

当前项目已经把 `WidgetContainer.exe` 的本地调试、发布构建、安装包收集统一成一套流程：

- C# 源码在 `E:\Flutter-Tools\widget_container`
- 最终可运行产物统一输出到 `E:\Flutter-Tools\flutter_tools\tools`
- Flutter 本地运行时从 `tools\WidgetContainer.exe` 启动
- 打包时也从 `tools\WidgetContainer.exe` 收集

这样避免了“本地调试一套复制逻辑、打包发布一套复制逻辑”的重复维护。

## 目录关系

核心目录如下：

```text
E:\Flutter-Tools
├─ build_widget_container.ps1          # WidgetContainer 统一构建入口
├─ widget_container                    # C# 项目源码
└─ flutter_tools
   ├─ build_installer.ps1             # Flutter + 安装包构建脚本
   ├─ installer_config.iss            # Inno Setup 配置
   └─ tools
      └─ WidgetContainer.exe          # 统一输出目录
```

## 新流程总览

```mermaid
flowchart TD
    A["修改 C# 代码<br/>widget_container"] --> B["运行 build_widget_container.ps1"]
    B --> C["dotnet publish WidgetContainer.csproj"]
    C --> D["输出到 flutter_tools/tools"]
    D --> E["本地 flutter run -d windows"]
    E --> F["Flutter 启动后调用 WidgetContainerService.start()"]
    F --> G["启动 tools/WidgetContainer.exe"]

    D --> H["运行 flutter_tools/build_installer.ps1"]
    H --> I["flutter build windows --release"]
    I --> J["Inno Setup 打包"]
    D --> J
    J --> K["安装目录下生成 WidgetContainer.exe"]
```

## 本地调试流程

### 1. 修改 C# 代码

在下面目录修改源码：

```text
E:\Flutter-Tools\widget_container
```

### 2. 重新编译 WidgetContainer

推荐执行下面任一方式：

```powershell
cd E:\Flutter-Tools
powershell -ExecutionPolicy Bypass -File .\build_widget_container.ps1 -Configuration Debug
```

或者直接双击：

```text
E:\Flutter-Tools\重新编译小部件容器.bat
```

### 3. 编译输出位置

统一构建脚本会执行：

```powershell
dotnet publish WidgetContainer.csproj -c Debug -r win-x64 --self-contained true -p:PublishSingleFile=true -o E:\Flutter-Tools\flutter_tools\tools
```

最终可运行文件固定输出到：

```text
E:\Flutter-Tools\flutter_tools\tools\WidgetContainer.exe
```

说明：

- `dotnet publish` 过程中，.NET 仍然会在 `widget_container\bin\Debug\...` 下生成中间产物
- 但项目现在统一把 `flutter_tools\tools` 作为“最终使用目录”
- 本地测试时真正被 Flutter 启动的是 `tools\WidgetContainer.exe`

### 4. Flutter 本地如何启动它

Flutter 首页初始化时会调用：

- `HomePage._initializeServices()`
- `WidgetContainerService.instance.start()`

对应代码位置：

- [home_page.dart](/E:/Flutter-Tools/flutter_tools/lib/pages/home_page.dart#L665)
- [home_page.dart](/E:/Flutter-Tools/flutter_tools/lib/pages/home_page.dart#L692)
- [widget_container_service.dart](/E:/Flutter-Tools/flutter_tools/lib/services/widget_container_service.dart#L57)

开发模式下，`WidgetContainerService` 会优先查找：

```text
tools\WidgetContainer.exe
```

因此本地联调的完整顺序是：

1. 修改 `widget_container` C# 代码
2. 执行 `build_widget_container.ps1`
3. 生成最新的 `flutter_tools\tools\WidgetContainer.exe`
4. 执行 `flutter run -d windows`
5. Flutter 启动后自动拉起 `WidgetContainer.exe`

## 打包发布流程

### 入口脚本

打包推荐使用：

```powershell
cd E:\Flutter-Tools\flutter_tools
powershell -ExecutionPolicy Bypass -File .\build_installer.ps1
```

或者直接执行：

```text
E:\Flutter-Tools\flutter_tools\一键打包.bat
```

### build_installer.ps1 当前执行顺序

`E:\Flutter-Tools\flutter_tools\build_installer.ps1` 现在按下面顺序执行：

1. 检查 Flutter 环境
2. 清理旧的 `build` 和 `installer` 目录
3. 执行 `flutter pub get`
4. 调用 `..\build_widget_container.ps1 -Configuration Release`
5. 执行 `flutter build windows --release`
6. 生成便携版 ZIP
7. 调用 Inno Setup 生成安装包

重点变化：

- 不再在 `build_installer.ps1` 里单独维护一套 WidgetContainer 的发布和复制逻辑
- 现在统一复用根目录脚本 `build_widget_container.ps1`

### Release 输出位置

打包时，统一脚本会把 Release 版 `WidgetContainer.exe` 直接输出到：

```text
E:\Flutter-Tools\flutter_tools\tools\WidgetContainer.exe
```

然后安装脚本从这里收集文件。

## 安装包如何带上 WidgetContainer.exe

Inno Setup 配置文件：

- [installer_config.iss](/E:/Flutter-Tools/flutter_tools/installer_config.iss#L64)

关键配置：

```ini
Source: "tools\WidgetContainer.exe"; DestDir: "{app}"; Flags: ignoreversion
```

含义是：

- 安装包构建时，从 `flutter_tools\tools\WidgetContainer.exe` 取文件
- 安装到用户机器时，放到安装目录根目录 `{app}`

因此安装完成后的实际位置通常是：

```text
D:\DuomiTools\WidgetContainer.exe
```

## 生产环境如何启动 WidgetContainer.exe

生产环境运行主程序后，Flutter 会通过 `WidgetContainerService.start()` 查找并启动 `WidgetContainer.exe`。

发布环境下优先查找主程序同级目录，所以安装后的启动路径通常是：

```text
{安装目录}\WidgetContainer.exe
```

代码位置：

- [widget_container_service.dart](/E:/Flutter-Tools/flutter_tools/lib/services/widget_container_service.dart#L158)

也就是说，正式安装包运行时：

1. 启动 `flutter_tools.exe`
2. Flutter 初始化服务
3. `WidgetContainerService` 优先查找主程序同级 `WidgetContainer.exe`
4. 自动拉起 C# 进程

## 常用命令

### 本地仅重编译 WidgetContainer

```powershell
cd E:\Flutter-Tools
powershell -ExecutionPolicy Bypass -File .\build_widget_container.ps1 -Configuration Debug
```

### 本地重编译后运行 Flutter

```powershell
cd E:\Flutter-Tools
powershell -ExecutionPolicy Bypass -File .\build_widget_container.ps1 -Configuration Debug
cd .\flutter_tools
flutter run -d windows
```

### 生成完整发布包

```powershell
cd E:\Flutter-Tools\flutter_tools
powershell -ExecutionPolicy Bypass -File .\build_installer.ps1
```

## 当前统一规则

现在项目里关于 `WidgetContainer.exe` 可以按下面一句话理解：

`widget_container` 负责源码和编译，`flutter_tools\tools` 负责作为最终运行产物目录，被本地调试和打包发布共同消费。

## 排查建议

如果本地运行时没有拉起 `WidgetContainer.exe`，优先检查：

1. `E:\Flutter-Tools\flutter_tools\tools\WidgetContainer.exe` 是否存在
2. 是否刚执行过 `build_widget_container.ps1`
3. Flutter 是否以 Windows 模式运行：`flutter run -d windows`
4. 是否有旧的 `WidgetContainer.exe` 进程残留

如果打包后安装版没有拉起 `WidgetContainer.exe`，优先检查：

1. 安装目录根目录是否存在 `WidgetContainer.exe`
2. `installer_config.iss` 是否仍保留 `Source: "tools\WidgetContainer.exe"`
3. 打包前是否成功执行了 `build_installer.ps1` 的第 4 步 WidgetContainer 构建

## 这次流程调整的收益

- 本地调试和打包发布复用同一套 WidgetContainer 构建逻辑
- 减少脚本重复维护
- 明确最终产物目录，排查问题更直接
- 团队成员更容易理解“改完 C# 之后要去哪看 exe”
