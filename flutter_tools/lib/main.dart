import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_tools/app_shell.dart';
import 'package:flutter_tools/services/crash_recovery_service.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/service_initializer.dart';
import 'package:flutter_tools/services/single_instance_service.dart';
import 'package:flutter_tools/services/theme_service.dart';
import 'package:flutter_tools/services/update_service.dart';
import 'package:flutter_tools/services/notification_service.dart';
import 'package:flutter_tools/services/app_lock_service.dart';
import 'package:flutter_tools/services/window_style_manager.dart';
import 'package:flutter_tools/tray_service.dart';
import 'package:flutter_tools/widgets/desktop_widgets.dart';
import 'package:flutter_tools/widgets/error_boundary.dart';
import 'package:flutter_tools/widgets/quick_launcher_window.dart';
import 'package:flutter_tools/widgets/update_dialog.dart';
import 'package:flutter_tools/widgets/notification_dialog.dart';
import 'package:flutter_tools/widgets/app_lock_dialog.dart';
// import 'package:flutter_tools/widgets/translate_widget.dart'; // 已迁移到 C# 实现
import 'package:flutter_tools/windows_notification_service.dart';
import 'package:win32/win32.dart' as win32;
import 'package:window_manager/window_manager.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tray_manager/tray_manager.dart' as tray_mgr;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 设置全局错误处理
  _setupErrorHandling();
  
  // 1. 判断是否是开机自启唤醒的（检查暗号）
  final bool isAutoStart = args.contains('--autostart');
  
  // 检查是否是子窗口（子窗口不需要单实例检测和服务初始化）
  if (args.firstOrNull == 'multi_window') {
    final windowId = int.parse(args[1]);
    final argument = args[2].isEmpty ? <String, dynamic>{} : jsonDecode(args[2]) as Map<String, dynamic>;
    
    // 子窗口无需初始化任何服务，直接运行
    runApp(WidgetWindowApp(
      windowId: windowId,
      argument: argument,
    ));
    return;
  }
  
  // 【重要】单实例检测 - 防止多个托盘图标
  if (Platform.isWindows) {
    final isFirstInstance = SingleInstanceService.instance.checkAndLock();
    if (!isFirstInstance) {
      // 已有实例在运行，直接退出
      debugPrint('[Main] 检测到已有实例在运行，退出当前进程');
      exit(0);
    }
    
    // 设置显示窗口回调（在 windowManager 初始化后设置）
    Future.delayed(const Duration(seconds: 1), () {
      SingleInstanceService.instance.setShowWindowCallback(() async {
        debugPrint('[Main] 收到显示窗口请求');
        
        // 检查窗口状态
        final isVisible = await windowManager.isVisible();
        
        if (!isVisible) {
          // 先恢复任务栏图标
          await windowManager.setSkipTaskbar(false);
          debugPrint('[Main] 已恢复任务栏显示');
          
          // 显示窗口
          await windowManager.show();
          debugPrint('[Main] 窗口已显示');
          
          // 短暂延迟
          await Future.delayed(const Duration(milliseconds: 50));
        }
        
        // 聚焦窗口
        await windowManager.focus();
        debugPrint('[Main] 窗口已聚焦');
      });
    });
  }
  
  // 2. 初始化开机自启配置
  if (Platform.isWindows) {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    launchAtStartup.setup(
      appName: packageInfo.appName,
      appPath: Platform.resolvedExecutable,
      args: <String>['--autostart'], // 写入注册表时，附带静默启动暗号
    );
  }
  
  // 初始化所有核心服务（按正确顺序，包括 ErrorLogger 文件日志和 CrashRecoveryService）
  final servicesInitialized = await ServiceInitializer.instance.initializeAll();
  if (!servicesInitialized) {
    ErrorLogger.instance.critical('核心服务初始化失败', context: 'main');
  }
  
  // 标记应用启动（用于崩溃检测）
  await CrashRecoveryService.instance.markAppStarting();
  
  // 主窗口初始化
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    
    // 3. 初始化窗口管理器
    const windowOptions = WindowOptions(
      minimumSize: ui.Size(800, 600),
      center: true,
      skipTaskbar: false,
    );
    
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      // 启用关闭前拦截，这样 onWindowClose 才会被调用
      await windowManager.setPreventClose(true);
      
      if (isAutoStart) {
        // 【开机自启模式】：底层已经是隐藏的了，这里只需在任务栏也隐藏掉即可
        debugPrint('[Main] 开机自启模式，隐藏主窗口到托盘');
        await windowManager.hide();
        await windowManager.setSkipTaskbar(true);
      } else {
        // 【用户手动双击模式】：手动把底层隐藏的窗口呼唤出来
        await windowManager.show();
        await windowManager.focus();
      }
    });
    
    await TrayService.instance.init();
    await WindowsNotificationService.instance.init();
    await ThemeService.instance.init();
  }
  
  // 延迟标记应用正常运行（等待 5 秒确保应用稳定）
  Future.delayed(const Duration(seconds: 5), () {
    CrashRecoveryService.instance.markAppRunning();
    debugPrint('[Main] 应用已稳定运行，崩溃标志已清除');
    
    // 启动后检查流程: 1.锁定检查 → 2.更新检查 → 3.通知检查
    // 注意：如果是开机自启，这些检查仍然会执行，但不会显示对话框（因为窗口隐藏）
    if (!isAutoStart) {
      _checkAppLockOnStartup();
    } else {
      debugPrint('[Main] 开机自启模式，跳过启动检查对话框');
    }
  });
  
  runApp(const MyApp());
}

/// 启动时检查应用锁定状态
Future<void> _checkAppLockOnStartup() async {
  try {
    debugPrint('[Main] 开始检查应用锁定状态...');
    final lockInfo = await AppLockService.instance.checkAppLockOnStartup();
    
    if (lockInfo != null && lockInfo.isLocked) {
      debugPrint('[Main] ⚠️ 应用已被锁定');
      // 延迟显示锁定对话框，确保主窗口已完全加载
      await Future.delayed(const Duration(seconds: 1));
      
      final context = navigatorKey.currentContext;
      if (context != null && context.mounted) {
        // 显示锁定弹窗（用户只能退出应用）
        await showAppLockDialog(context, lockInfo);
      }
      // 注意：如果显示了锁定弹窗，用户会被强制退出，不会执行后续代码
    } else {
      debugPrint('[Main] 应用状态正常，继续启动流程');
      // 应用未被锁定，继续检查更新
      _checkUpdateOnStartup();
    }
  } catch (e) {
    debugPrint('[Main] 检查应用锁定状态失败: $e');
    // 检查失败，允许正常使用，继续检查更新
    _checkUpdateOnStartup();
  }
}

/// 启动时检查更新
Future<void> _checkUpdateOnStartup() async {
  try {
    debugPrint('[Main] 开始检查更新...');
    final updateInfo = await UpdateService.instance.checkUpdateOnStartup();
    
    if (updateInfo != null) {
      debugPrint('[Main] 发现新版本: ${updateInfo.latestVersion}');
      // 延迟显示更新对话框，确保主窗口已完全加载
      await Future.delayed(const Duration(seconds: 2));
      
      final context = navigatorKey.currentContext;
      if (context != null && context.mounted) {
        // 显示更新弹窗，并等待用户处理完成
        await showUpdateDialog(context, updateInfo);
        debugPrint('[Main] 更新弹窗已关闭');
      }
    } else {
      debugPrint('[Main] 当前已是最新版本');
    }
  } catch (e) {
    debugPrint('[Main] 检查更新失败: $e');
  } finally {
    // 无论更新检查成功或失败，都要检查通知
    _checkNotificationsOnStartup();
  }
}

/// 启动时检查通知
Future<void> _checkNotificationsOnStartup() async {
  try {
    debugPrint('[Main] 开始检查通知...');
    
    // 短暂延迟，确保更新弹窗完全关闭
    await Future.delayed(const Duration(milliseconds: 500));
    
    final notifications = await NotificationService.instance.getUnreadNotifications();
    
    if (notifications.isNotEmpty) {
      debugPrint('[Main] 发现 ${notifications.length} 条未读通知');
      
      final context = navigatorKey.currentContext;
      if (context != null && context.mounted) {
        showNotifications(context, notifications);
      }
    } else {
      debugPrint('[Main] 没有未读通知');
    }
  } catch (e) {
    debugPrint('[Main] 检查通知失败: $e');
  }
}

/// 设置全局错误处理
void _setupErrorHandling() {
  // Flutter 框架错误处理
  FlutterError.onError = (FlutterErrorDetails details) {
    // 忽略 Flutter 框架的键盘事件 bug（已知问题，不影响功能）
    // https://github.com/flutter/flutter/issues/
    final errorString = details.exception.toString();
    if (errorString.contains('keysPressed.isNotEmpty') ||
        errorString.contains('Attempted to send a key down event')) {
      // 静默忽略这个已知的 Flutter bug
      if (kDebugMode) {
        debugPrint('[已知问题] Flutter 键盘事件 bug，已忽略');
      }
      return;
    }
    
    ErrorLogger.instance.error(
      details.exception,
      context: 'FlutterError: ${details.context?.toDescription() ?? "unknown"}',
      stack: details.stack,
    );
    // 在调试模式下仍然打印到控制台
    if (kDebugMode) {
      FlutterError.dumpErrorToConsole(details);
    }
  };
  
  // 异步错误处理
  PlatformDispatcher.instance.onError = (error, stack) {
    // 忽略 Flutter 框架的键盘事件 bug
    final errorString = error.toString();
    if (errorString.contains('keysPressed.isNotEmpty') ||
        errorString.contains('Attempted to send a key down event')) {
      if (kDebugMode) {
        debugPrint('[已知问题] Flutter 键盘事件 bug，已忽略');
      }
      return true;
    }
    
    ErrorLogger.instance.critical(
      error,
      context: 'PlatformDispatcher',
      stack: stack,
    );
    return true; // 返回 true 表示错误已处理
  };
}

/// 小部件窗口应用
class WidgetWindowApp extends StatefulWidget {
  final int windowId;
  final Map<String, dynamic> argument;
  
  const WidgetWindowApp({
    super.key,
    required this.windowId,
    required this.argument,
  });

  @override
  State<WidgetWindowApp> createState() => _WidgetWindowAppState();
}

class _WidgetWindowAppState extends State<WidgetWindowApp> {
  late WindowController _windowController;
  bool _isDisposed = false;  // 添加 dispose 状态标志
  
  @override
  void initState() {
    super.initState();
    _windowController = WindowController.fromWindowId(widget.windowId);
    // 使用 addPostFrameCallback 延迟初始化，避免在 initState 中直接调用异步方法
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed && mounted) {
        _initWindow();
      }
    });
  }
  
  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
  
  Future<void> _initWindow() async {
    // 检查是否已 dispose
    if (_isDisposed || !mounted) return;
    
    try {
      final widgetName = widget.argument['widgetName'] ?? '小部件';
      await _windowController.setTitle(widgetName);
      
      // 使用 WindowStyleManager 设置窗口样式
      if (Platform.isWindows) {
        final widgetId = widget.argument['widgetId'] as String?;
        
        // 等待窗口创建完成（增加延迟到100ms）
        await Future.delayed(const Duration(milliseconds: 100));
        
        // 再次检查状态
        if (_isDisposed || !mounted) return;
        
        // 使用 WindowStyleManager 设置窗口样式
        await _setWindowStyleWithManager(widgetName, widgetId);
      }
    } catch (e, stack) {
      debugPrint('[WidgetWindowApp] 窗口初始化失败: $e');
      debugPrint('[WidgetWindowApp] 堆栈: $stack');
      // 即使初始化失败，也不应该导致窗口崩溃
    }
  }
  
  /// 使用 WindowStyleManager 设置窗口样式
  Future<void> _setWindowStyleWithManager(String widgetName, String? widgetId) async {
    final manager = WindowStyleManager.instance;
    
    // 查找窗口句柄
    int hwnd = manager.findWindowByTitle(widgetName);
    if (hwnd == 0) {
      hwnd = win32.GetForegroundWindow();
    }
    if (hwnd == 0) {
      hwnd = win32.GetActiveWindow();
    }
    if (hwnd == 0) return;
    
    // 根据小部件类型选择配置
    WindowStyleConfig config;
    if (widgetId == 'eye_care') {
      // 护眼模式：点击穿透
      config = WindowStyleConfig.transparent();
    } else {
      // 普通模式：嵌入桌面
      final desktopHwnd = manager.getDesktopWorkerW();
      if (desktopHwnd != 0) {
        config = WindowStyleConfig.borderless(parentHwnd: desktopHwnd);
      } else {
        config = WindowStyleConfig.borderless(topmost: true);
      }
    }
    
    // 使用 WindowStyleManager 设置样式（带重试和超时保护）
    final result = await manager.setStyle(
      hwnd: hwnd,
      config: config,
      maxRetries: 2,
      timeout: const Duration(milliseconds: 500),
    );
    
    if (!result.success) {
      debugPrint('[WidgetWindowApp] 设置窗口样式失败: ${result.error}');
    }
  }
  
  /// 通过窗口标题查找窗口句柄
  /// 使用 FindWindow API 精确匹配窗口标题
  int _findWindowByTitle(String title) {
    final titlePtr = title.toNativeUtf16();
    try {
      // 使用 FindWindow API 通过窗口标题查找
      // 第一个参数为 null 表示不限制窗口类名
      final hwnd = win32.FindWindow(nullptr, titlePtr);
      return hwnd;
    } finally {
      calloc.free(titlePtr);
    }
  }
  
  /// 获取桌面窗口句柄
  /// Windows 桌面有多层结构：Progman -> SHELLDLL_DefView -> SysListView32
  /// 我们需要找到 WorkerW 窗口作为父窗口
  int _getDesktopWorkerW() {
    // 先找到 Progman 窗口
    final progmanPtr = 'Progman'.toNativeUtf16();
    int progman = 0;
    try {
      progman = win32.FindWindow(progmanPtr, nullptr);
    } finally {
      calloc.free(progmanPtr);
    }
    
    if (progman == 0) return 0;
    
    // 发送消息让 Windows 创建 WorkerW 窗口
    // 0x052C 是一个未公开的消息，用于创建 WorkerW
    win32.SendMessageTimeout(
      progman,
      0x052C,
      0,
      0,
      0x0000, // SMTO_NORMAL
      1000,
      nullptr,
    );
    
    // 枚举所有窗口找到 WorkerW
    int workerW = 0;
    final shellViewPtr = 'SHELLDLL_DefView'.toNativeUtf16();
    final workerWPtr = 'WorkerW'.toNativeUtf16();
    
    try {
      // 遍历所有顶级窗口
      int hwnd = win32.GetWindow(win32.GetDesktopWindow(), 5); // GW_CHILD = 5
      while (hwnd != 0) {
        // 检查是否是 WorkerW
        final classNameBuffer = calloc<Uint16>(256);
        win32.GetClassName(hwnd, classNameBuffer.cast(), 256);
        final className = classNameBuffer.cast<Utf16>().toDartString();
        calloc.free(classNameBuffer);
        
        if (className == 'WorkerW') {
          // 检查是否包含 SHELLDLL_DefView 子窗口
          final shellView = win32.FindWindowEx(hwnd, 0, shellViewPtr, nullptr);
          if (shellView != 0) {
            // 找到了包含桌面图标的 WorkerW，我们需要它后面的那个 WorkerW
            workerW = win32.GetWindow(hwnd, 2); // GW_HWNDNEXT = 2
            if (workerW != 0) {
              break;
            }
          }
        }
        hwnd = win32.GetWindow(hwnd, 2); // GW_HWNDNEXT = 2
      }
    } finally {
      calloc.free(shellViewPtr);
      calloc.free(workerWPtr);
    }
    
    // 如果没找到 WorkerW，使用 Progman
    return workerW != 0 ? workerW : progman;
  }
  
  /// 使用 Win32 API 设置窗口无边框和透明
  /// [windowTitle] 窗口标题，用于查找正确的窗口句柄
  void _setWindowStyleBorderless(String windowTitle) {
    // 优先通过窗口标题查找窗口句柄
    int hwnd = _findWindowByTitle(windowTitle);
    
    // 如果找不到，回退到原来的方法
    if (hwnd == 0) {
      hwnd = win32.GetForegroundWindow();
    }
    if (hwnd == 0) {
      hwnd = win32.GetActiveWindow();
    }
    if (hwnd == 0) return;
    
    // 窗口样式常量
    const gwlStyle = -16;
    const gwlExStyle = -20;
    const wsPopup = 0x80000000;
    const wsVisible = 0x10000000;
    const wsChild = 0x40000000;
    const wsExLayered = 0x00080000;
    const wsExToolwindow = 0x00000080;
    const wsExNoactivate = 0x08000000;
    
    // 获取桌面 WorkerW 窗口
    final desktopHwnd = _getDesktopWorkerW();
    
    if (desktopHwnd != 0) {
      // 将窗口设置为桌面的子窗口，这样它会显示在桌面上，在所有应用下方
      win32.SetParent(hwnd, desktopHwnd);
      
      // 设置为子窗口样式
      win32.SetWindowLongPtr(hwnd, gwlStyle, wsChild | wsVisible);
      win32.SetWindowLongPtr(hwnd, gwlExStyle, wsExLayered | wsExToolwindow);
    } else {
      // 如果无法获取桌面窗口，使用普通的置顶模式
      win32.SetWindowLongPtr(hwnd, gwlStyle, wsPopup | wsVisible);
      win32.SetWindowLongPtr(hwnd, gwlExStyle, wsExLayered | wsExToolwindow | wsExNoactivate);
    }
    
    // 设置窗口透明 - 使用颜色键实现透明（黑色为透明）
    // LWA_COLORKEY = 0x00000001, 黑色 = 0x00000000
    win32.SetLayeredWindowAttributes(hwnd, 0x00000000, 255, 0x00000001);
    
    // 刷新窗口
    const swpFramechanged = 0x0020;
    const swpNomove = 0x0002;
    const swpNosize = 0x0001;
    const swpShowwindow = 0x0040;
    const swpNozorder = 0x0004;
    win32.SetWindowPos(hwnd, 0, 0, 0, 0, 0, 
        swpFramechanged | swpNomove | swpNosize | swpShowwindow | swpNozorder);
  }
  
  /// 设置护眼模式窗口：支持点击穿透
  /// [windowTitle] 窗口标题，用于查找正确的窗口句柄
  void _setWindowStyleTransparent(String windowTitle) {
    // 优先通过窗口标题查找窗口句柄
    int hwnd = _findWindowByTitle(windowTitle);
    
    // 如果找不到，回退到原来的方法
    if (hwnd == 0) {
      hwnd = win32.GetForegroundWindow();
    }
    if (hwnd == 0) {
      hwnd = win32.GetActiveWindow();
    }
    if (hwnd == 0) return;
    
    // 窗口样式常量
    const gwlStyle = -16;
    const gwlExStyle = -20;
    const wsPopup = 0x80000000;
    const wsVisible = 0x10000000;
    const wsExLayered = 0x00080000;
    const wsExTopmost = 0x00000008;
    const wsExToolwindow = 0x00000080;
    const wsExTransparent = 0x00000020;  // 关键：WS_EX_TRANSPARENT 支持点击穿透
    const wsExNoactivate = 0x08000000;   // 不激活窗口
    
    // 设置新的窗口样式：弹出窗口 + 可见
    win32.SetWindowLongPtr(hwnd, gwlStyle, wsPopup | wsVisible);
    
    // 设置扩展样式：置顶 + 分层 + 工具窗口 + 透明穿透 + 不激活
    win32.SetWindowLongPtr(hwnd, gwlExStyle, 
        wsExLayered | wsExTopmost | wsExToolwindow | wsExTransparent | wsExNoactivate);
    
    // 护眼模式使用 Alpha 透明度，而不是颜色键
    // LWA_ALPHA = 0x00000002，255 = 完全不透明（由 Flutter 控制具体透明度）
    win32.SetLayeredWindowAttributes(hwnd, 0, 255, 0x00000002);
    
    // 刷新窗口框架并设置置顶
    // HWND_TOPMOST = -1，确保窗口置顶显示在桌面上
    const hwndTopmost = -1;
    const swpFramechanged = 0x0020;
    const swpNomove = 0x0002;
    const swpNosize = 0x0001;
    const swpShowwindow = 0x0040;
    win32.SetWindowPos(hwnd, hwndTopmost, 0, 0, 0, 0, 
        swpFramechanged | swpNomove | swpNosize | swpShowwindow);
  }

  @override
  Widget build(BuildContext context) {
    final widgetId = widget.argument['widgetId'] as String?;
    final opacity = (widget.argument['opacity'] as num?)?.toDouble() ?? 0.9;
    
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        // 确保所有背景透明
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.transparent,
      ),
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      // 护眼模式使用完全透明背景，其他部件使用黑色背景
      // 使用 ErrorBoundary 包装，防止单个组件错误导致整个窗口崩溃
      home: widgetId == 'eye_care'
          ? ErrorBoundary(
              showRetryButton: false,
              child: _buildWidgetContent(widgetId, opacity),
            )
          : widgetId == 'audio_visualizer'
              // 音频可视化部件使用特殊处理：无边距、无圆角，使用透明拖拽区域
              ? Container(
                  color: const Color(0xFF000000),
                  child: DraggableWidget(
                    windowController: _windowController,
                    transparent: true,
                    child: ErrorBoundary(
                      child: _buildWidgetContent(widgetId, opacity),
                    ),
                  ),
                )
              : Container(
                  color: const Color(0xFF000000),  // 黑色背景会被颜色键设为透明
                  padding: const EdgeInsets.all(2),
                  child: DraggableWidget(
                    windowController: _windowController,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: ErrorBoundary(
                        child: _buildWidgetContent(widgetId, opacity),
                      ),
                    ),
                  ),
                ),
    );
  }
  
  Widget _buildWidgetContent(String? widgetId, double opacity) {
    switch (widgetId) {
      case 'clock':
        return ClockWidget(opacity: opacity);
      case 'system_monitor':
        return SystemMonitorWidget(opacity: opacity);
      case 'sticky_note':
        return StickyNoteWidget(opacity: opacity);
      case 'countdown':
        return CountdownWidget(opacity: opacity);
      case 'quick_launcher':
        return QuickLauncherWidget(opacity: opacity);
      case 'quick_launcher_new':
        // 新的快捷启动小部件，使用窗口通信
        return _buildQuickLauncherNew(opacity);
      case 'weather':
        return WeatherWidget(opacity: opacity);
      case 'audio_visualizer':
        // 获取皮肤设置
        final skinIndex = (widget.argument['skinIndex'] as int?) ?? 1;
        final skin = AudioVisualizerSkin.values[skinIndex.clamp(0, AudioVisualizerSkin.values.length - 1)];
        return AudioVisualizerWidget(opacity: opacity, skin: skin);
      case 'translate':
        // 翻译小部件已迁移到 C# 实现 (TranslateWidgetWindow)
        // Flutter 版本已禁用，仅使用 C# 版本
        return Container(
          decoration: BoxDecoration(
            color: Colors.purple.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Text(
              '翻译小部件由 C# 版本提供',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        );
      case 'eye_care':
        return _buildEyeCareWidget(opacity);
      default:
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E).withOpacity(opacity),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Center(
            child: Text(
              '未知小部件',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
    }
  }

  Widget _buildQuickLauncherNew(double opacity) {
    // 使用新的快捷启动小部件
    return const QuickLauncherWindow();
  }
  
  Widget _buildEyeCareWidget(double opacity) {
    // 护眼模式现在由 C# 程序 EyeCareOverlay.exe 处理
    // 这里只显示一个控制面板提示
    return EyeCareWidget(opacity: opacity);
  }
}

/// 可拖拽的小部件包装器
/// 使用 Stack 在顶部添加一个透明的拖拽区域，不影响子组件的交互
/// 对于嵌入桌面的子窗口，使用手动拖拽方式（SetWindowPos）
/// 可拖拽的小部件包装器
/// 使用 Stack 在顶部添加一个透明的拖拽区域，不影响子组件的交互
class DraggableWidget extends StatefulWidget {
  final Widget child;
  final WindowController windowController;
  final bool transparent; // 是否使用完全透明的拖拽区域
  
  const DraggableWidget({
    super.key,
    required this.child,
    required this.windowController,
    this.transparent = false,
  });

  @override
  State<DraggableWidget> createState() => _DraggableWidgetState();
}

class _DraggableWidgetState extends State<DraggableWidget> {
  // 缓存窗口句柄
  int _cachedHwnd = 0;
  // 鼠标起始屏幕位置
  int _mouseStartX = 0;
  int _mouseStartY = 0;
  // 窗口起始位置
  int _windowStartX = 0;
  int _windowStartY = 0;
  // 是否正在拖拽
  bool _isDragging = false;
  // 节流控制：上次移动时间
  DateTime? _lastMoveTime;
  static const _moveThrottleMs = 16; // 约 60fps
  
  @override
  void initState() {
    super.initState();
    // 延迟获取窗口句柄，确保窗口已创建
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _findAndCacheWindowHandle();
    });
  }
  
  /// 查找并缓存窗口句柄
  void _findAndCacheWindowHandle() {
    if (!Platform.isWindows) return;
    
    try {
      int hwnd = win32.GetActiveWindow();
      if (hwnd == 0) hwnd = win32.GetForegroundWindow();
      if (hwnd != 0) _cachedHwnd = hwnd;
    } catch (e) {
      // 静默失败，不影响使用
    }
  }
  
  /// 检查窗口句柄是否有效
  bool _isWindowValid(int hwnd) {
    if (hwnd == 0) return false;
    try {
      return win32.IsWindow(hwnd) != 0;
    } catch (e) {
      return false;
    }
  }
  
  /// 获取鼠标屏幕坐标
  (int, int) _getMouseScreenPosition() {
    final point = calloc<win32.POINT>();
    try {
      win32.GetCursorPos(point);
      return (point.ref.x, point.ref.y);
    } catch (e) {
      return (0, 0);
    } finally {
      calloc.free(point);
    }
  }
  
  /// 获取窗口当前位置
  (int, int) _getWindowPosition(int hwnd) {
    if (!_isWindowValid(hwnd)) return (0, 0);
    final rect = calloc<win32.RECT>();
    try {
      win32.GetWindowRect(hwnd, rect);
      return (rect.ref.left, rect.ref.top);
    } catch (e) {
      return (0, 0);
    } finally {
      calloc.free(rect);
    }
  }
  
  /// 移动窗口到新位置
  void _moveWindow(int hwnd, int x, int y) {
    if (!_isWindowValid(hwnd)) return;
    try {
      const swpNosize = 0x0001;
      const swpNozorder = 0x0004;
      const swpNoactivate = 0x0010;
      win32.SetWindowPos(hwnd, 0, x, y, 0, 0, swpNosize | swpNozorder | swpNoactivate);
    } catch (e) {
      // 静默失败
    }
  }
  
  /// 开始拖拽
  void _onPanStart(DragStartDetails details) {
    if (!Platform.isWindows) return;
    
    int hwnd = _cachedHwnd;
    if (hwnd == 0) {
      try {
        hwnd = win32.GetActiveWindow();
        if (hwnd == 0) hwnd = win32.GetForegroundWindow();
        if (hwnd != 0) _cachedHwnd = hwnd;
      } catch (e) {
        return;
      }
    }
    if (hwnd == 0) return;
    
    _isDragging = true;
    final (mouseX, mouseY) = _getMouseScreenPosition();
    _mouseStartX = mouseX;
    _mouseStartY = mouseY;
    final (winX, winY) = _getWindowPosition(hwnd);
    _windowStartX = winX;
    _windowStartY = winY;
  }
  
  /// 拖拽更新（带节流）
  void _onPanUpdate(DragUpdateDetails details) {
    if (!Platform.isWindows || !_isDragging || _cachedHwnd == 0) return;
    
    // 节流：限制更新频率
    final now = DateTime.now();
    if (_lastMoveTime != null && 
        now.difference(_lastMoveTime!).inMilliseconds < _moveThrottleMs) {
      return;
    }
    _lastMoveTime = now;
    
    final (mouseX, mouseY) = _getMouseScreenPosition();
    final dx = mouseX - _mouseStartX;
    final dy = mouseY - _mouseStartY;
    final newX = _windowStartX + dx;
    final newY = _windowStartY + dy;
    _moveWindow(_cachedHwnd, newX, newY);
  }
  
  /// 拖拽结束
  void _onPanEnd(DragEndDetails details) {
    _isDragging = false;
    _lastMoveTime = null;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 30,
          child: MouseRegion(
            cursor: SystemMouseCursors.move,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              child: widget.transparent 
                  ? Container(color: Colors.transparent)
                  : Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withOpacity(0.1),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

// 全局导航键，用于在启动时显示更新对话框
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          title: '多秘工具箱',
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh', 'CN'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('zh', 'CN'),
            Locale('en', 'US'),
          ],
          theme: ThemeService.instance.themeData,
          home: const AppShell(),
        );
      },
    );
  }
}
