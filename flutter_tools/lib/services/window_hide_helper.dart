import 'dart:async';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// 窗口平滑隐藏/显示辅助类
/// 
/// 通过分阶段的隐藏策略解决窗口隐藏时的闪烁问题：
/// 1. 先设置透明度为0
/// 2. 等待渲染完成
/// 3. 再调用hide方法
class WindowHideHelper {
  /// 最大重试次数
  static const int maxRetries = 2;
  
  /// 透明度生效等待时间（毫秒）- 最小化延迟
  static const Duration opacityDelay = Duration(milliseconds: 30);
  
  /// 隐藏确认等待时间（毫秒）
  static const Duration hideConfirmDelay = Duration(milliseconds: 50);
  
  /// 显示后等待时间（毫秒）
  static const Duration showDelay = Duration(milliseconds: 30);

  /// 平滑隐藏窗口
  Future<void> hideWindowSmooth() async {
    try {
      // 先设置透明度为0
      await windowManager.setOpacity(0);
      
      // 短暂等待确保透明度生效
      await Future.delayed(opacityDelay);
      
      // 隐藏窗口
      await windowManager.hide();
      
      // 等待窗口完全隐藏
      await Future.delayed(hideConfirmDelay);
      
    } catch (e) {
      debugPrint('窗口平滑隐藏失败: $e');
      try {
        await windowManager.hide();
      } catch (_) {}
    }
  }

  /// 平滑显示窗口
  Future<void> showWindowSmooth() async {
    try {
      // 显示窗口
      await windowManager.show();
      
      // 短暂等待
      await Future.delayed(showDelay);
      
      // 恢复透明度
      await windowManager.setOpacity(1);
      
      // 恢复焦点
      await windowManager.focus();
      
    } catch (e) {
      debugPrint('窗口显示失败: $e');
      await _forceRestoreWindow();
    }
  }

  /// 执行带窗口隐藏的操作
  Future<T> executeWithHiddenWindow<T>(Future<T> Function() action) async {
    try {
      await hideWindowSmooth();
      return await action();
    } finally {
      try {
        await showWindowSmooth();
      } catch (e) {
        debugPrint('窗口恢复显示失败: $e');
        await _forceRestoreWindow();
      }
    }
  }

  /// 强制恢复窗口到可用状态
  Future<void> _forceRestoreWindow() async {
    try {
      await windowManager.setOpacity(1);
    } catch (_) {}
    
    try {
      await windowManager.show();
    } catch (_) {}
    
    try {
      await windowManager.focus();
    } catch (_) {}
  }
}
