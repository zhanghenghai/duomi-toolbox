// 定时器管理器
// 集中管理所有周期性任务，支持暂停和恢复
// 确保资源正确释放，避免内存泄漏

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 定时器状态
enum TimerState {
  running,   // 运行中
  paused,    // 已暂停
  cancelled, // 已取消
}

/// 受管理的定时器
class ManagedTimer {
  /// 唯一标识符
  final String id;

  /// 执行间隔
  final Duration duration;

  /// 回调函数
  final void Function() callback;

  /// 分组名称
  final String? group;

  /// 内部定时器
  Timer? _timer;

  /// 当前状态
  TimerState _state = TimerState.cancelled;

  /// 上次执行时间
  DateTime? _lastExecutionTime;

  /// 创建时间
  final DateTime createdAt;

  ManagedTimer({
    required this.id,
    required this.duration,
    required this.callback,
    this.group,
  }) : createdAt = DateTime.now();

  /// 是否活跃
  bool get isActive => _timer?.isActive ?? false;

  /// 是否暂停
  bool get isPaused => _state == TimerState.paused;

  /// 是否已取消
  bool get isCancelled => _state == TimerState.cancelled;

  /// 当前状态
  TimerState get state => _state;

  /// 上次执行时间
  DateTime? get lastExecutionTime => _lastExecutionTime;

  /// 启动定时器
  void start() {
    if (_state == TimerState.running) return;

    _timer?.cancel();
    _timer = Timer.periodic(duration, (_) {
      _lastExecutionTime = DateTime.now();
      try {
        callback();
      } catch (e, stack) {
        ErrorLogger.instance.log(
          e,
          stack,
          context: 'TimerManager.ManagedTimer($id).callback',
        );
      }
    });
    _state = TimerState.running;
  }

  /// 暂停定时器
  void pause() {
    if (_state != TimerState.running) return;

    _timer?.cancel();
    _timer = null;
    _state = TimerState.paused;
  }

  /// 恢复定时器
  void resume() {
    if (_state != TimerState.paused) return;
    start();
  }

  /// 取消定时器
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _state = TimerState.cancelled;
  }

  /// 立即执行一次回调
  void executeNow() {
    _lastExecutionTime = DateTime.now();
    try {
      callback();
    } catch (e, stack) {
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'TimerManager.ManagedTimer($id).executeNow',
      );
    }
  }
}

/// 定时器管理器
/// 集中管理所有周期性任务，支持暂停和恢复
class TimerManager {
  /// 私有构造函数
  TimerManager._();

  /// 单例实例
  static final TimerManager instance = TimerManager._();

  /// 注册的定时器
  final Map<String, ManagedTimer> _timers = {};

  /// 分组索引
  final Map<String, Set<String>> _groupIndex = {};

  /// 注册定时器
  /// [id] 唯一标识符
  /// [duration] 执行间隔
  /// [callback] 回调函数
  /// [group] 分组名称，用于批量操作
  /// [startImmediately] 是否立即启动，默认 true
  /// [executeOnStart] 是否在启动时立即执行一次，默认 false
  /// 返回定时器 ID
  String register({
    required String id,
    required Duration duration,
    required void Function() callback,
    String? group,
    bool startImmediately = true,
    bool executeOnStart = false,
  }) {
    // 如果已存在同 ID 的定时器，先取消
    if (_timers.containsKey(id)) {
      debugPrint('[TimerManager] 定时器已存在，先取消: $id');
      cancel(id);
    }

    final timer = ManagedTimer(
      id: id,
      duration: duration,
      callback: callback,
      group: group,
    );

    _timers[id] = timer;

    // 添加到分组索引
    if (group != null) {
      _groupIndex.putIfAbsent(group, () => {});
      _groupIndex[group]!.add(id);
    }

    if (startImmediately) {
      timer.start();
      if (executeOnStart) {
        timer.executeNow();
      }
    }

    debugPrint('[TimerManager] 注册定时器: $id, 间隔: ${duration.inMilliseconds}ms, 分组: $group');
    return id;
  }

  /// 取消定时器
  void cancel(String id) {
    final timer = _timers.remove(id);
    if (timer != null) {
      timer.cancel();

      // 从分组索引中移除
      if (timer.group != null) {
        _groupIndex[timer.group]?.remove(id);
      }

      debugPrint('[TimerManager] 取消定时器: $id');
    }
  }

  /// 暂停定时器
  void pause(String id) {
    final timer = _timers[id];
    if (timer != null) {
      timer.pause();
      debugPrint('[TimerManager] 暂停定时器: $id');
    }
  }

  /// 恢复定时器
  void resume(String id) {
    final timer = _timers[id];
    if (timer != null) {
      timer.resume();
      debugPrint('[TimerManager] 恢复定时器: $id');
    }
  }

  /// 暂停分组内所有定时器
  void pauseGroup(String group) {
    final ids = _groupIndex[group];
    if (ids != null) {
      for (final id in ids) {
        pause(id);
      }
      debugPrint('[TimerManager] 暂停分组: $group (${ids.length} 个定时器)');
    }
  }

  /// 恢复分组内所有定时器
  void resumeGroup(String group) {
    final ids = _groupIndex[group];
    if (ids != null) {
      for (final id in ids) {
        resume(id);
      }
      debugPrint('[TimerManager] 恢复分组: $group (${ids.length} 个定时器)');
    }
  }

  /// 取消分组内所有定时器
  void cancelGroup(String group) {
    final ids = _groupIndex[group]?.toList();
    if (ids != null) {
      for (final id in ids) {
        cancel(id);
      }
      _groupIndex.remove(group);
      debugPrint('[TimerManager] 取消分组: $group (${ids.length} 个定时器)');
    }
  }

  /// 取消所有定时器
  void cancelAll() {
    final count = _timers.length;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _groupIndex.clear();
    debugPrint('[TimerManager] 取消所有定时器 ($count 个)');
  }

  /// 暂停所有定时器
  void pauseAll() {
    for (final timer in _timers.values) {
      timer.pause();
    }
    debugPrint('[TimerManager] 暂停所有定时器 (${_timers.length} 个)');
  }

  /// 恢复所有定时器
  void resumeAll() {
    for (final timer in _timers.values) {
      timer.resume();
    }
    debugPrint('[TimerManager] 恢复所有定时器 (${_timers.length} 个)');
  }

  /// 释放所有定时器（别名，与 ResourceManager 保持一致）
  void disposeAll() => cancelAll();

  /// 获取定时器
  ManagedTimer? getTimer(String id) => _timers[id];

  /// 检查定时器是否存在
  bool hasTimer(String id) => _timers.containsKey(id);

  /// 获取定时器状态
  TimerState? getState(String id) => _timers[id]?.state;

  /// 获取分组内的定时器 ID 列表
  List<String> getGroupTimerIds(String group) {
    return _groupIndex[group]?.toList() ?? [];
  }

  /// 获取所有定时器 ID
  List<String> get allTimerIds => _timers.keys.toList();

  /// 获取所有分组名称
  List<String> get allGroups => _groupIndex.keys.toList();

  /// 获取定时器数量
  int get timerCount => _timers.length;

  /// 获取活跃定时器数量
  int get activeTimerCount =>
      _timers.values.where((t) => t.isActive).length;

  /// 获取暂停定时器数量
  int get pausedTimerCount =>
      _timers.values.where((t) => t.isPaused).length;

  /// 获取定时器统计信息
  Map<String, dynamic> getStatistics() {
    return {
      'total': timerCount,
      'active': activeTimerCount,
      'paused': pausedTimerCount,
      'groups': _groupIndex.map((k, v) => MapEntry(k, v.length)),
    };
  }
  
  /// 注册安全定时器
  /// 自动包装回调，检查 dispose 和 mounted 状态
  /// [id] 唯一标识符
  /// [duration] 执行间隔
  /// [callback] 回调函数
  /// [isActiveCheck] 活跃状态检查函数，返回 false 时跳过回调执行
  /// [group] 分组名称
  /// [startImmediately] 是否立即启动
  /// [executeOnStart] 是否在启动时立即执行一次
  String registerSafe({
    required String id,
    required Duration duration,
    required void Function() callback,
    required bool Function() isActiveCheck,
    String? group,
    bool startImmediately = true,
    bool executeOnStart = false,
  }) {
    // 包装回调，添加安全检查
    void safeCallback() {
      // 检查是否仍然活跃
      if (!isActiveCheck()) {
        debugPrint('[TimerManager] 回调跳过，组件已不活跃: $id');
        return;
      }
      
      try {
        callback();
      } catch (e, stack) {
        ErrorLogger.instance.error(
          e,
          context: 'TimerManager.safeCallback($id)',
          stack: stack,
        );
      }
    }
    
    return register(
      id: id,
      duration: duration,
      callback: safeCallback,
      group: group,
      startImmediately: startImmediately,
      executeOnStart: executeOnStart,
    );
  }
}
