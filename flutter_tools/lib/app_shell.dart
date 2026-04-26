import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tools/pages/home_page.dart';
import 'package:flutter_tools/pages/software_page.dart';
import 'package:flutter_tools/pages/settings_page.dart';
import 'package:flutter_tools/pages/about_page.dart';
import 'package:flutter_tools/pages/calculator_page.dart';
import 'package:flutter_tools/pages/password_generator_page.dart';
import 'package:flutter_tools/pages/qrcode_tool_page.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'package:win32/win32.dart' as win32;
import 'package:flutter_svg/flutter_svg.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WindowListener {
  int _selectedIndex = 0; // 默认选中"首页"（索引 0）
  bool _catMode = false;
  Key _contentKey = UniqueKey();
  Size? _savedWindowSize;
  Offset? _savedWindowPosition;
  Process? _catModeProcess; // C# 猫猫模式进程

  @override
  void initState() {
    super.initState();
    _setupMessageListener();
    // 添加窗口监听器
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    // 移除窗口监听器
    windowManager.removeListener(this);
    // 清理猫猫模式进程
    _catModeProcess?.kill();
    super.dispose();
  }

  /// 进入猫猫模式（使用 C# 程序）
  Future<void> _enterCatMode() async {
    try {
      // 获取主窗口句柄（使用 Win32 API）
      final hwnd = _getMainWindowHandle();
      if (hwnd == 0) {
        debugPrint('[AppShell] 无法获取主窗口句柄');
        _showErrorDialog('无法获取窗口句柄');
        return;
      }
      
      // 查找 CatMode.exe
      final exePath = await _findCatModeExe();
      if (exePath == null) {
        debugPrint('[AppShell] 未找到 CatMode.exe');
        _showErrorDialog('未找到猫猫模式程序\n请确保 CatMode.exe 存在');
        return;
      }
      
      debugPrint('[AppShell] 启动猫猫模式: $exePath');
      
      // 隐藏主窗口
      await windowManager.hide();
      
      // 启动 C# 猫猫程序（传递主窗口句柄）
      _catModeProcess = await Process.start(
        exePath,
        ['--main-window', hwnd.toString()],
      );
      
      debugPrint('[AppShell] 猫猫模式已启动，PID: ${_catModeProcess!.pid}');
      
      // 监听进程退出
      _catModeProcess!.exitCode.then((exitCode) {
        debugPrint('[AppShell] 猫猫模式已退出，退出码: $exitCode');
        // 进程退出后自动恢复主窗口
        _restoreMainWindow();
      });
      
    } catch (e) {
      debugPrint('[AppShell] 启动猫猫模式失败: $e');
      _showErrorDialog('启动猫猫模式失败\n$e');
      // 失败时恢复主窗口
      await windowManager.show();
    }
  }
  
  /// 获取主窗口句柄（使用 Win32 API）
  int _getMainWindowHandle() {
    if (!Platform.isWindows) return 0;
    
    try {
      // 获取当前活动窗口句柄
      int hwnd = win32.GetForegroundWindow();
      if (hwnd == 0) {
        hwnd = win32.GetActiveWindow();
      }
      debugPrint('[AppShell] 主窗口句柄: $hwnd');
      return hwnd;
    } catch (e) {
      debugPrint('[AppShell] 获取窗口句柄失败: $e');
      return 0;
    }
  }
  
  /// 查找 CatMode.exe 路径
  Future<String?> _findCatModeExe() async {
    final exeDir = File(Platform.resolvedExecutable).parent.path;

    // 开发模式：优先使用环境变量指定的项目根目录，再回退到当前目录
    final envProjectRoot = Platform.environment['PROJECT_ROOT'];
    final projectRoot = (envProjectRoot != null && envProjectRoot.isNotEmpty)
        ? envProjectRoot
        : Directory.current.path;

    final possiblePaths = [
      // 开发模式路径（优先）
      '$projectRoot\\flutter_tools\\tools\\CatMode.exe',
      '$projectRoot\\tools\\CatMode.exe',

      // 发布模式路径
      '$exeDir\\CatMode.exe',
      '$exeDir\\tools\\CatMode.exe',
      '$exeDir\\..\\tools\\CatMode.exe',
    ];
    
    for (final path in possiblePaths) {
      debugPrint('[AppShell] 检查路径: $path');
      if (File(path).existsSync()) {
        debugPrint('[AppShell] 找到 CatMode.exe: $path');
        return path;
      }
    }
    
    debugPrint('[AppShell] 未找到 CatMode.exe，已检查路径:');
    for (final path in possiblePaths) {
      debugPrint('[AppShell]   - $path');
    }
    
    return null;
  }
  
  /// 恢复主窗口
  Future<void> _restoreMainWindow() async {
    try {
      await windowManager.show();
      await windowManager.focus();
      debugPrint('[AppShell] 主窗口已恢复');
    } catch (e) {
      debugPrint('[AppShell] 恢复主窗口失败: $e');
    }
  }
  
  /// 显示错误对话框
  void _showErrorDialog(String message) {
    if (!mounted) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error, color: Colors.red),
            SizedBox(width: 8),
            Text('错误'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 窗口关闭事件处理
  /// 当用户点击窗口关闭按钮时，隐藏到系统托盘而不是退出
  /// 部件窗口保持运行，只有从托盘选择"退出"时才关闭所有
  @override
  void onWindowClose() async {
    debugPrint('[AppShell] ========== 窗口关闭事件触发 ==========');
    
    // 只隐藏主窗口，不关闭部件
    // 这样可以避免 Windows 系统意外触发关闭事件时导致应用退出
    try {
      await windowManager.hide();
      await windowManager.setSkipTaskbar(true);
      debugPrint('[AppShell] 窗口已隐藏到托盘，部件继续运行');
    } catch (e) {
      debugPrint('[AppShell] 隐藏窗口失败: $e');
    }
  }

  /// 设置消息监听器
  void _setupMessageListener() {
    DesktopMultiWindow.setMethodHandler((call, fromWindowId) async {
      if (call.method == 'navigate') {
        final targetPage = call.arguments as String;
        _handleNavigation(targetPage);
      }
      return null;
    });
  }

  /// 处理导航请求
  void _handleNavigation(String targetPage) {
    // 根据目标页面标识导航到对应页面
    switch (targetPage) {
      case 'settings':
        setState(() => _selectedIndex = 2); // 设置页面
        break;
      case 'calculator':
        // 导航到计算器页面（在工具页面中）
        setState(() => _selectedIndex = 1); // 先切换到工具页面
        // 然后在工具页面中导航到计算器
        _navigateToToolPage(const CalculatorPage());
        break;
      case 'password_generator':
        setState(() => _selectedIndex = 1);
        _navigateToToolPage(const PasswordGeneratorPage());
        break;
      case 'qrcode':
        setState(() => _selectedIndex = 1);
        _navigateToToolPage(const QRCodeToolPage());
        break;
      default:
        debugPrint('未知的导航目标: $targetPage');
    }
  }

  /// 导航到工具页面
  void _navigateToToolPage(Widget page) {
    // 延迟执行，确保先切换到工具页面
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => page),
        );
      }
    });
  }

  List<Widget> get _pages => [
        const HomePage(), // 首页（新设计，整合小部件管理）
        SoftwarePage(key: ValueKey('software_$_contentKey')), // 工具页面
        const SettingsPage(), // 设置页面
        const AboutPage(), // 关于页面
      ];

  List<NavigationRailDestination> get _destinations => [
        const NavigationRailDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: Text('首页')),
        const NavigationRailDestination(
            icon: Icon(Icons.apps_outlined),
            selectedIcon: Icon(Icons.apps),
            label: Text('工具')),
        const NavigationRailDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: Text('设置')),
        const NavigationRailDestination(
            icon: Icon(Icons.info_outline),
            selectedIcon: Icon(Icons.info),
            label: Text('关于')),
      ];

  @override
  Widget build(BuildContext context) {
    if (_catMode) {
      return Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) async {
            // 开始拖动窗口
            if (Platform.isWindows) {
              await windowManager.startDragging();
            }
          },
          onTap: () async {
            if (Platform.isWindows) {
              // 先隐藏窗口，避免调整时的闪烁
              await windowManager.hide();
              
              // 恢复窗口属性
              final targetSize = _savedWindowSize ?? const Size(1000, 700);
              final targetPosition = _savedWindowPosition;
              
              await windowManager.setTitleBarStyle(TitleBarStyle.normal);
              await windowManager.setSize(targetSize);
              if (targetPosition != null) {
                await windowManager.setPosition(targetPosition);
              } else {
                await windowManager.center();
              }
              
              // 等待窗口调整完全生效
              await Future.delayed(const Duration(milliseconds: 200));
              
              // 切换到正常模式，并生成新的Key强制重建
              setState(() {
                _catMode = false;
                _contentKey = UniqueKey();
              });
              
              // 等待UI完全渲染
              await Future.delayed(const Duration(milliseconds: 100));
              
              // 显示窗口
              await windowManager.show();
              await windowManager.focus();
            } else {
              setState(() {
                _catMode = false;
              });
            }
          },
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.pink.shade50,
                  Colors.purple.shade50,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.pink.withOpacity(0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 猫猫头部装饰
                Stack(
                  alignment: Alignment.center,
                  children: [
                    // 背景圆圈
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.purple.withOpacity(0.2),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    // 猫猫图标
                    Icon(
                      Icons.pets,
                      size: 48,
                      color: Colors.pink.shade400,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // 猫猫表情
                const Text(
                  '=^・ω・^=',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                // 提示文字
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '点击回到工具',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) => setState(() => _selectedIndex = index),
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Icon(Icons.build_circle, size: 32, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text(
                    '多秘工具箱',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  IconButton(
                    tooltip: '猫猫模式',
                    icon: const Icon(Icons.pets),
                    onPressed: () async {
                      if (Platform.isWindows) {
                        await _enterCatMode();
                      }
                    },
                  ),
                ],
              ),
            ),
            destinations: _destinations,
          ),
          const VerticalDivider(width: 1),
          Expanded(
            key: _contentKey,
            child: IndexedStack(
              index: _selectedIndex,
              children: _pages,
            ),
          ),
        ],
      ),
    );
  }
}
