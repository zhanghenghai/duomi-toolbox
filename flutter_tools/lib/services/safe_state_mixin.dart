// 安全状态混入
// 提供安全的 setState 和生命周期管理
// 防止在 dispose 后调用 setState 导致崩溃

import 'package:flutter/material.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 安全状态混入
/// 提供安全的 setState 和生命周期管理
/// 使用方式：class _MyWidgetState extends State<MyWidget> with SafeStateMixin
mixin SafeStateMixin<T extends StatefulWidget> on State<T> {
  /// dispose 状态标志
  bool _safeStateDisposed = false;
  
  /// 是否已 dispose
  bool get isDisposed => _safeStateDisposed;
  
  /// 是否可以安全更新状态
  bool get canUpdate => !_safeStateDisposed && mounted;
  
  /// 安全的 setState
  /// 只有在 mounted 且未 dispose 时才调用
  void safeSetState(VoidCallback fn) {
    if (canUpdate) {
      setState(fn);
    }
  }
  
  /// 安全执行异步操作
  /// 在操作完成后检查组件是否仍然活跃
  /// [operation] 要执行的异步操作
  /// [onSuccess] 操作成功后的回调（可选）
  /// [onError] 操作失败后的回调（可选）
  Future<R?> safeAsync<R>(
    Future<R> Function() operation, {
    void Function(R result)? onSuccess,
    void Function(Object error, StackTrace stack)? onError,
    String? context,
  }) async {
    try {
      final result = await operation();
      
      // 异步操作完成后检查组件是否仍然活跃
      if (!canUpdate) {
        return null;
      }
      
      onSuccess?.call(result);
      return result;
    } catch (e, stack) {
      // 记录错误
      ErrorLogger.instance.error(
        e,
        context: context ?? 'SafeStateMixin.safeAsync',
        stack: stack,
      );
      
      // 如果组件仍然活跃，调用错误回调
      if (canUpdate) {
        onError?.call(e, stack);
      }
      
      return null;
    }
  }
  
  /// 安全执行带状态更新的异步操作
  /// 在操作完成后自动调用 safeSetState
  Future<void> safeAsyncSetState(
    Future<void> Function() operation, {
    String? context,
  }) async {
    try {
      await operation();
      
      // 异步操作完成后检查组件是否仍然活跃
      if (canUpdate) {
        setState(() {});
      }
    } catch (e, stack) {
      ErrorLogger.instance.error(
        e,
        context: context ?? 'SafeStateMixin.safeAsyncSetState',
        stack: stack,
      );
    }
  }
  
  /// 创建安全的定时器回调
  /// 返回一个包装后的回调，会在执行前检查组件状态
  VoidCallback createSafeCallback(VoidCallback callback, {String? context}) {
    return () {
      if (!canUpdate) {
        return;
      }
      
      try {
        callback();
      } catch (e, stack) {
        ErrorLogger.instance.error(
          e,
          context: context ?? 'SafeStateMixin.safeCallback',
          stack: stack,
        );
      }
    };
  }
  
  /// 创建安全的状态更新回调
  /// 返回一个包装后的回调，会在执行后自动调用 safeSetState
  VoidCallback createSafeSetStateCallback(VoidCallback callback, {String? context}) {
    return () {
      if (!canUpdate) {
        return;
      }
      
      try {
        safeSetState(callback);
      } catch (e, stack) {
        ErrorLogger.instance.error(
          e,
          context: context ?? 'SafeStateMixin.safeSetStateCallback',
          stack: stack,
        );
      }
    };
  }
  
  /// 获取活跃状态检查函数
  /// 用于传递给 TimerManager.registerSafe 等方法
  bool Function() get isActiveCheck => () => canUpdate;
  
  @override
  void dispose() {
    _safeStateDisposed = true;
    super.dispose();
  }
}
