// 偏好设置缓存服务
// 提供 SharedPreferences 的内存缓存层，支持批量写入
// 减少 I/O 操作，提高应用响应性

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 偏好设置缓存
/// 提供内存缓存和批量写入功能
class PreferencesCache {
  /// 私有构造函数
  PreferencesCache._();

  /// 单例实例
  static final PreferencesCache instance = PreferencesCache._();

  /// SharedPreferences 实例
  SharedPreferences? _prefs;

  /// 内存缓存
  final Map<String, dynamic> _cache = {};

  /// 待写入队列
  final Map<String, dynamic> _pendingWrites = {};

  /// 批量写入定时器
  Timer? _batchTimer;

  /// 批量写入延迟
  static const Duration batchDelay = Duration(milliseconds: 500);

  /// 是否已初始化
  bool _initialized = false;

  /// 写入操作计数（用于测试）
  int _writeOperationCount = 0;

  /// 是否已初始化
  bool get isInitialized => _initialized;

  /// 写入操作计数
  int get writeOperationCount => _writeOperationCount;

  /// 初始化，加载所有偏好设置到缓存
  Future<void> init() async {
    if (_initialized) return;

    try {
      _prefs = await SharedPreferences.getInstance();

      // 加载所有键值到缓存
      final keys = _prefs!.getKeys();
      for (final key in keys) {
        _cache[key] = _prefs!.get(key);
      }

      _initialized = true;
      debugPrint('[PreferencesCache] 初始化完成，加载 ${keys.length} 个键值');
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'PreferencesCache.init',
      );
      // 初始化失败时仍然标记为已初始化，使用空缓存
      _initialized = true;
    }
  }

  /// 确保已初始化
  Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await init();
    }
  }

  /// 获取值，优先从缓存读取
  /// [key] 键名
  /// [defaultValue] 默认值
  T? get<T>(String key, {T? defaultValue}) {
    dynamic value;
    
    // 优先从缓存读取
    if (_cache.containsKey(key)) {
      value = _cache[key];
    } else if (_prefs != null) {
      // 缓存中没有，尝试从 SharedPreferences 读取
      try {
        value = _prefs!.get(key);
        if (value != null) {
          _cache[key] = value; // 更新缓存
        }
      } catch (e) {
        ErrorLogger.instance.warning(
          '读取偏好设置失败: $key',
          context: 'PreferencesCache.get',
        );
      }
    }

    // 尝试类型转换
    if (value != null) {
      if (value is T) {
        return value;
      }
      // 尝试强制转换
      try {
        final converted = value as T;
        return converted;
      } catch (_) {
        // 转换失败，返回默认值
      }
    }

    return defaultValue;
  }

  /// 获取字符串值
  String? getString(String key, {String? defaultValue}) {
    return get<String>(key, defaultValue: defaultValue);
  }

  /// 获取整数值
  int? getInt(String key, {int? defaultValue}) {
    return get<int>(key, defaultValue: defaultValue);
  }

  /// 获取双精度浮点值
  double? getDouble(String key, {double? defaultValue}) {
    return get<double>(key, defaultValue: defaultValue);
  }

  /// 获取布尔值
  bool? getBool(String key, {bool? defaultValue}) {
    return get<bool>(key, defaultValue: defaultValue);
  }

  /// 获取字符串列表
  List<String>? getStringList(String key, {List<String>? defaultValue}) {
    return get<List<String>>(key, defaultValue: defaultValue);
  }

  /// 获取 JSON 对象
  Map<String, dynamic>? getJson(String key) {
    final jsonStr = getString(key);
    if (jsonStr != null) {
      try {
        return jsonDecode(jsonStr) as Map<String, dynamic>;
      } catch (e) {
        ErrorLogger.instance.warning(
          '解析 JSON 失败: $key',
          context: 'PreferencesCache.getJson',
        );
      }
    }
    return null;
  }

  /// 设置值，异步写入
  /// [key] 键名
  /// [value] 值
  Future<void> set<T>(String key, T value) async {
    // 立即更新缓存
    _cache[key] = value;

    // 添加到待写入队列
    _pendingWrites[key] = value;

    // 启动批量写入定时器
    _scheduleBatchWrite();
  }

  /// 设置字符串值
  Future<void> setString(String key, String value) => set(key, value);

  /// 设置整数值
  Future<void> setInt(String key, int value) => set(key, value);

  /// 设置双精度浮点值
  Future<void> setDouble(String key, double value) => set(key, value);

  /// 设置布尔值
  Future<void> setBool(String key, bool value) => set(key, value);

  /// 设置字符串列表
  Future<void> setStringList(String key, List<String> value) =>
      set(key, value);

  /// 设置 JSON 对象
  Future<void> setJson(String key, Map<String, dynamic> value) =>
      setString(key, jsonEncode(value));

  /// 删除键值
  Future<void> remove(String key) async {
    _cache.remove(key);
    _pendingWrites[key] = null; // 标记为删除
    _scheduleBatchWrite();
  }

  /// 检查键是否存在
  bool containsKey(String key) {
    return _cache.containsKey(key);
  }

  /// 获取所有键
  Set<String> get keys => _cache.keys.toSet();

  /// 调度批量写入
  void _scheduleBatchWrite() {
    _batchTimer?.cancel();
    _batchTimer = Timer(batchDelay, _executeBatchWrite);
  }

  /// 执行批量写入
  Future<void> _executeBatchWrite() async {
    if (_pendingWrites.isEmpty) return;

    await _ensureInitialized();
    if (_prefs == null) return;

    // 复制待写入队列并清空
    final writes = Map<String, dynamic>.from(_pendingWrites);
    _pendingWrites.clear();

    // 执行写入
    try {
      for (final entry in writes.entries) {
        final key = entry.key;
        final value = entry.value;

        if (value == null) {
          await _prefs!.remove(key);
        } else if (value is String) {
          await _prefs!.setString(key, value);
        } else if (value is int) {
          await _prefs!.setInt(key, value);
        } else if (value is double) {
          await _prefs!.setDouble(key, value);
        } else if (value is bool) {
          await _prefs!.setBool(key, value);
        } else if (value is List<String>) {
          await _prefs!.setStringList(key, value);
        }
      }

      _writeOperationCount++;
      debugPrint('[PreferencesCache] 批量写入 ${writes.length} 个键值');
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'PreferencesCache._executeBatchWrite',
      );

      // 写入失败，将数据放回待写入队列
      for (final entry in writes.entries) {
        if (!_pendingWrites.containsKey(entry.key)) {
          _pendingWrites[entry.key] = entry.value;
        }
      }

      // 稍后重试
      _scheduleBatchWrite();
    }
  }

  /// 立即刷新所有待写入的值
  Future<void> flush() async {
    _batchTimer?.cancel();
    await _executeBatchWrite();
  }

  /// 清除缓存（不影响持久化数据）
  void clearCache() {
    _cache.clear();
    _pendingWrites.clear();
    _batchTimer?.cancel();
  }

  /// 清除所有数据（包括持久化）
  Future<void> clearAll() async {
    await _ensureInitialized();
    _cache.clear();
    _pendingWrites.clear();
    _batchTimer?.cancel();
    await _prefs?.clear();
  }

  /// 重新加载缓存
  Future<void> reload() async {
    _cache.clear();
    _initialized = false;
    await init();
  }

  /// 获取待写入队列大小
  int get pendingWriteCount => _pendingWrites.length;

  /// 是否有待写入的数据
  bool get hasPendingWrites => _pendingWrites.isNotEmpty;

  /// 释放资源
  void dispose() {
    _batchTimer?.cancel();
    _batchTimer = null;
  }
}
