// TimerManager 属性测试
// 验证定时器管理器的正确性属性


import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/timer_manager.dart';

void main() {
  group('TimerManager', () {
    late TimerManager manager;

    setUp(() {
      manager = TimerManager.instance;
      manager.cancelAll(); // 每次测试前清除所有定时器
    });

    tearDown(() {
      manager.cancelAll(); // 测试后清理
    });

    // Property 4: Timer 可见性管理
    // *For any* Widget_Window with an associated Timer, when the window
    // becomes invisible the Timer SHALL be paused, and when it becomes
    // visible again the Timer SHALL resume.
    // **Validates: Requirements 2.1, 2.2**
    group('Property 4: Timer 可见性管理', () {
      test('暂停定时器应停止执行', () async {
        var executionCount = 0;

        manager.register(
          id: 'visibility_test',
          duration: const Duration(milliseconds: 50),
          callback: () => executionCount++,
        );

        // 等待一些执行
        await Future.delayed(const Duration(milliseconds: 120));
        final countBeforePause = executionCount;
        expect(countBeforePause, greaterThan(0));

        // 暂停
        manager.pause('visibility_test');
        expect(manager.getState('visibility_test'), equals(TimerState.paused));

        // 等待一段时间
        await Future.delayed(const Duration(milliseconds: 100));

        // 暂停期间不应有新的执行
        expect(executionCount, equals(countBeforePause));
      });

      test('恢复定时器应继续执行', () async {
        var executionCount = 0;

        manager.register(
          id: 'resume_test',
          duration: const Duration(milliseconds: 50),
          callback: () => executionCount++,
        );

        // 等待一些执行
        await Future.delayed(const Duration(milliseconds: 120));

        // 暂停
        manager.pause('resume_test');
        final countAtPause = executionCount;

        // 恢复
        manager.resume('resume_test');
        expect(manager.getState('resume_test'), equals(TimerState.running));

        // 等待更多执行
        await Future.delayed(const Duration(milliseconds: 120));

        // 恢复后应有新的执行
        expect(executionCount, greaterThan(countAtPause));
      });

      test('分组暂停应暂停组内所有定时器', () async {
        var count1 = 0;
        var count2 = 0;
        var count3 = 0;

        manager.register(
          id: 'group_pause_1',
          duration: const Duration(milliseconds: 50),
          callback: () => count1++,
          group: 'test_group',
        );

        manager.register(
          id: 'group_pause_2',
          duration: const Duration(milliseconds: 50),
          callback: () => count2++,
          group: 'test_group',
        );

        manager.register(
          id: 'group_pause_3',
          duration: const Duration(milliseconds: 50),
          callback: () => count3++,
          group: 'other_group',
        );

        // 等待一些执行
        await Future.delayed(const Duration(milliseconds: 120));

        // 暂停 test_group
        manager.pauseGroup('test_group');

        final count1AtPause = count1;
        final count2AtPause = count2;
        final count3AtPause = count3;

        // 等待更多时间
        await Future.delayed(const Duration(milliseconds: 120));

        // test_group 内的定时器不应有新执行
        expect(count1, equals(count1AtPause));
        expect(count2, equals(count2AtPause));

        // other_group 的定时器应继续执行
        expect(count3, greaterThan(count3AtPause));
      });

      test('分组恢复应恢复组内所有定时器', () async {
        var count1 = 0;
        var count2 = 0;

        manager.register(
          id: 'group_resume_1',
          duration: const Duration(milliseconds: 50),
          callback: () => count1++,
          group: 'resume_group',
        );

        manager.register(
          id: 'group_resume_2',
          duration: const Duration(milliseconds: 50),
          callback: () => count2++,
          group: 'resume_group',
        );

        // 暂停分组
        manager.pauseGroup('resume_group');

        // 等待一段时间（不应有执行）
        await Future.delayed(const Duration(milliseconds: 100));
        expect(count1, equals(0));
        expect(count2, equals(0));

        // 恢复分组
        manager.resumeGroup('resume_group');

        // 等待执行
        await Future.delayed(const Duration(milliseconds: 120));

        // 应有执行
        expect(count1, greaterThan(0));
        expect(count2, greaterThan(0));
      });
    });

    // Property 5: Timer 清理
    // *For any* widget with registered Timers, when the widget is disposed,
    // all associated Timers SHALL be cancelled.
    // **Validates: Requirements 2.3**
    group('Property 5: Timer 清理', () {
      test('取消定时器应停止执行并移除', () async {
        var executionCount = 0;

        manager.register(
          id: 'cancel_test',
          duration: const Duration(milliseconds: 50),
          callback: () => executionCount++,
        );

        // 等待一些执行
        await Future.delayed(const Duration(milliseconds: 120));
        final countBeforeCancel = executionCount;

        // 取消
        manager.cancel('cancel_test');

        // 验证已移除
        expect(manager.hasTimer('cancel_test'), isFalse);

        // 等待一段时间
        await Future.delayed(const Duration(milliseconds: 100));

        // 不应有新的执行
        expect(executionCount, equals(countBeforeCancel));
      });

      test('取消分组应移除组内所有定时器', () async {
        manager.register(
          id: 'cancel_group_1',
          duration: const Duration(milliseconds: 100),
          callback: () {},
          group: 'cancel_group',
        );

        manager.register(
          id: 'cancel_group_2',
          duration: const Duration(milliseconds: 100),
          callback: () {},
          group: 'cancel_group',
        );

        expect(manager.timerCount, equals(2));

        // 取消分组
        manager.cancelGroup('cancel_group');

        // 验证已移除
        expect(manager.hasTimer('cancel_group_1'), isFalse);
        expect(manager.hasTimer('cancel_group_2'), isFalse);
        expect(manager.timerCount, equals(0));
      });

      test('cancelAll 应移除所有定时器', () async {
        for (var i = 0; i < 5; i++) {
          manager.register(
            id: 'cancel_all_$i',
            duration: const Duration(milliseconds: 100),
            callback: () {},
          );
        }

        expect(manager.timerCount, equals(5));

        // 取消所有
        manager.cancelAll();

        expect(manager.timerCount, equals(0));
        expect(manager.allTimerIds, isEmpty);
      });

      test('重复注册同 ID 应先取消旧定时器', () async {
        var oldCount = 0;
        var newCount = 0;

        manager.register(
          id: 'duplicate_test',
          duration: const Duration(milliseconds: 50),
          callback: () => oldCount++,
        );

        // 等待一些执行
        await Future.delayed(const Duration(milliseconds: 120));
        final oldCountAtReplace = oldCount;

        // 重新注册
        manager.register(
          id: 'duplicate_test',
          duration: const Duration(milliseconds: 50),
          callback: () => newCount++,
        );

        // 等待更多执行
        await Future.delayed(const Duration(milliseconds: 120));

        // 旧回调不应再执行
        expect(oldCount, equals(oldCountAtReplace));

        // 新回调应执行
        expect(newCount, greaterThan(0));
      });
    });

    // 基本功能测试
    group('基本功能', () {
      test('注册定时器应正确设置属性', () {
        manager.register(
          id: 'basic_test',
          duration: const Duration(seconds: 1),
          callback: () {},
          group: 'basic_group',
          startImmediately: false,
        );

        final timer = manager.getTimer('basic_test');
        expect(timer, isNotNull);
        expect(timer!.id, equals('basic_test'));
        expect(timer.duration, equals(const Duration(seconds: 1)));
        expect(timer.group, equals('basic_group'));
        expect(timer.state, equals(TimerState.cancelled)); // 未启动
      });

      test('executeOnStart 应立即执行一次', () async {
        var executed = false;

        manager.register(
          id: 'execute_on_start_test',
          duration: const Duration(seconds: 10), // 长间隔
          callback: () => executed = true,
          executeOnStart: true,
        );

        // 应该立即执行
        expect(executed, isTrue);
      });

      test('getStatistics 应返回正确统计', () {
        manager.register(
          id: 'stats_1',
          duration: const Duration(seconds: 1),
          callback: () {},
          group: 'stats_group',
        );

        manager.register(
          id: 'stats_2',
          duration: const Duration(seconds: 1),
          callback: () {},
          group: 'stats_group',
        );

        manager.register(
          id: 'stats_3',
          duration: const Duration(seconds: 1),
          callback: () {},
        );

        manager.pause('stats_1');

        final stats = manager.getStatistics();
        expect(stats['total'], equals(3));
        expect(stats['active'], equals(2));
        expect(stats['paused'], equals(1));
        expect((stats['groups'] as Map)['stats_group'], equals(2));
      });
    });
  });
}
