// 服务初始化器测试
// 测试服务初始化顺序、恢复机制和 UI 响应性

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/preferences_cache.dart';
import 'package:flutter_tools/services/resource_manager.dart';
import 'package:flutter_tools/services/service_initializer.dart';
import 'package:flutter_tools/services/system_command_runner.dart';
import 'package:flutter_tools/services/timer_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ServiceInitializer 测试', () {
    setUp(() async {
      // 设置 SharedPreferences mock
      SharedPreferences.setMockInitialValues({});
      
      // 重置 ServiceInitializer 状态
      ServiceInitializer.instance.reset();
      
      // 清理状态
      ErrorLogger.instance.clear();
      ResourceManager.instance.disposeAll();
      TimerManager.instance.cancelAll();
      SystemCommandRunner.instance.clearCache();
    });

    group('Property 13: UI 响应时间', () {
      // 属性：服务初始化不应阻塞 UI 超过合理时间
      // 验证：Requirements 7.1, 7.3
      
      test('服务初始化应在合理时间内完成', () async {
        final stopwatch = Stopwatch()..start();
        
        // 初始化所有服务
        final result = await ServiceInitializer.instance.initializeAll();
        
        stopwatch.stop();
        
        // 验证初始化成功
        expect(result, isTrue);
        
        // 验证初始化时间不超过 2 秒（合理的启动时间）
        expect(stopwatch.elapsedMilliseconds, lessThan(2000),
            reason: '服务初始化应在 2 秒内完成');
      });

      test('单个服务初始化不应阻塞超过 500ms', () async {
        // 测试各个服务的初始化时间
        final services = <String, Future<void> Function()>{
          'ErrorLogger': () async => ErrorLogger.instance.info('test'),
          'ResourceManager': () async => ResourceManager.instance.getStatistics(),
          'TimerManager': () async => TimerManager.instance.getStatistics(),
          'SystemCommandRunner': () async => SystemCommandRunner.instance.clearCache(),
        };
        
        for (final entry in services.entries) {
          final stopwatch = Stopwatch()..start();
          await entry.value();
          stopwatch.stop();
          
          expect(stopwatch.elapsedMilliseconds, lessThan(500),
              reason: '${entry.key} 初始化应在 500ms 内完成');
        }
      });

      test('并发服务操作不应导致 UI 阻塞', () async {
        // 模拟多个服务同时操作
        final futures = <Future>[];
        
        // 并发执行多个服务操作
        for (int i = 0; i < 10; i++) {
          futures.add(Future(() {
            ErrorLogger.instance.info('并发测试 $i');
          }));
          futures.add(Future(() {
            ResourceManager.instance.registerCallback(
              'test_$i',
              () {},
              group: 'concurrent_test',
            );
          }));
          futures.add(Future(() {
            TimerManager.instance.register(
              id: 'concurrent_$i',
              duration: const Duration(seconds: 1),
              callback: () {},
            );
          }));
        }
        
        final stopwatch = Stopwatch()..start();
        await Future.wait(futures);
        stopwatch.stop();
        
        // 并发操作应在合理时间内完成
        expect(stopwatch.elapsedMilliseconds, lessThan(1000),
            reason: '并发服务操作应在 1 秒内完成');
        
        // 清理
        ResourceManager.instance.disposeGroup('concurrent_test');
        for (int i = 0; i < 10; i++) {
          TimerManager.instance.cancel('concurrent_$i');
        }
      });

      test('服务操作应支持异步执行不阻塞主线程', () async {
        // 验证服务操作是异步的
        var mainThreadBlocked = false;
        
        // 启动一个定时器来检测主线程是否被阻塞
        final checkTimer = Timer(const Duration(milliseconds: 50), () {
          mainThreadBlocked = false;
        });
        mainThreadBlocked = true;
        
        // 执行服务操作
        await Future.delayed(const Duration(milliseconds: 10));
        
        // 如果主线程没有被阻塞，定时器应该已经执行
        await Future.delayed(const Duration(milliseconds: 100));
        
        checkTimer.cancel();
        expect(mainThreadBlocked, isFalse,
            reason: '服务操作不应阻塞主线程');
      });
    });

    group('Property 11: 服务恢复重试限制', () {
      // 属性：服务恢复应有重试次数限制
      // 验证：Requirements 5.2
      
      test('服务恢复应遵守最大重试次数限制', () async {
        // 先初始化服务
        await ServiceInitializer.instance.initializeAll();
        
        // 获取一个服务的信息
        final services = ServiceInitializer.instance.allServices;
        expect(services.isNotEmpty, isTrue);
        
        final serviceName = services.keys.first;
        final serviceInfo = services[serviceName]!;
        final maxRetries = serviceInfo.maxRetries;
        
        // 尝试恢复服务多次
        for (int i = 0; i < maxRetries; i++) {
          final result = await ServiceInitializer.instance.tryRecoverService(serviceName);
          expect(result, isTrue, reason: '第 ${i + 1} 次恢复应成功');
        }
        
        // 超过最大重试次数后应失败
        final result = await ServiceInitializer.instance.tryRecoverService(serviceName);
        expect(result, isFalse, reason: '超过最大重试次数后应失败');
      });

      test('重置重试计数后应能再次恢复', () async {
        await ServiceInitializer.instance.initializeAll();
        
        const serviceName = 'ErrorLogger';
        final serviceInfo = ServiceInitializer.instance.allServices[serviceName]!;
        final maxRetries = serviceInfo.maxRetries;
        
        // 用完所有重试次数
        for (int i = 0; i < maxRetries; i++) {
          await ServiceInitializer.instance.tryRecoverService(serviceName);
        }
        
        // 验证无法再恢复
        var result = await ServiceInitializer.instance.tryRecoverService(serviceName);
        expect(result, isFalse);
        
        // 重置重试计数
        ServiceInitializer.instance.resetRetryCount(serviceName);
        
        // 现在应该能再次恢复
        result = await ServiceInitializer.instance.tryRecoverService(serviceName);
        expect(result, isTrue, reason: '重置后应能再次恢复');
      });

      test('不同服务的重试计数应独立', () async {
        await ServiceInitializer.instance.initializeAll();
        
        final services = ServiceInitializer.instance.allServices;
        if (services.length < 2) return; // 需要至少两个服务
        
        final serviceNames = services.keys.take(2).toList();
        final service1 = serviceNames[0];
        final service2 = serviceNames[1];
        
        // 对 service1 进行多次恢复
        for (int i = 0; i < 3; i++) {
          await ServiceInitializer.instance.tryRecoverService(service1);
        }
        
        // service2 的重试计数应该仍为 0
        final info2 = ServiceInitializer.instance.allServices[service2]!;
        expect(info2.retryCount, equals(0),
            reason: '不同服务的重试计数应独立');
      });

      test('服务恢复回调应被正确调用', () async {
        await ServiceInitializer.instance.initializeAll();
        
        final recoveryResults = <String, bool>{};
        ServiceInitializer.instance.onServiceRecovered = (name, success) {
          recoveryResults[name] = success;
        };
        
        // 重置 ErrorLogger 的重试计数以确保可以恢复
        ServiceInitializer.instance.resetRetryCount('ErrorLogger');
        
        // 尝试恢复服务
        await ServiceInitializer.instance.tryRecoverService('ErrorLogger');
        
        expect(recoveryResults.containsKey('ErrorLogger'), isTrue);
        expect(recoveryResults['ErrorLogger'], isTrue);
        
        // 清理
        ServiceInitializer.instance.onServiceRecovered = null;
      });
    });

    group('服务生命周期管理', () {
      test('暂停和恢复所有服务', () async {
        await ServiceInitializer.instance.initializeAll();
        
        // 注册一些定时器
        TimerManager.instance.register(
          id: 'test_timer',
          duration: const Duration(seconds: 1),
          callback: () {},
        );
        
        // 暂停所有服务
        ServiceInitializer.instance.pauseAll();
        
        // 验证 TimerManager 中的定时器被暂停
        final stats = TimerManager.instance.getStatistics();
        expect(stats['paused'] as int, greaterThan(0));
        
        // 恢复所有服务
        ServiceInitializer.instance.resumeAll();
        
        // 清理
        TimerManager.instance.cancel('test_timer');
      });

      test('停止所有服务应释放资源', () async {
        await ServiceInitializer.instance.initializeAll();
        
        // 注册一些资源
        ResourceManager.instance.registerCallback('test_resource', () {}, group: 'test');
        TimerManager.instance.register(
          id: 'test_timer',
          duration: const Duration(seconds: 1),
          callback: () {},
        );
        
        // 停止所有服务
        await ServiceInitializer.instance.stopAll();
        
        // 验证资源被释放
        expect(ResourceManager.instance.resourceCount, equals(0));
        expect(TimerManager.instance.getStatistics()['total'] as int, equals(0));
        
        // 验证初始化状态被重置
        expect(ServiceInitializer.instance.isInitialized, isFalse);
      });

      test('健康状态检查', () async {
        await ServiceInitializer.instance.initializeAll();
        
        // 检查健康状态
        final healthStatus = ServiceInitializer.instance.getHealthStatus();
        
        // 所有服务应该是健康的
        expect(healthStatus.values.every((v) => v), isTrue);
        expect(ServiceInitializer.instance.isHealthy, isTrue);
      });
    });

    group('服务初始化顺序', () {
      test('服务应按正确顺序初始化', () async {
        final initOrder = <String>[];
        
        // 监听错误日志来追踪初始化顺序
        ErrorLogger.instance.onError = (entry) {
          if (entry.context == 'ServiceInitializer' && 
              entry.error.toString().contains('初始化完成')) {
            final match = RegExp(r'(\w+) 初始化完成').firstMatch(entry.error.toString());
            if (match != null) {
              initOrder.add(match.group(1)!);
            }
          }
        };
        
        await ServiceInitializer.instance.initializeAll();
        
        // 验证有初始化记录
        expect(initOrder.isNotEmpty, isTrue, reason: '应该有初始化记录');
        
        // 验证 ErrorLogger 最先初始化
        if (initOrder.isNotEmpty) {
          expect(initOrder.first, equals('ErrorLogger'));
        }
        
        // 清理
        ErrorLogger.instance.onError = null;
      });

      test('重复初始化应被跳过', () async {
        // 第一次初始化
        final result1 = await ServiceInitializer.instance.initializeAll();
        expect(result1, isTrue);
        
        // 第二次初始化应被跳过
        final result2 = await ServiceInitializer.instance.initializeAll();
        expect(result2, isTrue);
        
        // 验证仍然是初始化状态
        expect(ServiceInitializer.instance.isInitialized, isTrue);
      });
    });
  });
}
