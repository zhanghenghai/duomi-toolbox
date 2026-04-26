// 系统命令执行器
// 执行系统命令，支持超时处理和结果缓存

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 命令执行结果
class CommandResult {
  /// 标准输出
  final String stdout;

  /// 标准错误输出
  final String stderr;

  /// 退出码
  final int exitCode;

  /// 是否来自缓存
  final bool fromCache;

  /// 结果时间戳
  final DateTime timestamp;

  /// 是否执行成功
  bool get isSuccess => exitCode == 0;

  /// 是否超时
  final bool isTimeout;

  /// 错误信息
  final String? error;

  const CommandResult({
    required this.stdout,
    required this.stderr,
    required this.exitCode,
    this.fromCache = false,
    required this.timestamp,
    this.isTimeout = false,
    this.error,
  });

  /// 创建空结果（用于错误恢复）
  factory CommandResult.empty({String? error, bool isTimeout = false}) {
    return CommandResult(
      stdout: '',
      stderr: error ?? '',
      exitCode: -1,
      fromCache: false,
      timestamp: DateTime.now(),
      isTimeout: isTimeout,
      error: error,
    );
  }

  /// 从缓存创建结果
  CommandResult copyAsFromCache() {
    return CommandResult(
      stdout: stdout,
      stderr: stderr,
      exitCode: exitCode,
      fromCache: true,
      timestamp: timestamp,
      isTimeout: isTimeout,
      error: error,
    );
  }
}

/// 缓存的结果
class CachedResult {
  /// 缓存的命令结果
  final CommandResult result;

  /// 缓存时间
  final DateTime cachedAt;

  /// 缓存有效期
  final Duration ttl;

  CachedResult({
    required this.result,
    required this.cachedAt,
    required this.ttl,
  });

  /// 检查缓存是否过期
  bool get isExpired => DateTime.now().difference(cachedAt) > ttl;
}

/// 系统命令执行器
/// 执行系统命令，支持超时和缓存
/// 注意：为了稳定性，不再使用 Isolate，因为 wmic 命令执行很快
class SystemCommandRunner {
  /// 私有构造函数
  SystemCommandRunner._();

  /// 单例实例
  static final SystemCommandRunner instance = SystemCommandRunner._();

  /// 命令结果缓存
  final Map<String, CachedResult> _cache = {};

  /// 上次执行时间记录（用于频率限制）
  final Map<String, DateTime> _lastExecutionTime = {};
  
  /// 正在执行的命令（防止并发执行同一命令）
  final Set<String> _runningCommands = {};

  /// 最小执行间隔（默认 5 秒）
  static const Duration minInterval = Duration(seconds: 5);

  /// 默认超时时间
  static const Duration defaultTimeout = Duration(seconds: 5);

  /// 默认缓存有效期（30秒，减少命令执行频率）
  static const Duration defaultCacheTtl = Duration(seconds: 30);

  /// 执行命令
  /// [command] 要执行的命令
  /// [args] 命令参数
  /// [timeout] 超时时间，默认 5 秒
  /// [cacheKey] 缓存键，用于存储和检索缓存结果
  /// [cacheTtl] 缓存有效期，默认 10 秒
  /// [respectInterval] 是否遵守最小执行间隔，默认 true
  Future<CommandResult> run({
    required String command,
    required List<String> args,
    Duration timeout = defaultTimeout,
    String? cacheKey,
    Duration cacheTtl = defaultCacheTtl,
    bool respectInterval = true,
  }) async {
    final effectiveCacheKey = cacheKey ?? _generateCacheKey(command, args);

    // 检查执行频率限制
    if (respectInterval) {
      final lastExecution = _lastExecutionTime[effectiveCacheKey];
      if (lastExecution != null) {
        final elapsed = DateTime.now().difference(lastExecution);
        if (elapsed < minInterval) {
          // 频率过高，返回缓存数据（静默处理，不打印日志）
          final cached = _cache[effectiveCacheKey];
          if (cached != null && !cached.isExpired) {
            return cached.result.copyAsFromCache();
          }
        }
      }
    }

    // 检查缓存（静默处理）
    final cached = _cache[effectiveCacheKey];
    if (cached != null && !cached.isExpired) {
      return cached.result.copyAsFromCache();
    }

    try {
      // 检查是否已有同一命令在执行
      if (_runningCommands.contains(effectiveCacheKey)) {
        debugPrint('[SystemCommandRunner] 命令正在执行，返回缓存: $effectiveCacheKey');
        // 返回缓存或空结果
        if (cached != null) {
          return cached.result.copyAsFromCache();
        }
        return CommandResult.empty(error: '命令正在执行中');
      }
      
      _runningCommands.add(effectiveCacheKey);
      
      // 直接执行命令（不再使用 Isolate，更稳定）
      final result = await _runDirect(command, args, timeout);

      // 更新执行时间
      _lastExecutionTime[effectiveCacheKey] = DateTime.now();

      // 缓存结果
      if (result.isSuccess) {
        _cache[effectiveCacheKey] = CachedResult(
          result: result,
          cachedAt: DateTime.now(),
          ttl: cacheTtl,
        );
      }

      return result;
    } catch (e, stack) {
      // 记录错误
      ErrorLogger.instance.log(
        e,
        stack,
        context: 'SystemCommandRunner.run($command ${args.join(" ")})',
      );

      // 尝试返回缓存数据
      if (cached != null) {
        debugPrint('[SystemCommandRunner] 执行失败，返回过期缓存: $effectiveCacheKey');
        return cached.result.copyAsFromCache();
      }

      // 返回空结果
      return CommandResult.empty(
        error: e.toString(),
        isTimeout: e is TimeoutException,
      );
    } finally {
      _runningCommands.remove(effectiveCacheKey);
    }
  }

  /// 直接执行命令（不使用 Isolate）
  Future<CommandResult> _runDirect(
    String command,
    List<String> args,
    Duration timeout,
  ) async {
    try {
      final process = await Process.run(
        command,
        args,
      ).timeout(
        timeout,
        onTimeout: () {
          debugPrint('[SystemCommandRunner] 命令超时: $command');
          return ProcessResult(-1, -1, '', '命令执行超时');
        },
      );

      return CommandResult(
        stdout: process.stdout.toString(),
        stderr: process.stderr.toString(),
        exitCode: process.exitCode,
        timestamp: DateTime.now(),
        isTimeout: process.exitCode == -1,
        error: process.exitCode == -1 ? '命令执行超时' : null,
      );
    } catch (e) {
      return CommandResult.empty(
        error: e.toString(),
        isTimeout: e is TimeoutException,
      );
    }
  }

  /// 生成缓存键
  String _generateCacheKey(String command, List<String> args) {
    return '$command:${args.join(":")}';
  }

  /// 清除缓存
  /// [key] 指定要清除的缓存键，为 null 时清除所有缓存
  void clearCache([String? key]) {
    if (key != null) {
      _cache.remove(key);
      _lastExecutionTime.remove(key);
    } else {
      _cache.clear();
      _lastExecutionTime.clear();
    }
  }

  /// 获取缓存的结果
  CommandResult? getCached(String cacheKey) {
    final cached = _cache[cacheKey];
    if (cached != null && !cached.isExpired) {
      return cached.result.copyAsFromCache();
    }
    return null;
  }

  /// 检查是否可以执行（频率限制）
  bool canExecute(String cacheKey) {
    final lastExecution = _lastExecutionTime[cacheKey];
    if (lastExecution == null) return true;
    return DateTime.now().difference(lastExecution) >= minInterval;
  }
  
  /// 安全执行命令
  /// 支持 dispose 检查和超时保护
  /// [command] 要执行的命令
  /// [args] 命令参数
  /// [isActiveCheck] 活跃状态检查函数，返回 false 时取消执行
  /// [timeout] 超时时间，默认 5 秒
  /// [cacheKey] 缓存键
  /// [cacheTtl] 缓存有效期
  Future<CommandResult> runSafe({
    required String command,
    required List<String> args,
    required bool Function() isActiveCheck,
    Duration timeout = defaultTimeout,
    String? cacheKey,
    Duration cacheTtl = defaultCacheTtl,
  }) async {
    // 执行前检查是否仍然活跃
    if (!isActiveCheck()) {
      debugPrint('[SystemCommandRunner] 命令取消，组件已不活跃: $command');
      return CommandResult.empty(error: '组件已 dispose，命令取消');
    }
    
    try {
      // 执行命令
      final result = await run(
        command: command,
        args: args,
        timeout: timeout,
        cacheKey: cacheKey,
        cacheTtl: cacheTtl,
      );
      
      // 执行后再次检查是否仍然活跃
      if (!isActiveCheck()) {
        debugPrint('[SystemCommandRunner] 命令完成但组件已不活跃: $command');
        // 仍然返回结果，但调用者应该忽略它
        return result;
      }
      
      return result;
    } catch (e, stack) {
      // 记录错误
      ErrorLogger.instance.error(
        e,
        context: 'SystemCommandRunner.runSafe($command ${args.join(" ")})',
        stack: stack,
      );
      
      return CommandResult.empty(
        error: e.toString(),
        isTimeout: e is TimeoutException,
      );
    }
  }
}
