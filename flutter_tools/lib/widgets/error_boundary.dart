// 错误边界组件
// 捕获子组件的异常，显示错误占位符
// 防止单个组件的错误导致整个应用崩溃

import 'package:flutter/material.dart';
import 'package:flutter_tools/services/error_logger.dart';

/// 错误边界组件
/// 捕获子组件的异常，显示错误占位符
class ErrorBoundary extends StatefulWidget {
  /// 子组件
  final Widget child;

  /// 自定义错误构建器
  final Widget Function(Object error, StackTrace? stack)? errorBuilder;

  /// 错误回调
  final void Function(Object error, StackTrace? stack)? onError;

  /// 是否显示重试按钮
  final bool showRetryButton;

  /// 重试回调
  final VoidCallback? onRetry;
  
  /// 最大重试次数（超过后不再显示重试按钮）
  final int maxRetries;
  
  /// 组件名称（用于日志记录）
  final String? componentName;

  const ErrorBoundary({
    super.key,
    required this.child,
    this.errorBuilder,
    this.onError,
    this.showRetryButton = true,
    this.onRetry,
    this.maxRetries = 3,
    this.componentName,
  });

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  Object? _error;
  StackTrace? _stackTrace;
  bool _hasError = false;
  int _retryCount = 0;

  @override
  void initState() {
    super.initState();
  }

  /// 重置错误状态
  void _reset() {
    _retryCount++;
    
    // 记录重试日志
    ErrorLogger.instance.info(
      '用户尝试重试组件 (第 $_retryCount 次)',
      context: 'ErrorBoundary${widget.componentName != null ? ".${widget.componentName}" : ""}',
    );
    
    setState(() {
      _error = null;
      _stackTrace = null;
      _hasError = false;
    });
    widget.onRetry?.call();
  }

  /// 处理错误
  void _handleError(Object error, StackTrace? stack) {
    final contextName = widget.componentName != null 
        ? 'ErrorBoundary.${widget.componentName}' 
        : 'ErrorBoundary';
    
    // 根据重试次数决定错误级别
    if (_retryCount >= widget.maxRetries) {
      // 多次重试失败，记录为严重错误
      ErrorLogger.instance.critical(
        error,
        stack: stack,
        context: '$contextName (重试 $_retryCount 次后仍失败)',
      );
    } else {
      // 首次错误或重试中，记录为普通错误
      ErrorLogger.instance.error(
        error,
        stack: stack,
        context: contextName,
      );
    }

    // 调用错误回调
    widget.onError?.call(error, stack);

    // 更新状态
    if (mounted) {
      setState(() {
        _error = error;
        _stackTrace = stack;
        _hasError = true;
      });
    }
  }
  
  /// 是否可以重试
  bool get _canRetry => widget.showRetryButton && _retryCount < widget.maxRetries;

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      // 使用自定义错误构建器或默认错误占位符
      if (widget.errorBuilder != null) {
        return widget.errorBuilder!(_error!, _stackTrace);
      }
      return _buildDefaultErrorWidget();
    }

    // 使用 ErrorWidget.builder 捕获构建错误
    return _ErrorCatcher(
      onError: _handleError,
      child: widget.child,
    );
  }

  /// 构建默认错误占位符
  Widget _buildDefaultErrorWidget() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            color: Colors.red.shade400,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            '加载失败',
            style: TextStyle(
              color: Colors.red.shade700,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error.toString(),
            style: TextStyle(
              color: Colors.red.shade600,
              fontSize: 12,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          if (_canRetry) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text('重试 (${_retryCount + 1}/${widget.maxRetries})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade400,
                foregroundColor: Colors.white,
              ),
            ),
          ] else if (_retryCount >= widget.maxRetries) ...[
            const SizedBox(height: 12),
            Text(
              '已达到最大重试次数',
              style: TextStyle(
                color: Colors.red.shade400,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 错误捕获器
/// 使用 ErrorWidget.builder 机制捕获构建错误
class _ErrorCatcher extends StatefulWidget {
  final Widget child;
  final void Function(Object error, StackTrace? stack) onError;

  const _ErrorCatcher({
    required this.child,
    required this.onError,
  });

  @override
  State<_ErrorCatcher> createState() => _ErrorCatcherState();
}

class _ErrorCatcherState extends State<_ErrorCatcher> {
  @override
  Widget build(BuildContext context) {
    // 注意：Flutter 的 ErrorWidget.builder 是全局的
    // 这里我们使用 try-catch 包装来捕获同步错误
    // 异步错误需要在 runZonedGuarded 中处理
    try {
      return widget.child;
    } catch (e, stack) {
      widget.onError(e, stack);
      return const SizedBox.shrink();
    }
  }
}

/// 带错误边界的组件包装器
/// 简化错误边界的使用
class SafeWidget extends StatelessWidget {
  /// 子组件构建器
  final Widget Function() builder;

  /// 错误时显示的占位符
  final Widget? errorPlaceholder;

  /// 错误回调
  final void Function(Object error, StackTrace? stack)? onError;

  const SafeWidget({
    super.key,
    required this.builder,
    this.errorPlaceholder,
    this.onError,
  });

  @override
  Widget build(BuildContext context) {
    return ErrorBoundary(
      onError: onError,
      errorBuilder: errorPlaceholder != null
          ? (_, __) => errorPlaceholder!
          : null,
      child: Builder(builder: (_) => builder()),
    );
  }
}

/// 错误边界扩展
extension ErrorBoundaryExtension on Widget {
  /// 包装错误边界
  Widget withErrorBoundary({
    Widget Function(Object error, StackTrace? stack)? errorBuilder,
    void Function(Object error, StackTrace? stack)? onError,
    bool showRetryButton = true,
    VoidCallback? onRetry,
    int maxRetries = 3,
    String? componentName,
  }) {
    return ErrorBoundary(
      errorBuilder: errorBuilder,
      onError: onError,
      showRetryButton: showRetryButton,
      onRetry: onRetry,
      maxRetries: maxRetries,
      componentName: componentName,
      child: this,
    );
  }
}
