// 窗口样式管理器
// 优化 Win32 API 调用，减少重复操作
// 支持批量设置、重试限制和超时保护

import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:win32/win32.dart' as win32;

/// 窗口样式配置
class WindowStyleConfig {
  /// 窗口样式
  final int style;

  /// 扩展窗口样式
  final int exStyle;

  /// 是否置顶
  final bool topmost;

  /// 是否透明（点击穿透）
  final bool transparent;

  /// 父窗口句柄
  final int? parentHwnd;

  /// 透明度 (0-255)
  final int alpha;

  /// 颜色键（用于颜色键透明）
  final int? colorKey;

  const WindowStyleConfig({
    this.style = 0,
    this.exStyle = 0,
    this.topmost = false,
    this.transparent = false,
    this.parentHwnd,
    this.alpha = 255,
    this.colorKey,
  });

  /// 创建无边框窗口配置
  factory WindowStyleConfig.borderless({
    bool topmost = false,
    int? parentHwnd,
  }) {
    const wsPopup = 0x80000000;
    const wsVisible = 0x10000000;
    const wsChild = 0x40000000;
    const wsExLayered = 0x00080000;
    const wsExToolwindow = 0x00000080;
    const wsExNoactivate = 0x08000000;

    return WindowStyleConfig(
      style: parentHwnd != null ? (wsChild | wsVisible) : (wsPopup | wsVisible),
      exStyle: parentHwnd != null
          ? (wsExLayered | wsExToolwindow)
          : (wsExLayered | wsExToolwindow | wsExNoactivate),
      topmost: topmost,
      parentHwnd: parentHwnd,
      colorKey: 0x00000000, // 黑色透明
    );
  }

  /// 创建透明穿透窗口配置（护眼模式）
  factory WindowStyleConfig.transparent() {
    const wsPopup = 0x80000000;
    const wsVisible = 0x10000000;
    const wsExLayered = 0x00080000;
    const wsExTopmost = 0x00000008;
    const wsExToolwindow = 0x00000080;
    const wsExTransparent = 0x00000020;
    const wsExNoactivate = 0x08000000;

    return const WindowStyleConfig(
      style: wsPopup | wsVisible,
      exStyle: wsExLayered | wsExTopmost | wsExToolwindow | wsExTransparent | wsExNoactivate,
      topmost: true,
      transparent: true,
    );
  }
}

/// 窗口样式设置结果
class WindowStyleResult {
  /// 是否成功
  final bool success;

  /// 错误信息
  final String? error;

  /// 重试次数
  final int retryCount;

  /// 耗时（毫秒）
  final int elapsedMs;

  const WindowStyleResult({
    required this.success,
    this.error,
    this.retryCount = 0,
    this.elapsedMs = 0,
  });
}

/// 窗口样式管理器
/// 批量设置窗口样式，减少 API 调用次数
class WindowStyleManager {
  /// 私有构造函数
  WindowStyleManager._();

  /// 单例实例
  static final WindowStyleManager instance = WindowStyleManager._();

  /// 默认最大重试次数
  static const int defaultMaxRetries = 2;

  /// 默认超时时间
  static const Duration defaultTimeout = Duration(milliseconds: 500);

  /// API 调用计数（用于测试）
  int _apiCallCount = 0;

  /// API 调用计数
  int get apiCallCount => _apiCallCount;

  /// 重置 API 调用计数
  void resetApiCallCount() => _apiCallCount = 0;

  /// 重置重试计数（用于服务恢复）
  void resetRetryCount() {
    _apiCallCount = 0;
    debugPrint('[WindowStyleManager] 重置状态');
  }

  /// 设置窗口样式
  /// [hwnd] 窗口句柄
  /// [config] 样式配置
  /// [maxRetries] 最大重试次数，默认 2
  /// [timeout] 超时时间，默认 500ms
  Future<WindowStyleResult> setStyle({
    required int hwnd,
    required WindowStyleConfig config,
    int maxRetries = defaultMaxRetries,
    Duration timeout = defaultTimeout,
  }) async {
    if (!Platform.isWindows) {
      return const WindowStyleResult(
        success: false,
        error: '仅支持 Windows 平台',
      );
    }

    if (hwnd == 0) {
      return const WindowStyleResult(
        success: false,
        error: '无效的窗口句柄',
      );
    }

    final stopwatch = Stopwatch()..start();
    var retryCount = 0;
    String? lastError;

    while (retryCount <= maxRetries) {
      // 检查超时
      if (stopwatch.elapsedMilliseconds > timeout.inMilliseconds) {
        stopwatch.stop();
        return WindowStyleResult(
          success: false,
          error: '操作超时',
          retryCount: retryCount,
          elapsedMs: stopwatch.elapsedMilliseconds,
        );
      }

      try {
        // 批量设置窗口样式
        final success = _applyStyle(hwnd, config);
        _apiCallCount++;

        if (success) {
          stopwatch.stop();
          // 成功时不打印日志，减少输出
          return WindowStyleResult(
            success: true,
            retryCount: retryCount,
            elapsedMs: stopwatch.elapsedMilliseconds,
          );
        }

        lastError = '设置窗口样式失败';
      } catch (e, stack) {
        lastError = e.toString();
        ErrorLogger.instance.log(
          e,
          stack,
          context: 'WindowStyleManager.setStyle',
        );
      }

      retryCount++;
      if (retryCount <= maxRetries) {
        // 短暂延迟后重试
        await Future.delayed(const Duration(milliseconds: 50));
      }
    }

    stopwatch.stop();
    return WindowStyleResult(
      success: false,
      error: lastError ?? '未知错误',
      retryCount: retryCount,
      elapsedMs: stopwatch.elapsedMilliseconds,
    );
  }

  /// 应用窗口样式
  bool _applyStyle(int hwnd, WindowStyleConfig config) {
    const gwlStyle = -16;
    const gwlExStyle = -20;

    try {
      // 设置父窗口
      if (config.parentHwnd != null) {
        try {
          win32.SetParent(hwnd, config.parentHwnd!);
        } catch (e) {
          debugPrint('[WindowStyleManager] SetParent 失败: $e');
          // 继续执行，不中断
        }
      }

      // 设置窗口样式
      if (config.style != 0) {
        try {
          win32.SetWindowLongPtr(hwnd, gwlStyle, config.style);
        } catch (e) {
          debugPrint('[WindowStyleManager] SetWindowLongPtr(style) 失败: $e');
        }
      }

      // 设置扩展样式
      if (config.exStyle != 0) {
        try {
          win32.SetWindowLongPtr(hwnd, gwlExStyle, config.exStyle);
        } catch (e) {
          debugPrint('[WindowStyleManager] SetWindowLongPtr(exStyle) 失败: $e');
        }
      }

      // 设置透明度
      try {
        if (config.colorKey != null) {
          // 使用颜色键透明
          win32.SetLayeredWindowAttributes(
            hwnd,
            config.colorKey!,
            config.alpha,
            0x00000001, // LWA_COLORKEY
          );
        } else {
          // 使用 Alpha 透明
          win32.SetLayeredWindowAttributes(
            hwnd,
            0,
            config.alpha,
            0x00000002, // LWA_ALPHA
          );
        }
      } catch (e) {
        debugPrint('[WindowStyleManager] SetLayeredWindowAttributes 失败: $e');
      }

      // 刷新窗口
      const swpFramechanged = 0x0020;
      const swpNomove = 0x0002;
      const swpNosize = 0x0001;
      const swpShowwindow = 0x0040;

      try {
        if (config.topmost) {
          const hwndTopmost = -1;
          win32.SetWindowPos(
            hwnd,
            hwndTopmost,
            0, 0, 0, 0,
            swpFramechanged | swpNomove | swpNosize | swpShowwindow,
          );
        } else {
          const swpNozorder = 0x0004;
          win32.SetWindowPos(
            hwnd,
            0,
            0, 0, 0, 0,
            swpFramechanged | swpNomove | swpNosize | swpShowwindow | swpNozorder,
          );
        }
      } catch (e) {
        debugPrint('[WindowStyleManager] SetWindowPos 失败: $e');
      }

      return true;
    } catch (e) {
      debugPrint('[WindowStyleManager] 应用样式失败: $e');
      return false;
    }
  }

  /// 通过标题查找窗口
  int findWindowByTitle(String title) {
    if (!Platform.isWindows) return 0;

    final titlePtr = title.toNativeUtf16();
    try {
      return win32.FindWindow(nullptr, titlePtr);
    } finally {
      calloc.free(titlePtr);
    }
  }

  /// 获取桌面 WorkerW 窗口句柄
  int getDesktopWorkerW() {
    if (!Platform.isWindows) return 0;

    try {
      // 先找到 Progman 窗口
      final progmanPtr = 'Progman'.toNativeUtf16();
      int progman = 0;
      try {
        progman = win32.FindWindow(progmanPtr, nullptr);
      } finally {
        calloc.free(progmanPtr);
      }

      if (progman == 0) return 0;

      // 发送消息让 Windows 创建 WorkerW 窗口
      try {
        win32.SendMessageTimeout(
          progman,
          0x052C,
          0,
          0,
          0x0000,
          1000,
          nullptr,
        );
      } catch (e) {
        debugPrint('[WindowStyleManager] SendMessageTimeout 失败: $e');
        return progman; // 返回 Progman 作为备选
      }

      // 枚举所有窗口找到 WorkerW
      int workerW = 0;
      final shellViewPtr = 'SHELLDLL_DefView'.toNativeUtf16();

      try {
        int hwnd = win32.GetWindow(win32.GetDesktopWindow(), 5);
        int maxIterations = 1000; // 防止无限循环
        
        while (hwnd != 0 && maxIterations > 0) {
          maxIterations--;
          
          try {
            final classNameBuffer = calloc<Uint16>(256);
            win32.GetClassName(hwnd, classNameBuffer.cast(), 256);
            final className = classNameBuffer.cast<Utf16>().toDartString();
            calloc.free(classNameBuffer);

            if (className == 'WorkerW') {
              final shellView = win32.FindWindowEx(hwnd, 0, shellViewPtr, nullptr);
              if (shellView != 0) {
                workerW = win32.GetWindow(hwnd, 2);
                if (workerW != 0) break;
              }
            }
          } catch (e) {
            debugPrint('[WindowStyleManager] 枚举窗口时出错: $e');
          }
          
          hwnd = win32.GetWindow(hwnd, 2);
        }
      } finally {
        calloc.free(shellViewPtr);
      }

      return workerW != 0 ? workerW : progman;
    } catch (e) {
      debugPrint('[WindowStyleManager] getDesktopWorkerW 失败: $e');
      return 0;
    }
  }
}
