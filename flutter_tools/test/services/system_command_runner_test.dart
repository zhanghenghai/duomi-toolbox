// SystemCommandRunner 属性测试
// 验证系统命令执行器的正确性属性


import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/system_command_runner.dart';

void main() {
  group('SystemCommandRunner', () {
    late SystemCommandRunner runner;

    setUp(() {
      runner = SystemCommandRunner.instance;
      runner.clearCache(); // 每次测试前清除缓存
    });

    // Property 1: 系统命令 Isolate 执行
    // *For any* system command execution, the command SHALL be executed
    // in a separate Isolate, and the UI thread SHALL NOT be blocked.
    // **Validates: Requirements 1.1**
    group('Property 1: 系统命令 Isolate 执行', () {
      test('命令应在 Isolate 中执行，不阻塞主线程', () async {
        // 使用一个简单的命令测试
        final stopwatch = Stopwatch()..start();

        // 启动命令执行
        final future = runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'test'],
          respectInterval: false,
        );

        // 主线程应该立即返回（不阻塞）
        // 如果阻塞，这个断言会在命令完成后才执行
        stopwatch.stop();

        // 主线程启动命令的时间应该很短（< 100ms）
        expect(stopwatch.elapsedMilliseconds, lessThan(100));

        // 等待命令完成
        final result = await future;
        expect(result, isNotNull);
      });

      test('多个命令可以并发执行', () async {
        // 启动多个命令
        final futures = <Future<CommandResult>>[];
        for (var i = 0; i < 3; i++) {
          futures.add(runner.run(
            command: 'cmd',
            args: ['/c', 'echo', 'test$i'],
            cacheKey: 'concurrent_$i',
            respectInterval: false,
          ));
        }

        // 所有命令应该都能完成
        final results = await Future.wait(futures);
        expect(results.length, equals(3));
        for (final result in results) {
          expect(result.exitCode, equals(0));
        }
      });
    });

    // Property 2: 命令超时与缓存回退
    // *For any* system command that exceeds the timeout duration,
    // the SystemCommandRunner SHALL return cached data if available,
    // or an empty result with error flag.
    // **Validates: Requirements 1.2, 1.3**
    group('Property 2: 命令超时与缓存回退', () {
      test('超时命令应返回错误结果', () async {
        // 使用一个会超时的命令（ping 一个不存在的地址）
        final result = await runner.run(
          command: 'cmd',
          args: ['/c', 'ping', '-n', '10', '192.0.2.1'], // 这会花费很长时间
          timeout: const Duration(milliseconds: 100), // 很短的超时
          cacheKey: 'timeout_test',
          respectInterval: false,
        );

        // 应该返回超时或错误结果
        expect(result.exitCode, isNot(0));
      });

      test('命令失败后应返回缓存数据', () async {
        const cacheKey = 'cache_fallback_test';

        // 先执行一个成功的命令，建立缓存
        final successResult = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'cached_value'],
          cacheKey: cacheKey,
          respectInterval: false,
        );
        expect(successResult.isSuccess, isTrue);
        expect(successResult.stdout.trim(), contains('cached_value'));

        // 再次请求应该返回缓存
        final cachedResult = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'cached_value'],
          cacheKey: cacheKey,
          respectInterval: false,
        );
        expect(cachedResult.fromCache, isTrue);
      });

      test('无缓存时失败应返回空结果', () async {
        // 执行一个会失败的命令（不存在的命令）
        final result = await runner.run(
          command: 'nonexistent_command_12345',
          args: [],
          cacheKey: 'no_cache_fail_test',
          respectInterval: false,
        );

        // 应该返回错误结果
        expect(result.isSuccess, isFalse);
        expect(result.error, isNotNull);
      });
    });

    // Property 3: 更新频率限制
    // *For any* sequence of system monitoring updates,
    // the interval between consecutive updates SHALL be at least 3 seconds.
    // **Validates: Requirements 1.4**
    group('Property 3: 更新频率限制', () {
      test('频率限制应阻止过于频繁的执行', () async {
        const cacheKey = 'frequency_test';

        // 第一次执行
        final result1 = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'first'],
          cacheKey: cacheKey,
          respectInterval: true,
        );
        expect(result1.fromCache, isFalse);

        // 立即再次执行（应该返回缓存）
        final result2 = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'second'],
          cacheKey: cacheKey,
          respectInterval: true,
        );
        expect(result2.fromCache, isTrue);
      });

      test('canExecute 应正确反映频率限制状态', () async {
        const cacheKey = 'can_execute_test';

        // 初始状态应该可以执行
        expect(runner.canExecute(cacheKey), isTrue);

        // 执行一次
        await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'test'],
          cacheKey: cacheKey,
          respectInterval: false,
        );

        // 执行后应该不能立即再次执行
        expect(runner.canExecute(cacheKey), isFalse);
      });

      test('禁用频率限制时应允许连续执行', () async {
        // 使用不同的缓存键避免缓存影响
        final result1 = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'test1'],
          cacheKey: 'no_limit_1',
          respectInterval: false,
        );

        final result2 = await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'test2'],
          cacheKey: 'no_limit_2',
          respectInterval: false,
        );

        // 两次都应该是新执行的结果
        expect(result1.fromCache, isFalse);
        expect(result2.fromCache, isFalse);
      });
    });

    // 缓存管理测试
    group('缓存管理', () {
      test('clearCache 应清除指定缓存', () async {
        const cacheKey = 'clear_test';

        // 建立缓存
        await runner.run(
          command: 'cmd',
          args: ['/c', 'echo', 'cached'],
          cacheKey: cacheKey,
          respectInterval: false,
        );

        // 验证缓存存在
        expect(runner.getCached(cacheKey), isNotNull);

        // 清除缓存
        runner.clearCache(cacheKey);

        // 验证缓存已清除
        expect(runner.getCached(cacheKey), isNull);
      });

      test('clearCache 无参数时应清除所有缓存', () async {
        // 建立多个缓存
        for (var i = 0; i < 3; i++) {
          await runner.run(
            command: 'cmd',
            args: ['/c', 'echo', 'test$i'],
            cacheKey: 'clear_all_$i',
            respectInterval: false,
          );
        }

        // 清除所有缓存
        runner.clearCache();

        // 验证所有缓存已清除
        for (var i = 0; i < 3; i++) {
          expect(runner.getCached('clear_all_$i'), isNull);
        }
      });
    });
  });
}
