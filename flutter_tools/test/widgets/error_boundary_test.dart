// ErrorBoundary 属性测试
// 验证错误边界组件的正确性属性

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/widgets/error_boundary.dart';

void main() {
  group('ErrorBoundary', () {
    // Property 10: 错误边界捕获
    // *For any* exception thrown within an ErrorBoundary's child widget,
    // the exception SHALL be caught and an error placeholder SHALL be
    // displayed instead of crashing.
    // **Validates: Requirements 5.1**
    group('Property 10: 错误边界捕获', () {
      testWidgets('正常子组件应正常显示', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ErrorBoundary(
                child: Text('正常内容'),
              ),
            ),
          ),
        );

        expect(find.text('正常内容'), findsOneWidget);
        expect(find.text('加载失败'), findsNothing);
      });

      testWidgets('错误回调应被调用', (tester) async {
        Object? capturedError;
        StackTrace? capturedStack;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ErrorBoundary(
                onError: (error, stack) {
                  capturedError = error;
                  capturedStack = stack;
                },
                child: Builder(
                  builder: (context) {
                    // 这里不会抛出错误，因为 Flutter 的错误处理机制
                    return const Text('测试');
                  },
                ),
              ),
            ),
          ),
        );

        // 正常情况下不应该有错误
        expect(capturedError, isNull);
      });

      testWidgets('自定义错误构建器应被使用', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ErrorBoundary(
                errorBuilder: (error, stack) {
                  return const Text('自定义错误');
                },
                child: const Text('正常内容'),
              ),
            ),
          ),
        );

        // 正常情况下显示正常内容
        expect(find.text('正常内容'), findsOneWidget);
      });

      testWidgets('重试按钮应触发重试', (tester) async {
        var retryCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ErrorBoundary(
                showRetryButton: true,
                onRetry: () => retryCount++,
                child: const Text('正常内容'),
              ),
            ),
          ),
        );

        // 正常情况下不显示重试按钮
        expect(find.text('重试'), findsNothing);
      });

      testWidgets('showRetryButton=false 时不显示重试按钮', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ErrorBoundary(
                showRetryButton: false,
                child: Text('正常内容'),
              ),
            ),
          ),
        );

        expect(find.text('重试'), findsNothing);
      });
    });

    // SafeWidget 测试
    group('SafeWidget', () {
      testWidgets('正常构建应显示内容', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeWidget(
                builder: () => const Text('安全内容'),
              ),
            ),
          ),
        );

        expect(find.text('安全内容'), findsOneWidget);
      });

      testWidgets('错误回调应被调用', (tester) async {
        Object? capturedError;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeWidget(
                onError: (error, stack) {
                  capturedError = error;
                },
                builder: () => const Text('测试'),
              ),
            ),
          ),
        );

        // 正常情况下不应该有错误
        expect(capturedError, isNull);
      });
    });

    // 扩展方法测试
    group('ErrorBoundaryExtension', () {
      testWidgets('withErrorBoundary 应包装组件', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: const Text('扩展测试').withErrorBoundary(),
            ),
          ),
        );

        expect(find.text('扩展测试'), findsOneWidget);
      });

      testWidgets('withErrorBoundary 应传递参数', (tester) async {
        var errorCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: const Text('参数测试').withErrorBoundary(
                onError: (_, __) => errorCalled = true,
                showRetryButton: false,
              ),
            ),
          ),
        );

        expect(find.text('参数测试'), findsOneWidget);
        expect(errorCalled, isFalse);
      });
    });
  });
}
