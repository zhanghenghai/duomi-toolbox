// ResourceManager 属性测试
// 验证资源管理器的核心功能：资源注册、释放、分组管理

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/resource_manager.dart';

void main() {
  group('ResourceManager 属性测试', () {
    late ResourceManager manager;

    setUp(() {
      // 每个测试使用新实例，避免状态污染
      manager = ResourceManager.instance;
      manager.disposeAll();
    });

    tearDown(() {
      manager.disposeAll();
    });

    group('Property 12: 资源释放完整性', () {
      test('注册的资源在 dispose 后应被正确释放', () {
        // Arrange
        var disposed = false;
        manager.registerCallback(
          'test-resource',
          () => disposed = true,
        );

        // Act
        manager.dispose('test-resource');

        // Assert
        expect(disposed, isTrue, reason: '资源释放回调应被调用');
        expect(manager.hasResource('test-resource'), isFalse,
            reason: '资源应从管理器中移除');
      });

      test('Timer 资源在 dispose 后应被取消', () {
        // Arrange
        var callCount = 0;
        final timer = Timer.periodic(
          const Duration(milliseconds: 10),
          (_) => callCount++,
        );
        manager.registerTimer('test-timer', timer);

        // Act
        manager.dispose('test-timer');

        // Assert
        expect(timer.isActive, isFalse, reason: 'Timer 应被取消');
        expect(manager.hasResource('test-timer'), isFalse);
      });

      test('StreamSubscription 资源在 dispose 后应被取消', () async {
        // Arrange
        final controller = StreamController<int>();
        var receivedCount = 0;
        final subscription = controller.stream.listen((_) => receivedCount++);
        manager.registerStream('test-stream', subscription);

        // Act
        manager.dispose('test-stream');
        controller.add(1); // 发送数据，不应被接收
        await Future.delayed(const Duration(milliseconds: 10));

        // Assert
        expect(receivedCount, equals(0), reason: 'StreamSubscription 应被取消');
        expect(manager.hasResource('test-stream'), isFalse);

        // Cleanup
        await controller.close();
      });

      test('disposeGroup 应释放分组内所有资源', () {
        // Arrange
        var disposed1 = false;
        var disposed2 = false;
        var disposed3 = false;

        manager.registerCallback('res-1', () => disposed1 = true, group: 'group-a');
        manager.registerCallback('res-2', () => disposed2 = true, group: 'group-a');
        manager.registerCallback('res-3', () => disposed3 = true, group: 'group-b');

        // Act
        manager.disposeGroup('group-a');

        // Assert
        expect(disposed1, isTrue, reason: '分组 A 资源 1 应被释放');
        expect(disposed2, isTrue, reason: '分组 A 资源 2 应被释放');
        expect(disposed3, isFalse, reason: '分组 B 资源不应被释放');
        expect(manager.hasResource('res-1'), isFalse);
        expect(manager.hasResource('res-2'), isFalse);
        expect(manager.hasResource('res-3'), isTrue);
      });

      test('disposeAll 应释放所有资源', () {
        // Arrange
        var disposedCount = 0;
        for (var i = 0; i < 5; i++) {
          manager.registerCallback('res-$i', () => disposedCount++);
        }

        // Act
        manager.disposeAll();

        // Assert
        expect(disposedCount, equals(5), reason: '所有资源应被释放');
        expect(manager.resourceCount, equals(0), reason: '资源计数应为 0');
      });

      test('重复注册同 ID 资源应先释放旧资源', () {
        // Arrange
        var oldDisposed = false;
        var newDisposed = false;

        manager.registerCallback('same-id', () => oldDisposed = true);

        // Act
        manager.registerCallback('same-id', () => newDisposed = true);

        // Assert
        expect(oldDisposed, isTrue, reason: '旧资源应被释放');
        expect(newDisposed, isFalse, reason: '新资源不应被释放');
        expect(manager.resourceCount, equals(1), reason: '应只有一个资源');
      });
    });

    group('资源统计和监控', () {
      test('getStatistics 应返回正确的统计信息', () {
        // Arrange
        manager.registerCallback('res-1', () {}, group: 'group-a');
        manager.registerCallback('res-2', () {}, group: 'group-a');
        manager.registerCallback('res-3', () {}, group: 'group-b');
        final timer = Timer(const Duration(hours: 1), () {});
        manager.registerTimer('timer-1', timer, group: 'group-b');

        // Act
        final stats = manager.getStatistics();

        // Assert
        expect(stats.totalCount, equals(4));
        expect(stats.groupCounts['group-a'], equals(2));
        expect(stats.groupCounts['group-b'], equals(2));
        expect(stats.typeCounts.containsKey('ResourceWrapper'), isTrue);
        expect(stats.typeCounts.containsKey('TimerResource'), isTrue);
      });

      test('estimatedMemoryUsage 应返回合理的估算值', () {
        // Arrange
        manager.registerCallback('res-1', () {});
        final timer = Timer(const Duration(hours: 1), () {});
        manager.registerTimer('timer-1', timer);

        // Act
        final memoryUsage = manager.estimatedMemoryUsage;

        // Assert
        // 基础 100 字节 * 2 + Timer 额外 50 字节 = 250 字节
        expect(memoryUsage, greaterThanOrEqualTo(200));
      });
    });

    group('边界条件测试', () {
      test('释放不存在的资源不应抛出异常', () {
        // Act & Assert
        expect(() => manager.dispose('non-existent'), returnsNormally);
      });

      test('释放空分组不应抛出异常', () {
        // Act & Assert
        expect(() => manager.disposeGroup('non-existent-group'), returnsNormally);
      });

      test('资源释放回调抛出异常不应影响管理器', () {
        // Arrange
        manager.registerCallback('error-resource', () {
          throw Exception('测试异常');
        });

        // Act & Assert
        expect(() => manager.dispose('error-resource'), returnsNormally);
        expect(manager.hasResource('error-resource'), isFalse);
      });

      test('多次释放同一资源应安全处理', () {
        // Arrange
        var disposeCount = 0;
        manager.registerCallback('multi-dispose', () => disposeCount++);

        // Act
        manager.dispose('multi-dispose');
        manager.dispose('multi-dispose'); // 第二次释放

        // Assert
        expect(disposeCount, equals(1), reason: '释放回调只应调用一次');
      });
    });

    group('分组管理测试', () {
      test('getGroupResourceIds 应返回正确的资源列表', () {
        // Arrange
        manager.registerCallback('res-1', () {}, group: 'test-group');
        manager.registerCallback('res-2', () {}, group: 'test-group');
        manager.registerCallback('res-3', () {}, group: 'other-group');

        // Act
        final ids = manager.getGroupResourceIds('test-group');

        // Assert
        expect(ids.length, equals(2));
        expect(ids.contains('res-1'), isTrue);
        expect(ids.contains('res-2'), isTrue);
      });

      test('allGroups 应返回所有分组名称', () {
        // Arrange
        manager.registerCallback('res-1', () {}, group: 'group-a');
        manager.registerCallback('res-2', () {}, group: 'group-b');
        manager.registerCallback('res-3', () {}); // 无分组

        // Act
        final groups = manager.allGroups;

        // Assert
        expect(groups.length, equals(2));
        expect(groups.contains('group-a'), isTrue);
        expect(groups.contains('group-b'), isTrue);
      });
    });
  });
}
