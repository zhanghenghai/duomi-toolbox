// 应用重置服务
// 提供备份和恢复默认设置功能

import 'dart:io';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/preferences_cache.dart';
import 'package:flutter_tools/services/widget_container_service.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 应用重置服务
/// 提供备份当前设置和恢复到默认状态的功能
class ResetService {
  /// 私有构造函数
  ResetService._();

  /// 单例实例
  static final ResetService instance = ResetService._();

  /// 备份当前设置到文件
  /// 返回备份文件路径，失败返回 null
  Future<String?> backupSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      if (keys.isEmpty) {
        debugPrint('[ResetService] 没有需要备份的设置');
        return null;
      }

      // 创建备份数据
      final backup = <String, dynamic>{};
      for (final key in keys) {
        backup[key] = prefs.get(key);
      }

      // 获取文档目录
      final docDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${docDir.path}/ToolCat/Backups');
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      // 生成备份文件名（带时间戳）
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final backupFile = File('${backupDir.path}/settings_backup_$timestamp.json');

      // 写入备份文件
      await backupFile.writeAsString(backup.toString());
      
      debugPrint('[ResetService] 设置已备份到: ${backupFile.path}');
      return backupFile.path;
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'ResetService.backupSettings',
      );
      return null;
    }
  }

  /// 清除所有应用数据，恢复到初始状态
  /// 包括：SharedPreferences、缓存、临时文件、开机自启等
  Future<bool> resetToDefault() async {
    try {
      debugPrint('[ResetService] 开始重置应用到默认状态...');

      // 0. 关闭所有桌面小部件
      await _closeAllWidgets();

      // 1. 禁用开机自启（Windows）
      if (Platform.isWindows) {
        try {
          await launchAtStartup.disable();
          debugPrint('[ResetService] ✓ 开机自启已禁用');
        } catch (e) {
          debugPrint('[ResetService] ⚠ 禁用开机自启失败: $e');
        }
      }

      // 2. 清除 SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      debugPrint('[ResetService] ✓ SharedPreferences 已清除');

      // 3. 清除 PreferencesCache
      await PreferencesCache.instance.clearAll();
      debugPrint('[ResetService] ✓ PreferencesCache 已清除');

      // 4. 清除应用缓存目录
      try {
        final cacheDir = await getTemporaryDirectory();
        if (await cacheDir.exists()) {
          await cacheDir.delete(recursive: true);
          debugPrint('[ResetService] ✓ 缓存目录已清除');
        }
      } catch (e) {
        debugPrint('[ResetService] ⚠ 清除缓存目录失败: $e');
      }

      // 5. 清除应用支持目录（保留备份文件夹）
      try {
        final supportDir = await getApplicationSupportDirectory();
        if (await supportDir.exists()) {
          final entities = supportDir.listSync();
          for (final entity in entities) {
            // 跳过备份文件夹
            if (entity.path.contains('Backups')) continue;
            try {
              await entity.delete(recursive: true);
            } catch (e) {
              debugPrint('[ResetService] ⚠ 删除 ${entity.path} 失败: $e');
            }
          }
          debugPrint('[ResetService] ✓ 应用支持目录已清除');
        }
      } catch (e) {
        debugPrint('[ResetService] ⚠ 清除应用支持目录失败: $e');
      }

      debugPrint('[ResetService] ✅ 应用重置完成');
      return true;
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'ResetService.resetToDefault',
      );
      return false;
    }
  }

  /// 关闭所有桌面小部件
  Future<void> _closeAllWidgets() async {
    try {
      debugPrint('[ResetService] 开始关闭所有桌面小部件...');

      // 1. 停止 WidgetContainer 服务（C# 小部件容器）
      try {
        final widgetContainerService = WidgetContainerService.instance;
        if (widgetContainerService.isConnected) {
          debugPrint('[ResetService] 停止 WidgetContainer 服务...');
          await widgetContainerService.stop();
          debugPrint('[ResetService] ✓ WidgetContainer 服务已停止');
        }
      } catch (e) {
        debugPrint('[ResetService] ⚠ 停止 WidgetContainer 服务失败: $e');
      }

      // 2. 关闭所有 desktop_multi_window 创建的窗口
      try {
        final windowIds = await DesktopMultiWindow.getAllSubWindowIds();
        debugPrint('[ResetService] 找到 ${windowIds.length} 个子窗口');
        
        for (final windowId in windowIds) {
          try {
            final controller = WindowController.fromWindowId(windowId);
            await controller.close();
            debugPrint('[ResetService] ✓ 关闭窗口 ID: $windowId');
          } catch (e) {
            debugPrint('[ResetService] ⚠ 关闭窗口 $windowId 失败: $e');
          }
        }
        
        if (windowIds.isNotEmpty) {
          // 等待窗口完全关闭
          await Future.delayed(const Duration(milliseconds: 500));
        }
      } catch (e) {
        debugPrint('[ResetService] ⚠ 关闭 multi_window 窗口失败: $e');
      }

      debugPrint('[ResetService] ✓ 所有桌面小部件已关闭');
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'ResetService._closeAllWidgets',
      );
    }
  }

  /// 重启应用
  /// Windows 平台：启动新进程并退出当前进程
  Future<void> restartApp() async {
    try {
      if (Platform.isWindows) {
        final exePath = Platform.resolvedExecutable;
        debugPrint('[ResetService] 重启应用: $exePath');
        
        // 启动新进程
        await Process.start(exePath, [], mode: ProcessStartMode.detached);
        
        // 延迟退出，确保新进程启动
        await Future.delayed(const Duration(milliseconds: 500));
        exit(0);
      }
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'ResetService.restartApp',
      );
    }
  }
}
