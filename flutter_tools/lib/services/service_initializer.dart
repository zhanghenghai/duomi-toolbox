// 服务初始化器
// 管理所有服务的初始化顺序和生命周期
// 支持服务恢复机制

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/crash_recovery_service.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/preferences_cache.dart';
import 'package:flutter_tools/services/resource_manager.dart';
import 'package:flutter_tools/services/system_command_runner.dart';
import 'package:flutter_tools/services/timer_manager.dart';
import 'package:flutter_tools/services/window_style_manager.dart';
import 'package:flutter_tools/services/baidu_analytics_service.dart';

/// 服务状态
enum ServiceStatus {
  /// 未初始化
  uninitialized,
  /// 初始化中
  initializing,
  /// 运行中
  running,
  /// 已暂停
  paused,
  /// 错误
  error,
  /// 已停止
  stopped,
}

/// 服务信息
class ServiceInfo {
  /// 服务名称
  final String name;
  
  /// 服务状态
  ServiceStatus status;
  
  /// 初始化时间
  DateTime? initializedAt;
  
  /// 最后错误
  Object? lastError;
  
  /// 重试次数
  int retryCount;
  
  /// 最大重试次数
  final int maxRetries;
  
  ServiceInfo({
    required this.name,
    this.status = ServiceStatus.uninitialized,
    this.maxRetries = 3,
    this.retryCount = 0,
  });
}

/// 服务初始化器
/// 管理所有服务的初始化和恢复
class ServiceInitializer {
  /// 私有构造函数
  ServiceInitializer._();
  
  /// 单例实例
  static final ServiceInitializer instance = ServiceInitializer._();
  
  /// 服务信息映射
  final Map<String, ServiceInfo> _services = {};
  
  /// 是否已初始化
  bool _isInitialized = false;
  
  /// 是否是子窗口模式
  bool _isSubWindow = false;
  
  /// 初始化完成回调
  VoidCallback? onInitialized;
  
  /// 服务恢复回调
  void Function(String serviceName, bool success)? onServiceRecovered;
  
  /// 是否已初始化
  bool get isInitialized => _isInitialized;
  
  /// 是否是子窗口模式
  bool get isSubWindow => _isSubWindow;
  
  /// 子窗口精简初始化
  /// 只初始化必要的服务，不打印日志
  Future<bool> _initializeSubWindow() async {
    try {
      // 子窗口只需要 WindowStyleManager，其他服务不需要
      // 直接标记为已初始化，跳过所有服务
      _isInitialized = true;
      return true;
    } catch (e) {
      return false;
    }
  }
  
  /// 获取服务状态
  ServiceStatus getServiceStatus(String name) {
    return _services[name]?.status ?? ServiceStatus.uninitialized;
  }
  
  /// 获取所有服务信息
  Map<String, ServiceInfo> get allServices => Map.unmodifiable(_services);
  
  /// 初始化所有服务
  /// 按正确顺序初始化，确保依赖关系
  /// [isSubWindow] 是否是子窗口模式，子窗口只初始化必要服务
  Future<bool> initializeAll({bool isSubWindow = false}) async {
    if (_isInitialized) {
      debugPrint('[ServiceInitializer] 服务已初始化，跳过');
      return true;
    }
    
    _isSubWindow = isSubWindow;
    
    // 子窗口模式：静默初始化，不打印日志，只初始化必要服务
    if (isSubWindow) {
      return _initializeSubWindow();
    }
    
    debugPrint('[ServiceInitializer] 开始初始化所有服务...');
    final stopwatch = Stopwatch()..start();
    
    try {
      // 1. 首先初始化 ErrorLogger（无依赖）
      await _initializeService('ErrorLogger', () async {
        await ErrorLogger.instance.initFileLogging();
        ErrorLogger.instance.info('ErrorLogger 初始化完成', context: 'ServiceInitializer');
      });
      
      // 2. 初始化 CrashRecoveryService（依赖 ErrorLogger）
      await _initializeService('CrashRecoveryService', () async {
        await CrashRecoveryService.instance.init();
        ErrorLogger.instance.info('CrashRecoveryService 初始化完成', context: 'ServiceInitializer');
      });
      
      // 3. 初始化 ResourceManager（依赖 ErrorLogger）
      await _initializeService('ResourceManager', () async {
        ErrorLogger.instance.info('ResourceManager 初始化完成', context: 'ServiceInitializer');
      });
      
      // 4. 初始化 PreferencesCache（依赖 ErrorLogger）
      await _initializeService('PreferencesCache', () async {
        await PreferencesCache.instance.init();
        ErrorLogger.instance.info('PreferencesCache 初始化完成', context: 'ServiceInitializer');
      });
      
      // 5. 初始化 TimerManager（依赖 ResourceManager）
      await _initializeService('TimerManager', () async {
        ErrorLogger.instance.info('TimerManager 初始化完成', context: 'ServiceInitializer');
      });
      
      // 6. 初始化 SystemCommandRunner（依赖 ErrorLogger）
      await _initializeService('SystemCommandRunner', () async {
        ErrorLogger.instance.info('SystemCommandRunner 初始化完成', context: 'ServiceInitializer');
      });
      
      // 7. 初始化 WindowStyleManager（依赖 ErrorLogger）
      await _initializeService('WindowStyleManager', () async {
        ErrorLogger.instance.info('WindowStyleManager 初始化完成', context: 'ServiceInitializer');
      });
      
      // 8. 初始化 BaiduAnalyticsService（依赖 ErrorLogger 和 PreferencesCache）
      await _initializeService('BaiduAnalyticsService', () async {
        await BaiduAnalyticsService.instance.init();
        // 记录应用启动
        await BaiduAnalyticsService.instance.trackAppLaunch();
        ErrorLogger.instance.info('BaiduAnalyticsService 初始化完成', context: 'ServiceInitializer');
      });
      
      stopwatch.stop();
      _isInitialized = true;
      
      debugPrint('[ServiceInitializer] 所有服务初始化完成，耗时: ${stopwatch.elapsedMilliseconds}ms');
      ErrorLogger.instance.info(
        '所有服务初始化完成，耗时: ${stopwatch.elapsedMilliseconds}ms',
        context: 'ServiceInitializer',
      );
      
      onInitialized?.call();
      return true;
    } catch (e, stack) {
      stopwatch.stop();
      ErrorLogger.instance.critical(
        '服务初始化失败: $e',
        context: 'ServiceInitializer',
        stack: stack,
      );
      return false;
    }
  }
  
  /// 初始化单个服务
  Future<void> _initializeService(String name, Future<void> Function() initializer) async {
    final info = ServiceInfo(name: name);
    _services[name] = info;
    
    info.status = ServiceStatus.initializing;
    
    try {
      await initializer();
      info.status = ServiceStatus.running;
      info.initializedAt = DateTime.now();
      debugPrint('[ServiceInitializer] $name 初始化成功');
    } catch (e, stack) {
      info.status = ServiceStatus.error;
      info.lastError = e;
      ErrorLogger.instance.error(
        '服务 $name 初始化失败: $e',
        context: 'ServiceInitializer._initializeService',
        stack: stack,
      );
      rethrow;
    }
  }
  
  /// 尝试恢复服务
  /// [serviceName] 服务名称
  /// 返回是否恢复成功
  Future<bool> tryRecoverService(String serviceName) async {
    final info = _services[serviceName];
    if (info == null) {
      debugPrint('[ServiceInitializer] 未知服务: $serviceName');
      return false;
    }
    
    // 检查重试次数
    if (info.retryCount >= info.maxRetries) {
      debugPrint('[ServiceInitializer] 服务 $serviceName 已达到最大重试次数 (${info.maxRetries})');
      ErrorLogger.instance.warning(
        '服务 $serviceName 已达到最大重试次数',
        context: 'ServiceInitializer.tryRecoverService',
      );
      onServiceRecovered?.call(serviceName, false);
      return false;
    }
    
    info.retryCount++;
    debugPrint('[ServiceInitializer] 尝试恢复服务 $serviceName (第 ${info.retryCount} 次)');
    
    try {
      // 根据服务类型执行恢复逻辑
      switch (serviceName) {
        case 'PreferencesCache':
          await PreferencesCache.instance.init();
          break;
        case 'TimerManager':
          // TimerManager 恢复：重新启动所有暂停的定时器
          TimerManager.instance.resumeAll();
          break;
        case 'SystemCommandRunner':
          // SystemCommandRunner 恢复：清除缓存
          SystemCommandRunner.instance.clearCache();
          break;
        case 'WindowStyleManager':
          // WindowStyleManager 恢复：重置状态
          WindowStyleManager.instance.resetRetryCount();
          break;
        default:
          // 其他服务无需特殊恢复逻辑
          break;
      }
      
      info.status = ServiceStatus.running;
      info.lastError = null;
      debugPrint('[ServiceInitializer] 服务 $serviceName 恢复成功');
      ErrorLogger.instance.info(
        '服务 $serviceName 恢复成功',
        context: 'ServiceInitializer.tryRecoverService',
      );
      onServiceRecovered?.call(serviceName, true);
      return true;
    } catch (e, stack) {
      info.status = ServiceStatus.error;
      info.lastError = e;
      ErrorLogger.instance.error(
        '服务 $serviceName 恢复失败: $e',
        context: 'ServiceInitializer.tryRecoverService',
        stack: stack,
      );
      onServiceRecovered?.call(serviceName, false);
      return false;
    }
  }
  
  /// 重置服务重试计数
  void resetRetryCount(String serviceName) {
    _services[serviceName]?.retryCount = 0;
  }
  
  /// 重置所有服务重试计数
  void resetAllRetryCounts() {
    for (final info in _services.values) {
      info.retryCount = 0;
    }
  }
  
  /// 暂停所有服务
  void pauseAll() {
    debugPrint('[ServiceInitializer] 暂停所有服务');
    
    // 暂停 TimerManager
    TimerManager.instance.pauseAll();
    
    // 更新状态
    for (final info in _services.values) {
      if (info.status == ServiceStatus.running) {
        info.status = ServiceStatus.paused;
      }
    }
  }
  
  /// 恢复所有服务
  void resumeAll() {
    debugPrint('[ServiceInitializer] 恢复所有服务');
    
    // 恢复 TimerManager
    TimerManager.instance.resumeAll();
    
    // 更新状态
    for (final info in _services.values) {
      if (info.status == ServiceStatus.paused) {
        info.status = ServiceStatus.running;
      }
    }
  }
  
  /// 停止所有服务
  Future<void> stopAll() async {
    debugPrint('[ServiceInitializer] 停止所有服务');
    
    // 停止 TimerManager
    TimerManager.instance.disposeAll();
    
    // 释放 ResourceManager 中的所有资源
    ResourceManager.instance.disposeAll();
    
    // 刷新 PreferencesCache
    await PreferencesCache.instance.flush();
    
    // 关闭 ErrorLogger 文件日志
    await ErrorLogger.instance.closeFileLogging();
    
    // 更新状态
    for (final info in _services.values) {
      info.status = ServiceStatus.stopped;
    }
    
    _isInitialized = false;
    debugPrint('[ServiceInitializer] 所有服务已停止');
  }
  
  /// 获取服务健康状态
  Map<String, bool> getHealthStatus() {
    final status = <String, bool>{};
    for (final entry in _services.entries) {
      status[entry.key] = entry.value.status == ServiceStatus.running;
    }
    return status;
  }
  
  /// 检查所有服务是否健康
  bool get isHealthy {
    return _services.values.every(
      (info) => info.status == ServiceStatus.running,
    );
  }

  /// 重置初始化器状态（仅用于测试）
  void reset() {
    _services.clear();
    _isInitialized = false;
    onInitialized = null;
    onServiceRecovered = null;
  }
}
