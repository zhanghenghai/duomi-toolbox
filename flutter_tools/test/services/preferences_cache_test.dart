// PreferencesCache 属性测试
// 验证偏好设置缓存的正确性属性


import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tools/services/preferences_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PreferencesCache', () {
    late PreferencesCache cache;

    setUp(() async {
      // 设置 SharedPreferences 的模拟值
      SharedPreferences.setMockInitialValues({});
      cache = PreferencesCache.instance;
      cache.clearCache();
      await cache.init();
    });

    tearDown(() async {
      await cache.clearAll();
      cache.dispose();
    });

    // Property 6: SharedPreferences 缓存一致性
    // *For any* key-value pair, after a successful write, subsequent reads
    // SHALL return the written value from cache without accessing disk.
    // **Validates: Requirements 3.1, 3.2**
    group('Property 6: SharedPreferences 缓存一致性', () {
      test('写入后立即读取应返回缓存值', () async {
        const key = 'cache_consistency_test';
        const value = 'test_value';

        // 写入
        await cache.setString(key, value);

        // 立即读取（应该从缓存返回，不等待磁盘写入）
        final result = cache.getString(key);
        expect(result, equals(value));
      });

      test('多次写入同一键应返回最新值', () async {
        const key = 'multi_write_test';

        await cache.setString(key, 'value1');
        expect(cache.getString(key), equals('value1'));

        await cache.setString(key, 'value2');
        expect(cache.getString(key), equals('value2'));

        await cache.setString(key, 'value3');
        expect(cache.getString(key), equals('value3'));
      });

      test('不同类型的值应正确缓存', () async {
        await cache.setString('str_key', 'string_value');
        await cache.setInt('int_key', 42);
        await cache.setDouble('double_key', 3.14);
        await cache.setBool('bool_key', true);
        await cache.setStringList('list_key', ['a', 'b', 'c']);

        expect(cache.getString('str_key'), equals('string_value'));
        expect(cache.getInt('int_key'), equals(42));
        expect(cache.getDouble('double_key'), equals(3.14));
        expect(cache.getBool('bool_key'), equals(true));
        expect(cache.getStringList('list_key'), equals(['a', 'b', 'c']));
      });

      test('JSON 对象应正确序列化和反序列化', () async {
        const key = 'json_test';
        final value = {'name': 'test', 'count': 123, 'active': true};

        await cache.setJson(key, value);
        final result = cache.getJson(key);

        expect(result, isNotNull);
        expect(result!['name'], equals('test'));
        expect(result['count'], equals(123));
        expect(result['active'], equals(true));
      });

      test('删除键后读取应返回 null', () async {
        const key = 'remove_test';

        await cache.setString(key, 'value');
        expect(cache.getString(key), equals('value'));

        await cache.remove(key);
        expect(cache.getString(key), isNull);
        expect(cache.containsKey(key), isFalse);
      });

      test('默认值应在键不存在时返回', () {
        expect(cache.getString('nonexistent', defaultValue: 'default'),
            equals('default'));
        expect(cache.getInt('nonexistent', defaultValue: 100), equals(100));
        expect(cache.getBool('nonexistent', defaultValue: false), equals(false));
      });
    });

    // Property 7: 批量写入合并
    // *For any* sequence of writes to SharedPreferences within 500ms,
    // the writes SHALL be batched into a single disk operation.
    // **Validates: Requirements 3.4**
    group('Property 7: 批量写入合并', () {
      test('快速连续写入应被批量处理', () async {
        final initialWriteCount = cache.writeOperationCount;

        // 快速连续写入多个值
        for (var i = 0; i < 10; i++) {
          await cache.setString('batch_key_$i', 'value_$i');
        }

        // 此时应该还没有执行磁盘写入（在批量延迟内）
        expect(cache.hasPendingWrites, isTrue);

        // 等待批量写入完成
        await cache.flush();

        // 应该只执行了一次写入操作
        expect(cache.writeOperationCount, equals(initialWriteCount + 1));
      });

      test('flush 应立即执行所有待写入', () async {
        await cache.setString('flush_test_1', 'value1');
        await cache.setString('flush_test_2', 'value2');

        expect(cache.hasPendingWrites, isTrue);

        await cache.flush();

        expect(cache.hasPendingWrites, isFalse);
      });

      test('超过批量延迟后应自动写入', () async {
        final initialWriteCount = cache.writeOperationCount;

        await cache.setString('auto_batch_test', 'value');

        // 等待超过批量延迟时间
        await Future.delayed(const Duration(milliseconds: 600));

        // 应该已经自动执行了写入
        expect(cache.writeOperationCount, greaterThan(initialWriteCount));
        expect(cache.hasPendingWrites, isFalse);
      });

      test('同一键的多次写入应只保留最后一个值', () async {
        const key = 'overwrite_test';

        // 快速连续写入同一键
        for (var i = 0; i < 5; i++) {
          await cache.setString(key, 'value_$i');
        }

        // 缓存应该是最后一个值
        expect(cache.getString(key), equals('value_4'));

        // 刷新后持久化的也应该是最后一个值
        await cache.flush();

        // 重新加载验证
        await cache.reload();
        expect(cache.getString(key), equals('value_4'));
      });
    });

    // 基本功能测试
    group('基本功能', () {
      test('init 应加载现有数据到缓存', () async {
        // 设置初始数据
        SharedPreferences.setMockInitialValues({
          'existing_key': 'existing_value',
          'existing_int': 42,
        });

        // 重新初始化
        cache.clearCache();
        await cache.reload();

        expect(cache.getString('existing_key'), equals('existing_value'));
        expect(cache.getInt('existing_int'), equals(42));
      });

      test('keys 应返回所有缓存的键', () async {
        await cache.setString('key1', 'value1');
        await cache.setString('key2', 'value2');
        await cache.setInt('key3', 123);

        final keys = cache.keys;
        expect(keys, contains('key1'));
        expect(keys, contains('key2'));
        expect(keys, contains('key3'));
      });

      test('clearCache 应清除内存缓存但不影响持久化', () async {
        await cache.setString('clear_test', 'value');
        await cache.flush();

        cache.clearCache();
        expect(cache.containsKey('clear_test'), isFalse);

        // 重新加载应该能恢复数据
        await cache.reload();
        expect(cache.getString('clear_test'), equals('value'));
      });

      test('clearAll 应清除所有数据', () async {
        await cache.setString('clear_all_test', 'value');
        await cache.flush();

        await cache.clearAll();

        expect(cache.containsKey('clear_all_test'), isFalse);

        // 重新加载也不应该有数据
        await cache.reload();
        expect(cache.getString('clear_all_test'), isNull);
      });
    });
  });
}
