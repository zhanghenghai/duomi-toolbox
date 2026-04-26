// 崩溃恢复服务
// 检测和处理应用崩溃，防止连续崩溃导致应用无法使用
// 通过崩溃计数和标志位实现崩溃检测

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 崩溃恢复服务
/// 检测应用是否在上次启动时崩溃，并根据崩溃次数决定是否跳过部件恢复
class CrashRecoveryService {
  /// 私有构造函数
  CrashRecoveryService._();
  
  /// 单例实例
  static final CrashRecoveryService instance = CrashRecoveryService._();
  
  /// 崩溃标志键（应用启动时设置，正常运行后清除）
  static const String _crashFlagKey = 'app_crash_flag';
  
  /// 崩溃计数键
  static const String _crashCountKey = 'app_crash_count';
  
  /// 上次崩溃时间键
  static const String _lastCrashTimeKey = 'app_last_crash_time';
  
  /// 最大连续崩溃次数（超过此次数将跳过部件恢复）
  static const int maxCrashCount = 3;
  
  /// 崩溃计数重置时间（24小时内的崩溃才计入连续崩溃）
  static const Duration crashCountResetDuration = Duration(hours: 24);
  
  /// 是否已初始化
  bool _isInitialized = false;
  
  /// 当前崩溃计数
  int _crashCount = 0;
  
  /// 是否检测到崩溃
  bool _crashDetected = false;
  
  /// 是否应该跳过部件恢复
  bool _shouldSkipWidgetRestore = false;
  
  /// 获取当前崩溃计数
  int get crashCount => _crashCount;
  
  /// 是否检测到上次崩溃
  bool get crashDetected => _crashDetected;
  
  /// 是否应该跳过部件恢复
  bool get shouldSkipWidgetRestore => _shouldSkipWidgetRestore;
  
  /// 是否已初始化
  bool get isInitialized => _isInitialized;
  
  /// 初始化崩溃恢复服务
  /// 在应用启动时调用，检测上次是否崩溃
  Future<void> init() async {
    if (_isInitialized) return;
    
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // 读取崩溃标志和计数
      final crashFlag = prefs.getBool(_crashFlagKey) ?? false;
      _crashCount = prefs.getInt(_crashCountKey) ?? 0;
      final lastCrashTimeStr = prefs.getString(_lastCrashTimeKey);
      
      // 检查崩溃计数是否应该重置（超过24小时）
      if (lastCrashTimeStr != null) {
        final lastCrashTime = DateTime.tryParse(lastCrashTimeStr);
        if (lastCrashTime != null) {
          final elapsed = DateTime.now().difference(lastCrashTime);
          if (elapsed > crashCountResetDuration) {
            // 超过24小时，重置崩溃计数
            _crashCount = 0;
            await prefs.setInt(_crashCountKey, 0);
            debugPrint('[CrashRecovery] 崩溃计数已重置（超过24小时）');
          }
        }
      }
      
      // 如果上次启动时设置了崩溃标志，说明上次崩溃了
      if (crashFlag) {
        _crashDetected = true;
        _crashCount++;
        
        // 更新崩溃计数和时间
        await prefs.setInt(_crashCountKey, _crashCount);
        await prefs.setString(_lastCrashTimeKey, DateTime.now().toIso8601String());
        
        // 记录崩溃日志
        ErrorLogger.instance.critical(
          '检测到应用崩溃，当前连续崩溃次数: $_crashCount',
          context: 'CrashRecoveryService.init',
        );
        
        // 判断是否应该跳过部件恢复
        if (_crashCount >= maxCrashCount) {
          _shouldSkipWidgetRestore = true;
          debugPrint('[CrashRecovery] 连续崩溃 $_crashCount 次，将跳过部件恢复');
          ErrorLogger.instance.warning(
            '连续崩溃 $_crashCount 次，将跳过部件自动恢复',
            context: 'CrashRecoveryService.init',
          );
        }
      }
      
      _isInitialized = true;
      debugPrint('[CrashRecovery] 初始化完成，崩溃检测: $_crashDetected, 崩溃计数: $_crashCount');
    } catch (e, stack) {
      debugPrint('[CrashRecovery] 初始化失败: $e');
      ErrorLogger.instance.error(
        e,
        context: 'CrashRecoveryService.init',
        stack: stack,
      );
      // 初始化失败时默认不跳过部件恢复
      _isInitialized = true;
    }
  }
  
  /// 标记应用启动
  /// 在应用启动时调用，设置崩溃标志
  /// 如果应用正常运行，会在稍后调用 markAppRunning 清除标志
  Future<void> markAppStarting() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_crashFlagKey, true);
      debugPrint('[CrashRecovery] 已标记应用启动');
    } catch (e) {
      debugPrint('[CrashRecovery] 标记应用启动失败: $e');
    }
  }
  
  /// 标记应用正常运行
  /// 在应用成功启动并稳定运行后调用，清除崩溃标志和计数
  Future<void> markAppRunning() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_crashFlagKey, false);
      await prefs.setInt(_crashCountKey, 0);
      _crashCount = 0;
      _shouldSkipWidgetRestore = false;
      debugPrint('[CrashRecovery] 已标记应用正常运行，崩溃计数已重置');
    } catch (e) {
      debugPrint('[CrashRecovery] 标记应用正常运行失败: $e');
    }
  }
  
  /// 清除崩溃状态
  /// 手动清除所有崩溃相关状态
  Future<void> clearCrashState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_crashFlagKey);
      await prefs.remove(_crashCountKey);
      await prefs.remove(_lastCrashTimeKey);
      _crashCount = 0;
      _crashDetected = false;
      _shouldSkipWidgetRestore = false;
      debugPrint('[CrashRecovery] 崩溃状态已清除');
    } catch (e) {
      debugPrint('[CrashRecovery] 清除崩溃状态失败: $e');
    }
  }
  
  /// 重置服务状态（仅用于测试）
  void reset() {
    _isInitialized = false;
    _crashCount = 0;
    _crashDetected = false;
    _shouldSkipWidgetRestore = false;
  }
}
