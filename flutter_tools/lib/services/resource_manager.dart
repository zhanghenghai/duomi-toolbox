// 资源管理器
// 跟踪和管理资源生命周期，确保资源正确释放
// 支持资源注册、分组管理、内存监控

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 可释放资源接口
abstract class Disposable {
  /// 释放资源
  void dispose();
}

/// 资源包装器（用于包装任意资源）
class ResourceWrapper implements Disposable {
  /// 资源 ID
  final String id;

  /// 分组名称
  final String? group;

  /// 释放回调
  final VoidCallback? onDispose;

  /// 资源描述
  final String? description;

  /// 注册时间
  final DateTime registeredAt;

  /// 是否已释放
  bool _isDisposed = false;

  ResourceWrapper({
    required this.id,
    this.group,
    this.onDispose,
    this.description,
  }) : registeredAt = DateTime.now();

  /// 是否已释放
  bool get isDisposed => _isDisposed;

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    try {
      onDispose?.call();
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'ResourceWrapper($id).dispose',
      );
    }
  }
}

/// Timer 资源包装器
class TimerResource implements Disposable {
  /// 资源 ID
  final String id;

  /// 分组名称
  final String? group;

  /// 内部 Timer
  final Timer timer;

  /// 注册时间
  final DateTime registeredAt;

  /// 是否已释放
  bool _isDisposed = false;

  TimerResource({
    required this.id,
    required this.timer,
    this.group,
  }) : registeredAt = DateTime.now();

  /// 是否已释放
  bool get isDisposed => _isDisposed;

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    timer.cancel();
  }
}

/// StreamSubscription 资源包装器
class StreamResource<T> implements Disposable {
  /// 资源 ID
  final String id;

  /// 分组名称
  final String? group;

  /// 内部订阅
  final StreamSubscription<T> subscription;

  /// 注册时间
  final DateTime registeredAt;

  /// 是否已释放
  bool _isDisposed = false;

  StreamResource({
    required this.id,
    required this.subscription,
    this.group,
  }) : registeredAt = DateTime.now();

  /// 是否已释放
  bool get isDisposed => _isDisposed;

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    subscription.cancel();
  }
}

/// 资源统计信息
class ResourceStatistics {
  /// 总资源数
  final int totalCount;

  /// 已释放资源数
  final int disposedCount;

  /// 活跃资源数
  final int activeCount;

  /// 分组统计
  final Map<String, int> groupCounts;

  /// 资源类型统计
  final Map<String, int> typeCounts;

  const ResourceStatistics({
    required this.totalCount,
    required this.disposedCount,
    required this.activeCount,
    required this.groupCounts,
    required this.typeCounts,
  });
}

/// 资源管理器
/// 跟踪资源使用，确保正确释放
class ResourceManager {
  /// 私有构造函数
  ResourceManager._();

  /// 单例实例
  static final ResourceManager instance = ResourceManager._();

  /// 注册的资源
  final Map<String, Disposable> _resources = {};

  /// 分组索引
  final Map<String, Set<String>> _groupIndex = {};

  /// 资源类型索引
  final Map<String, Set<String>> _typeIndex = {};

  /// 最大资源数量（防止内存泄漏）
  static const int maxResources = 1000;

  /// 资源释放回调
  void Function(String id)? onResourceDisposed;

  /// 注册资源
  /// [id] 唯一标识符
  /// [resource] 可释放资源
  /// [group] 分组名称
  /// 返回资源 ID
  String register(String id, Disposable resource, {String? group}) {
    // 如果已存在同 ID 的资源，先释放
    if (_resources.containsKey(id)) {
      debugPrint('[ResourceManager] 资源已存在，先释放: $id');
      dispose(id);
    }

    // 检查资源数量限制
    if (_resources.length >= maxResources) {
      debugPrint('[ResourceManager] 资源数量达到上限，清理已释放资源');
      _cleanupDisposed();

      // 如果仍然超过限制，记录警告
      if (_resources.length >= maxResources) {
        ErrorLogger.instance.warning(
          '资源数量达到上限 ($maxResources)，可能存在内存泄漏',
          context: 'ResourceManager.register',
        );
      }
    }

    _resources[id] = resource;

    // 添加到分组索引
    if (group != null) {
      _groupIndex.putIfAbsent(group, () => {});
      _groupIndex[group]!.add(id);
    }

    // 添加到类型索引
    final typeName = resource.runtimeType.toString();
    _typeIndex.putIfAbsent(typeName, () => {});
    _typeIndex[typeName]!.add(id);

    debugPrint('[ResourceManager] 注册资源: $id, 类型: $typeName, 分组: $group');
    return id;
  }

  /// 注册 Timer 资源
  String registerTimer(String id, Timer timer, {String? group}) {
    final resource = TimerResource(id: id, timer: timer, group: group);
    return register(id, resource, group: group);
  }

  /// 注册 StreamSubscription 资源
  String registerStream<T>(
    String id,
    StreamSubscription<T> subscription, {
    String? group,
  }) {
    final resource = StreamResource<T>(
      id: id,
      subscription: subscription,
      group: group,
    );
    return register(id, resource, group: group);
  }

  /// 注册自定义释放回调
  String registerCallback(
    String id,
    VoidCallback onDispose, {
    String? group,
    String? description,
  }) {
    final resource = ResourceWrapper(
      id: id,
      onDispose: onDispose,
      group: group,
      description: description,
    );
    return register(id, resource, group: group);
  }

  /// 释放资源
  void dispose(String id) {
    final resource = _resources.remove(id);
    if (resource != null) {
      try {
        resource.dispose();
        debugPrint('[ResourceManager] 释放资源: $id');
        onResourceDisposed?.call(id);
      } catch (e, stack) {
        ErrorLogger.instance.log(
          e,
          stack,
          context: 'ResourceManager.dispose($id)',
        );
      }

      // 从索引中移除
      _removeFromIndexes(id, resource);
    }
  }

  /// 从索引中移除资源
  void _removeFromIndexes(String id, Disposable resource) {
    // 从分组索引移除
    for (final group in _groupIndex.keys.toList()) {
      _groupIndex[group]?.remove(id);
      if (_groupIndex[group]?.isEmpty ?? false) {
        _groupIndex.remove(group);
      }
    }

    // 从类型索引移除
    final typeName = resource.runtimeType.toString();
    _typeIndex[typeName]?.remove(id);
    if (_typeIndex[typeName]?.isEmpty ?? false) {
      _typeIndex.remove(typeName);
    }
  }

  /// 释放分组内所有资源
  void disposeGroup(String group) {
    final ids = _groupIndex[group]?.toList();
    if (ids != null) {
      for (final id in ids) {
        dispose(id);
      }
      _groupIndex.remove(group);
      debugPrint('[ResourceManager] 释放分组: $group (${ids.length} 个资源)');
    }
  }

  /// 释放所有资源
  void disposeAll() {
    final count = _resources.length;
    final ids = _resources.keys.toList();
    for (final id in ids) {
      dispose(id);
    }
    _resources.clear();
    _groupIndex.clear();
    _typeIndex.clear();
    debugPrint('[ResourceManager] 释放所有资源 ($count 个)');
  }

  /// 清理已释放的资源
  void _cleanupDisposed() {
    final toRemove = <String>[];
    for (final entry in _resources.entries) {
      final resource = entry.value;
      bool isDisposed = false;

      if (resource is ResourceWrapper) {
        isDisposed = resource.isDisposed;
      } else if (resource is TimerResource) {
        isDisposed = resource.isDisposed;
      } else if (resource is StreamResource) {
        isDisposed = resource.isDisposed;
      }

      if (isDisposed) {
        toRemove.add(entry.key);
      }
    }

    for (final id in toRemove) {
      final resource = _resources.remove(id);
      if (resource != null) {
        _removeFromIndexes(id, resource);
      }
    }

    if (toRemove.isNotEmpty) {
      debugPrint('[ResourceManager] 清理已释放资源: ${toRemove.length} 个');
    }
  }

  /// 检查资源是否存在
  bool hasResource(String id) => _resources.containsKey(id);

  /// 获取资源
  Disposable? getResource(String id) => _resources[id];

  /// 获取分组内的资源 ID 列表
  List<String> getGroupResourceIds(String group) {
    return _groupIndex[group]?.toList() ?? [];
  }

  /// 获取所有资源 ID
  List<String> get allResourceIds => _resources.keys.toList();

  /// 获取所有分组名称
  List<String> get allGroups => _groupIndex.keys.toList();

  /// 获取资源数量
  int get resourceCount => _resources.length;

  /// 获取活跃资源数量（未释放）
  int get activeResourceCount {
    int count = 0;
    for (final resource in _resources.values) {
      bool isDisposed = false;
      if (resource is ResourceWrapper) {
        isDisposed = resource.isDisposed;
      } else if (resource is TimerResource) {
        isDisposed = resource.isDisposed;
      } else if (resource is StreamResource) {
        isDisposed = resource.isDisposed;
      }
      if (!isDisposed) count++;
    }
    return count;
  }

  /// 获取资源统计信息
  ResourceStatistics getStatistics() {
    final groupCounts = <String, int>{};
    for (final entry in _groupIndex.entries) {
      groupCounts[entry.key] = entry.value.length;
    }

    final typeCounts = <String, int>{};
    for (final entry in _typeIndex.entries) {
      typeCounts[entry.key] = entry.value.length;
    }

    final activeCount = activeResourceCount;
    return ResourceStatistics(
      totalCount: _resources.length,
      disposedCount: _resources.length - activeCount,
      activeCount: activeCount,
      groupCounts: groupCounts,
      typeCounts: typeCounts,
    );
  }

  /// 获取内存使用估算（字节）
  /// 注意：这只是一个粗略估算
  int get estimatedMemoryUsage {
    // 每个资源估算 100 字节基础开销
    // Timer 额外 50 字节
    // StreamSubscription 额外 100 字节
    int estimate = 0;
    for (final resource in _resources.values) {
      estimate += 100; // 基础开销
      if (resource is TimerResource) {
        estimate += 50;
      } else if (resource is StreamResource) {
        estimate += 100;
      }
    }
    return estimate;
  }

  /// 触发 GC 提示
  /// 注意：Dart 的 GC 是自动的，这只是一个提示
  void suggestGC() {
    // 先清理已释放的资源
    _cleanupDisposed();

    // 记录当前状态
    final stats = getStatistics();
    debugPrint('[ResourceManager] GC 提示 - 活跃资源: ${stats.activeCount}, '
        '总资源: ${stats.totalCount}, 估算内存: $estimatedMemoryUsage 字节');
  }
}
