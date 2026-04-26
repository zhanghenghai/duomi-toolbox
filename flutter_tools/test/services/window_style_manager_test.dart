// WindowStyleManager 属性测试
// 验证窗口样式管理器的正确性属性
// 注意：这些测试在非 Windows 平台上会跳过实际的 Win32 调用

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/window_style_manager.dart';

void main() {
  group('WindowStyleManager', () {
    late WindowStyleManager manager;

    setUp(() {
      manager = WindowStyleManager.instance;
      manager.resetApiCallCount();
    });

    // Property 8: Win32 API 调用限制
    // *For any* window style setting operation, the number of Win32 API call
    // attempts SHALL NOT exceed 2 retries (3 total attempts).
    // **Validates: Requirements 4.2**
    group('Property 8: Win32 API 调用限制', () {
      test('无效窗口句柄应立即返回错误', () async {
        final result = await manager.setStyle(
          hwnd: 0,
          config: const WindowStyleConfig(),
        );

        expect(result.success, isFalse);
        expect(result.error, contains('无效的窗口句柄'));
        expect(result.retryCount, equals(0));
      });

      test('非 Windows 平台应返回不支持错误', () async {
        if (Platform.isWindows) {
          // 在 Windows 上跳过此测试
          return;
        }

        final result = await manager.setStyle(
          hwnd: 12345,
          config: const WindowStyleConfig(),
        );

        expect(result.success, isFalse);
        expect(result.error, contains('仅支持 Windows'));
      });

      test('maxRetries 参数应限制重试次数', () async {
        // 使用一个不存在的窗口句柄
        // 在 Windows 上会失败并重试
        if (!Platform.isWindows) return;

        final result = await manager.setStyle(
          hwnd: 99999999, // 不存在的窗口
          config: WindowStyleConfig.borderless(),
          maxRetries: 1, // 只允许 1 次重试
        );

        // 重试次数不应超过 maxRetries + 1（初始尝试 + 重试）
        expect(result.retryCount, lessThanOrEqualTo(2));
      });
    });

    // Property 9: 窗口初始化时间
    // *For any* Widget_Window initialization, the total time from start to
    // ready SHALL be less than 500ms.
    // **Validates: Requirements 4.4**
    group('Property 9: 窗口初始化时间', () {
      test('超时应在指定时间内返回', () async {
        if (!Platform.isWindows) return;

        final stopwatch = Stopwatch()..start();

        await manager.setStyle(
          hwnd: 99999999, // 不存在的窗口
          config: WindowStyleConfig.borderless(),
          timeout: const Duration(milliseconds: 200),
        );

        stopwatch.stop();

        // 应该在超时时间附近返回（允许一些误差）
        expect(stopwatch.elapsedMilliseconds, lessThan(500));
      });

      test('成功操作应在超时时间内完成', () async {
        if (!Platform.isWindows) return;

        // 找一个实际存在的窗口（桌面窗口）
        final desktopHwnd = manager.getDesktopWorkerW();
        if (desktopHwnd == 0) return; // 无法获取桌面窗口，跳过测试

        final result = await manager.setStyle(
          hwnd: desktopHwnd,
          config: const WindowStyleConfig(), // 空配置，不做实际修改
          timeout: const Duration(milliseconds: 500),
        );

        expect(result.elapsedMs, lessThan(500));
      });
    });

    // 配置测试
    group('WindowStyleConfig', () {
      test('borderless 配置应设置正确的样式', () {
        final config = WindowStyleConfig.borderless();

        expect(config.style, isNot(0));
        expect(config.exStyle, isNot(0));
        expect(config.colorKey, equals(0x00000000));
      });

      test('transparent 配置应设置透明穿透样式', () {
        final config = WindowStyleConfig.transparent();

        expect(config.topmost, isTrue);
        expect(config.transparent, isTrue);
        expect(config.exStyle, isNot(0));
      });

      test('带父窗口的 borderless 配置应设置子窗口样式', () {
        final config = WindowStyleConfig.borderless(parentHwnd: 12345);

        expect(config.parentHwnd, equals(12345));
        // 子窗口样式应该包含 WS_CHILD
        expect(config.style & 0x40000000, isNot(0)); // WS_CHILD
      });
    });

    // 工具方法测试
    group('工具方法', () {
      test('findWindowByTitle 在非 Windows 平台应返回 0', () {
        if (Platform.isWindows) return;

        final hwnd = manager.findWindowByTitle('Test Window');
        expect(hwnd, equals(0));
      });

      test('getDesktopWorkerW 在非 Windows 平台应返回 0', () {
        if (Platform.isWindows) return;

        final hwnd = manager.getDesktopWorkerW();
        expect(hwnd, equals(0));
      });

      test('apiCallCount 应正确计数', () async {
        if (!Platform.isWindows) return;

        manager.resetApiCallCount();
        expect(manager.apiCallCount, equals(0));

        // 执行一次操作（即使失败也会计数）
        await manager.setStyle(
          hwnd: 99999999,
          config: WindowStyleConfig.borderless(),
          maxRetries: 0, // 不重试
        );

        expect(manager.apiCallCount, greaterThan(0));
      });
    });
  });
}
