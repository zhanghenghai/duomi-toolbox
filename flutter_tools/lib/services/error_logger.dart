// 错误日志服务
// 记录应用运行时的错误信息，支持查询和导出
// 支持持久化到文件，确保崩溃时日志不丢失

import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 错误日志条目
class ErrorLogEntry {
  /// 错误发生时间
  final DateTime timestamp;

  /// 错误对象
  final Object error;

  /// 堆栈跟踪
  final StackTrace? stack;

  /// 错误上下文（如：发生错误的组件或方法）
  final String? context;

  /// 错误级别
  final ErrorLevel level;

  ErrorLogEntry({
    required this.timestamp,
    required this.error,
    this.stack,
    this.context,
    this.level = ErrorLevel.error,
  });

  /// 格式化为字符串
  String format() {
    final buffer = StringBuffer();
    buffer.writeln('[${timestamp.toIso8601String()}] [${level.name.toUpperCase()}]');
    if (context != null) {
      buffer.writeln('  Context: $context');
    }
    buffer.writeln('  Error: $error');
    if (stack != null) {
      buffer.writeln('  Stack:');
      // 只显示前 5 行堆栈
      final stackLines = stack.toString().split('\n').take(5);
      for (final line in stackLines) {
        buffer.writeln('    $line');
      }
    }
    return buffer.toString();
  }

  /// 格式化为文件日志格式（更详细）
  String formatForFile() {
    final buffer = StringBuffer();
    buffer.writeln('=====================================');
    buffer.writeln('时间: ${timestamp.toIso8601String()}');
    buffer.writeln('级别: ${level.name.toUpperCase()}');
    if (context != null) {
      buffer.writeln('上下文: $context');
    }
    buffer.writeln('错误: $error');
    if (stack != null) {
      buffer.writeln('堆栈:');
      buffer.writeln(stack.toString());
    }
    buffer.writeln('=====================================');
    return buffer.toString();
  }

  /// 转换为 JSON 格式
  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'level': level.name,
    'context': context,
    'error': error.toString(),
    'stack': stack?.toString(),
  };

  @override
  String toString() => format();
}

/// 错误级别
enum ErrorLevel {
  debug,    // 调试信息
  info,     // 一般信息
  warning,  // 警告
  error,    // 错误
  critical, // 严重错误
}

/// 错误日志服务
/// 记录和管理应用运行时的错误信息
/// 支持持久化到文件，确保崩溃时日志不丢失
class ErrorLogger {
  /// 私有构造函数
  ErrorLogger._();

  /// 单例实例
  static final ErrorLogger instance = ErrorLogger._();

  /// 日志存储（使用队列限制大小）
  final Queue<ErrorLogEntry> _logs = Queue<ErrorLogEntry>();

  /// 最大日志条数
  static const int maxLogEntries = 500;

  /// 错误回调（可用于上报错误）
  void Function(ErrorLogEntry entry)? onError;

  // ==================== 文件日志相关 ====================
  
  /// 日志文件路径
  String? _logFilePath;
  
  /// 日志目录路径
  String? _logDirPath;
  
  /// 文件写入器
  IOSink? _fileSink;
  
  /// 是否已初始化文件日志
  bool _isFileLoggingInitialized = false;
  
  /// 是否正在初始化文件日志（防止并发初始化）
  bool _isInitializing = false;
  
  /// 最大日志文件大小（5MB）
  static const int maxLogFileSize = 5 * 1024 * 1024;
  
  /// 保留的日志文件数量
  static const int maxLogFiles = 3;
  
  /// 初始化文件日志
  /// 在应用启动时调用，确保日志可以持久化到文件
  Future<void> initFileLogging() async {
    if (_isFileLoggingInitialized) return;
    if (_isInitializing) return; // 防止并发初始化
    
    _isInitializing = true;
    
    try {
      // 获取应用文档目录
      final appDir = await getApplicationDocumentsDirectory();
      _logDirPath = '${appDir.path}/flutter_tools/logs';
      
      // 创建日志目录
      final logDir = Directory(_logDirPath!);
      if (!await logDir.exists()) {
        await logDir.create(recursive: true);
      }
      
      // 生成日志文件名（使用日期）
      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      _logFilePath = '$_logDirPath/error_$dateStr.log';
      
      // 如果已有文件流，先关闭
      if (_fileSink != null) {
        try {
          await _fileSink!.close();
        } catch (_) {
          // 忽略关闭错误
        }
        _fileSink = null;
      }
      
      // 打开文件写入器（追加模式）
      _fileSink = File(_logFilePath!).openWrite(mode: FileMode.append);
      
      _isFileLoggingInitialized = true;
      
      // 写入启动标记
      await _writeToFile(ErrorLogEntry(
        timestamp: DateTime.now(),
        error: '========== 应用启动 ==========',
        level: ErrorLevel.info,
        context: 'ErrorLogger.initFileLogging',
      ));
      
      debugPrint('[ErrorLogger] 文件日志初始化成功: $_logFilePath');
      
      // 检查并轮转旧日志
      await _checkAndRotateLogs();
    } catch (e, stack) {
      debugPrint('[ErrorLogger] 文件日志初始化失败: $e');
      debugPrint('[ErrorLogger] 堆栈: $stack');
      // 初始化失败不影响内存日志功能
    } finally {
      _isInitializing = false;
    }
  }
  
  /// 写入日志到文件
  Future<void> _writeToFile(ErrorLogEntry entry) async {
    if (_fileSink == null || !_isFileLoggingInitialized) return;
    
    try {
      _fileSink!.writeln(entry.formatForFile());
      // 使用 try-catch 包装 flush，避免 StreamSink 状态错误
      try {
        await _fileSink!.flush();
      } catch (flushError) {
        // flush 失败时尝试重新打开文件
        debugPrint('[ErrorLogger] flush 失败，尝试重新打开文件: $flushError');
        await _reopenFileSink();
      }
    } catch (e) {
      // 文件写入失败时静默处理，避免递归错误
      debugPrint('[ErrorLogger] 写入日志文件失败: $e');
    }
  }
  
  /// 重新打开文件流
  Future<void> _reopenFileSink() async {
    if (_logFilePath == null) return;
    
    try {
      // 关闭旧的流
      try {
        await _fileSink?.close();
      } catch (_) {
        // 忽略关闭错误
      }
      
      // 重新打开
      _fileSink = File(_logFilePath!).openWrite(mode: FileMode.append);
    } catch (e) {
      debugPrint('[ErrorLogger] 重新打开文件流失败: $e');
      _isFileLoggingInitialized = false;
    }
  }
  
  /// 检查并轮转日志文件
  Future<void> _checkAndRotateLogs() async {
    if (_logDirPath == null) return;
    
    try {
      final logDir = Directory(_logDirPath!);
      if (!await logDir.exists()) return;
      
      // 获取所有日志文件
      final logFiles = await logDir
          .list()
          .where((f) => f is File && f.path.endsWith('.log'))
          .cast<File>()
          .toList();
      
      // 按修改时间排序（最新的在前）
      logFiles.sort((a, b) {
        final aStat = a.statSync();
        final bStat = b.statSync();
        return bStat.modified.compareTo(aStat.modified);
      });
      
      // 删除超过数量限制的旧日志
      if (logFiles.length > maxLogFiles) {
        for (int i = maxLogFiles; i < logFiles.length; i++) {
          try {
            await logFiles[i].delete();
            debugPrint('[ErrorLogger] 删除旧日志文件: ${logFiles[i].path}');
          } catch (e) {
            debugPrint('[ErrorLogger] 删除旧日志文件失败: $e');
          }
        }
      }
      
      // 检查当前日志文件大小
      if (_logFilePath != null) {
        final currentFile = File(_logFilePath!);
        if (await currentFile.exists()) {
          final size = await currentFile.length();
          if (size > maxLogFileSize) {
            await _rotateCurrentLog();
          }
        }
      }
    } catch (e) {
      debugPrint('[ErrorLogger] 检查日志轮转失败: $e');
    }
  }
  
  /// 轮转当前日志文件
  Future<void> _rotateCurrentLog() async {
    if (_logFilePath == null || _logDirPath == null) return;
    
    try {
      // 关闭当前文件
      await _fileSink?.flush();
      await _fileSink?.close();
      
      // 重命名当前文件（添加时间戳）
      final currentFile = File(_logFilePath!);
      if (await currentFile.exists()) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final newPath = _logFilePath!.replaceAll('.log', '_$timestamp.log');
        await currentFile.rename(newPath);
        debugPrint('[ErrorLogger] 日志文件已轮转: $newPath');
      }
      
      // 创建新的日志文件
      _fileSink = File(_logFilePath!).openWrite(mode: FileMode.append);
      
      // 再次检查并删除多余的旧日志
      await _checkAndRotateLogs();
    } catch (e) {
      debugPrint('[ErrorLogger] 轮转日志文件失败: $e');
    }
  }
  
  /// 关闭文件日志
  Future<void> closeFileLogging() async {
    if (!_isFileLoggingInitialized) return;
    
    try {
      // 写入关闭标记
      await _writeToFile(ErrorLogEntry(
        timestamp: DateTime.now(),
        error: '========== 应用关闭 ==========',
        level: ErrorLevel.info,
        context: 'ErrorLogger.closeFileLogging',
      ));
      
      await _fileSink?.flush();
      await _fileSink?.close();
      _fileSink = null;
      _isFileLoggingInitialized = false;
      debugPrint('[ErrorLogger] 文件日志已关闭');
    } catch (e) {
      debugPrint('[ErrorLogger] 关闭文件日志失败: $e');
    }
  }
  
  /// 获取日志目录路径
  String? get logDirPath => _logDirPath;
  
  /// 获取当前日志文件路径
  String? get currentLogFilePath => _logFilePath;
  
  /// 是否已初始化文件日志
  bool get isFileLoggingInitialized => _isFileLoggingInitialized;

  /// 记录错误
  /// [error] 错误对象
  /// [stack] 堆栈跟踪
  /// [context] 错误上下文
  /// [level] 错误级别
  void log(
    Object error,
    StackTrace? stack, {
    String? context,
    ErrorLevel level = ErrorLevel.error,
  }) {
    final entry = ErrorLogEntry(
      timestamp: DateTime.now(),
      error: error,
      stack: stack,
      context: context,
      level: level,
    );

    // 添加到日志队列
    _logs.addLast(entry);

    // 限制日志大小
    while (_logs.length > maxLogEntries) {
      _logs.removeFirst();
    }

    // 打印到控制台（调试模式）
    if (kDebugMode) {
      debugPrint(entry.format());
    }

    // ERROR 和 CRITICAL 级别的日志写入文件
    if (level.index >= ErrorLevel.error.index && _isFileLoggingInitialized) {
      _writeToFile(entry);
      
      // CRITICAL 级别立即刷新（已在 _writeToFile 中处理）
    }

    // 触发回调
    onError?.call(entry);
  }

  /// 记录调试信息
  void debug(String message, {String? context}) {
    log(message, null, context: context, level: ErrorLevel.debug);
  }

  /// 记录一般信息
  void info(String message, {String? context}) {
    log(message, null, context: context, level: ErrorLevel.info);
  }

  /// 记录警告
  void warning(String message, {String? context, StackTrace? stack}) {
    log(message, stack, context: context, level: ErrorLevel.warning);
  }

  /// 记录错误
  void error(Object error, {String? context, StackTrace? stack}) {
    log(error, stack, context: context, level: ErrorLevel.error);
  }

  /// 记录严重错误
  void critical(Object error, {String? context, StackTrace? stack}) {
    log(error, stack, context: context, level: ErrorLevel.critical);
  }

  /// 获取最近的错误日志
  /// [limit] 返回的最大条数
  /// [level] 过滤的最低错误级别
  List<ErrorLogEntry> getRecentLogs({
    int limit = 100,
    ErrorLevel? minLevel,
  }) {
    var logs = _logs.toList().reversed;

    if (minLevel != null) {
      logs = logs.where((e) => e.level.index >= minLevel.index);
    }

    return logs.take(limit).toList();
  }

  /// 获取指定时间范围内的日志
  List<ErrorLogEntry> getLogsByTimeRange({
    required DateTime start,
    required DateTime end,
    ErrorLevel? minLevel,
  }) {
    var logs = _logs.where((e) =>
        e.timestamp.isAfter(start) && e.timestamp.isBefore(end));

    if (minLevel != null) {
      logs = logs.where((e) => e.level.index >= minLevel.index);
    }

    return logs.toList();
  }

  /// 获取指定上下文的日志
  List<ErrorLogEntry> getLogsByContext(String context, {int limit = 50}) {
    return _logs
        .where((e) => e.context?.contains(context) ?? false)
        .toList()
        .reversed
        .take(limit)
        .toList();
  }

  /// 清除所有日志
  void clear() {
    _logs.clear();
  }

  /// 导出日志为字符串
  String export({ErrorLevel? minLevel}) {
    final logs = getRecentLogs(limit: maxLogEntries, minLevel: minLevel);
    return logs.map((e) => e.format()).join('\n---\n');
  }

  /// 获取日志统计
  Map<ErrorLevel, int> getStatistics() {
    final stats = <ErrorLevel, int>{};
    for (final level in ErrorLevel.values) {
      stats[level] = _logs.where((e) => e.level == level).length;
    }
    return stats;
  }

  /// 日志条数
  int get length => _logs.length;

  /// 是否有错误级别以上的日志
  bool get hasErrors =>
      _logs.any((e) => e.level.index >= ErrorLevel.error.index);

  /// 是否有严重错误
  bool get hasCriticalErrors =>
      _logs.any((e) => e.level == ErrorLevel.critical);
}
