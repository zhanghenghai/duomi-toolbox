import 'dart:async';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/single_instance_service.dart';
import 'package:flutter_tools/services/widget_container_service.dart';
import 'package:system_tray/system_tray.dart';
import 'package:window_manager/window_manager.dart';

class TrayService {
  TrayService._internal();
  static final TrayService instance = TrayService._internal();

  final SystemTray _systemTray = SystemTray();
  bool _initialized = false;
  bool _isDestroyed = false;
  
  /// 防抖保护：防止快速连续点击导致崩溃
  bool _isShowingWindow = false;
  DateTime? _lastClickTime;
  
  /// 获取图标路径
  /// 优先使用可执行文件同目录下的图标，否则使用开发目录的图标
  String _getIconPath() {
    // 获取可执行文件所在目录
    final exePath = Platform.resolvedExecutable;
    final exeDir = File(exePath).parent.path;

    final envProjectRoot = Platform.environment['PROJECT_ROOT'];
    final projectRoot = (envProjectRoot != null && envProjectRoot.isNotEmpty)
        ? envProjectRoot
        : null;

    // 尝试多个可能的图标位置
    final possiblePaths = [
      '$exeDir\\data\\flutter_assets\\assets\\app_icon.ico',  // Flutter 资产目录（打包后）
      '$exeDir\\app_icon.ico',  // 可执行文件同目录
      if (projectRoot != null) '$projectRoot\\flutter_tools\\assets\\app_icon.ico',  // 开发目录 assets
      if (projectRoot != null) '$projectRoot\\flutter_tools\\windows\\runner\\resources\\app_icon.ico',  // 开发目录 windows
    ];
    
    for (final path in possiblePaths) {
      if (File(path).existsSync()) {
        debugPrint('[Tray] 找到图标: $path');
        return path;
      }
    }
    
    // 如果都找不到，返回默认路径（可能会失败，但会有日志）
    debugPrint('[Tray] 警告: 未找到图标文件，尝试使用默认路径');
    return possiblePaths.last;
  }

  Future<void> init() async {
    if (_initialized || _isDestroyed || !Platform.isWindows) {
      return;
    }

    try {
      debugPrint('Tray init start');
      const title = '多秘工具箱';
      
      // 动态获取图标路径
      final iconPath = _getIconPath();
      debugPrint('[Tray] 使用图标路径: $iconPath');

      await _systemTray.initSystemTray(
        title: title,
        iconPath: iconPath,
      );
      debugPrint('Tray initSystemTray done');

      final menu = Menu();
      await menu.buildFrom([
        MenuItemLabel(
          label: '打开主窗口',
          onClicked: (menuItem) async {
            debugPrint('[Tray] 用户点击"打开主窗口"');
            await _safeShowWindow();
          },
        ),
        MenuSeparator(),
        MenuItemLabel(
          label: '退出',
          onClicked: (menuItem) async {
            debugPrint('[Tray] 用户点击"退出"');
            // 直接退出应用
            await _forceExit();
          },
        ),
      ]);

      await _systemTray.setContextMenu(menu);

      // 设置托盘图标的 tooltip
      await _systemTray.setToolTip(title);

      _systemTray.registerSystemTrayEventHandler((eventName) async {
        debugPrint('[Tray] 托盘事件: $eventName');
        if (eventName == kSystemTrayEventClick ||
            eventName == kSystemTrayEventDoubleClick) {
          await _safeShowWindow();
        } else if (eventName == kSystemTrayEventRightClick) {
          // 右键点击时弹出菜单
          await _systemTray.popUpContextMenu();
        }
      });

      _initialized = true;
      debugPrint('Tray init success');
    } catch (e) {
      debugPrint('Tray init error: $e');
    }
  }

  Future<void> showBalloon(String title, String message) async {
    if (!_initialized || !Platform.isWindows) return;
    // 当前 system_tray 不提供直接的 Balloon/通知 API，这里先预留接口，
    // 未来可以接入专门的 Windows 通知插件或自定义 win32 实现。
    debugPrint('Tray balloon requested: $title - $message');
  }
  
  /// 安全显示窗口（带防抖保护）
  /// 防止快速连续点击导致的并发问题和崩溃
  Future<void> _safeShowWindow() async {
    // 防抖：500ms 内的重复点击忽略
    final now = DateTime.now();
    if (_lastClickTime != null && 
        now.difference(_lastClickTime!) < const Duration(milliseconds: 500)) {
      debugPrint('[Tray] 点击过快，忽略');
      return;
    }
    _lastClickTime = now;
    
    // 并发保护：如果正在显示窗口，不重复执行
    if (_isShowingWindow) {
      debugPrint('[Tray] 正在显示窗口，跳过');
      return;
    }
    
    _isShowingWindow = true;
    try {
      // 先检查窗口状态
      final isVisible = await windowManager.isVisible();
      final isFocused = await windowManager.isFocused();
      
      debugPrint('[Tray] 窗口状态: visible=$isVisible, focused=$isFocused');
      
      if (!isVisible) {
        // 先恢复任务栏图标，再显示窗口
        await windowManager.setSkipTaskbar(false);
        await windowManager.show();
        // 等待窗口显示完成
        await Future.delayed(const Duration(milliseconds: 50));
      }
      
      if (!isFocused) {
        await windowManager.focus();
      }
      
      debugPrint('[Tray] 窗口显示成功');
    } catch (e, stack) {
      debugPrint('[Tray] 显示窗口失败: $e');
      debugPrint('[Tray] 堆栈: $stack');
    } finally {
      _isShowingWindow = false;
    }
  }
  
  /// 销毁托盘图标
  /// 在应用退出前调用，确保托盘图标被正确清理
  Future<void> destroy() async {
    if (!_initialized || _isDestroyed || !Platform.isWindows) return;
    
    try {
      debugPrint('[Tray] 正在销毁托盘图标...');
      await _systemTray.destroy();
      _isDestroyed = true;
      _initialized = false;
      debugPrint('[Tray] 托盘图标已销毁');
    } catch (e) {
      debugPrint('[Tray] 销毁托盘图标失败: $e');
    }
  }
  
  /// 强制退出应用
  Future<void> _forceExit() async {
    debugPrint('[Tray] ========== 用户选择退出应用 ==========');
    
    // 1. 先关闭 WidgetContainer（C# 部件容器）
    try {
      if (WidgetContainerService.instance.isConnected) {
        debugPrint('[Tray] 正在关闭 WidgetContainer...');
        await WidgetContainerService.instance.stop();
        debugPrint('[Tray] WidgetContainer 已关闭');
      }
    } catch (e) {
      debugPrint('[Tray] 关闭 WidgetContainer 失败: $e');
    }
    
    // 2. 关闭所有 Flutter 部件窗口
    await _closeAllWidgetWindows();
    
    // 3. 销毁托盘图标（重要：防止幽灵托盘）
    await destroy();
    
    // 4. 释放单实例互斥体
    SingleInstanceService.instance.release();
    
    if (Platform.isWindows) {
      // 先杀护眼模式进程
      try {
        Process.runSync('taskkill', ['/F', '/IM', 'EyeCareOverlay.exe']);
      } catch (_) {}
      
      // 杀 WidgetContainer 进程（以防 stop 没有成功）
      try {
        Process.runSync('taskkill', ['/F', '/IM', 'WidgetContainer.exe']);
      } catch (_) {}
      
      // 给一点时间让系统清理托盘
      await Future.delayed(const Duration(milliseconds: 100));
      
      // 再杀整个进程树
      final currentPid = pid.toString();
      debugPrint('[Tray] 执行: taskkill /F /T /PID $currentPid');
      try {
        Process.runSync('taskkill', ['/F', '/T', '/PID', currentPid]);
      } catch (_) {}
    }
    
    exit(0);
  }
  
  /// 关闭所有部件窗口
  Future<void> _closeAllWidgetWindows() async {
    try {
      final subWindowIds = await DesktopMultiWindow.getAllSubWindowIds();
      debugPrint('[Tray] 找到 ${subWindowIds.length} 个部件窗口');
      
      for (final windowId in subWindowIds) {
        try {
          final controller = WindowController.fromWindowId(windowId);
          await controller.close();
          debugPrint('[Tray] 已关闭部件窗口: $windowId');
        } catch (e) {
          debugPrint('[Tray] 关闭部件窗口失败: $windowId, $e');
        }
      }
    } catch (e) {
      debugPrint('[Tray] 关闭部件窗口时出错: $e');
    }
  }
}
