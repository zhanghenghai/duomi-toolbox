import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_tools/services/app_config.dart';

/// 百度统计服务
/// 用于统计应用使用情况，包括启动次数、功能使用等
class BaiduAnalyticsService {
  BaiduAnalyticsService._();
  static final BaiduAnalyticsService instance = BaiduAnalyticsService._();

  // 百度统计配置，通过 --dart-define 注入；开源默认关闭远程上报。
  static const String _siteId = AppConfig.baiduAnalyticsSiteId;
  static const String _apiUrl = AppConfig.baiduAnalyticsUrl;
  static const bool _remoteEnabled =
      AppConfig.baiduAnalyticsEnabled && _siteId != '';

  // 本地存储键
  static const String _keyLaunchCount = 'analytics_launch_count';
  static const String _keyFirstLaunchDate = 'analytics_first_launch_date';
  static const String _keyLastLaunchDate = 'analytics_last_launch_date';
  static const String _keyUserId = 'analytics_user_id';

  SharedPreferences? _prefs;
  String? _userId;
  String? _deviceInfo;
  String? _appVersion;

  bool _initialized = false;

  /// 初始化服务
  Future<void> init() async {
    if (_initialized) return;

    try {
      _prefs = await SharedPreferences.getInstance();

      // 获取或生成用户ID（匿名）
      _userId = _prefs?.getString(_keyUserId);
      if (_userId == null || _userId!.isEmpty) {
        _userId = _generateUserId();
        await _prefs?.setString(_keyUserId, _userId!);
      }

      // 获取设备信息
      await _loadDeviceInfo();

      // 获取应用版本
      await _loadAppVersion();

      _initialized = true;
      debugPrint('[BaiduAnalytics] 服务初始化成功');
    } catch (e) {
      debugPrint('[BaiduAnalytics] 初始化失败: $e');
    }
  }

  /// 记录应用启动
  Future<void> trackAppLaunch() async {
    if (!_initialized) {
      await init();
    }

    try {
      // 更新本地统计
      final launchCount = (_prefs?.getInt(_keyLaunchCount) ?? 0) + 1;
      await _prefs?.setInt(_keyLaunchCount, launchCount);

      final now = DateTime.now().toIso8601String();
      await _prefs?.setString(_keyLastLaunchDate, now);

      if (_prefs?.getString(_keyFirstLaunchDate) == null) {
        await _prefs?.setString(_keyFirstLaunchDate, now);
      }

      debugPrint('[BaiduAnalytics] 应用启动次数: $launchCount');

      // 发送统计到百度
      await _sendEvent('app_launch', {
        'launch_count': launchCount.toString(),
      });
    } catch (e) {
      debugPrint('[BaiduAnalytics] 记录启动失败: $e');
    }
  }

  /// 记录页面访问
  Future<void> trackPageView(String pageName) async {
    if (!_initialized) return;

    try {
      await _sendPageView(pageName);
      debugPrint('[BaiduAnalytics] 页面访问: $pageName');
    } catch (e) {
      debugPrint('[BaiduAnalytics] 记录页面访问失败: $e');
    }
  }

  /// 记录功能使用
  Future<void> trackFeatureUse(String featureName,
      {Map<String, String>? params}) async {
    if (!_initialized) return;

    try {
      await _sendEvent('feature_use', {
        'feature': featureName,
        ...?params,
      });
      debugPrint('[BaiduAnalytics] 功能使用: $featureName');
    } catch (e) {
      debugPrint('[BaiduAnalytics] 记录功能使用失败: $e');
    }
  }

  /// 获取本地统计数据
  Map<String, dynamic> getLocalStats() {
    return {
      'launchCount': _prefs?.getInt(_keyLaunchCount) ?? 0,
      'firstLaunchDate': _prefs?.getString(_keyFirstLaunchDate) ?? '',
      'lastLaunchDate': _prefs?.getString(_keyLastLaunchDate) ?? '',
    };
  }

  /// 发送事件到百度统计
  Future<void> _sendEvent(String eventName, Map<String, String> params) async {
    if (!_remoteEnabled) {
      debugPrint('[BaiduAnalytics] 远程统计未配置，跳过事件上报: $eventName');
      return;
    }

    try {
      // 构建标准的百度统计请求参数
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final referer = Uri.encodeComponent('https://app.local/');
      final title = Uri.encodeComponent('多秘工具箱-$eventName');

      final queryParams = {
        'cc': '1', // 是否支持cookie
        'ck': '1', // 是否支持cookie
        'cl': '24-bit', // 颜色深度
        'ds': '1920x1080', // 屏幕分辨率
        'vl': '1080', // 可见区域高度
        'ep': Uri.encodeComponent(jsonEncode({
          'event': eventName,
          ...params,
          'app_version': _appVersion ?? '',
          'device': _deviceInfo ?? '',
        })),
        'et': '4', // 事件类型：4表示自定义事件
        'fl': '-', // Flash版本
        'ja': '1', // 是否支持Java
        'ln': 'zh-cn', // 语言
        'lo': '0', // 是否登录
        'lt': timestamp.toString(), // 页面加载时间
        'rnd': timestamp.toString(), // 随机数
        'si': _siteId, // 站点ID
        'st': '4', // 统计类型
        'su': referer, // 来源URL
        'tt': title, // 页面标题
        'u': 'https://app.local/$eventName', // 当前页面URL
        'v': '1.2.45', // 统计代码版本
        'lv': '1', // 访问类型
        'sn': '1', // 会话序号
        'r': '0', // 是否是新访客
      };

      final uri = Uri.parse(_apiUrl).replace(queryParameters: queryParams);

      debugPrint('[BaiduAnalytics] 发送统计: $eventName');
      debugPrint(
          '[BaiduAnalytics] URL: ${uri.toString().substring(0, uri.toString().length > 200 ? 200 : uri.toString().length)}...');

      // 异步发送，不阻塞主线程
      http.get(uri).timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          debugPrint('[BaiduAnalytics] 请求超时');
          return http.Response('', 408);
        },
      ).then((response) {
        debugPrint('[BaiduAnalytics] 响应状态码: ${response.statusCode}');
        if (response.statusCode == 200 || response.statusCode == 204) {
          debugPrint('[BaiduAnalytics] 事件上报成功: $eventName');
        } else {
          debugPrint('[BaiduAnalytics] 事件上报失败，状态码: ${response.statusCode}');
        }
      }).catchError((e) {
        debugPrint('[BaiduAnalytics] 事件上报失败: $e');
      });
    } catch (e) {
      debugPrint('[BaiduAnalytics] 发送事件异常: $e');
    }
  }

  /// 发送页面访问到百度统计
  Future<void> _sendPageView(String pageName) async {
    if (!_remoteEnabled) {
      debugPrint('[BaiduAnalytics] 远程统计未配置，跳过页面上报: $pageName');
      return;
    }

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final referer = Uri.encodeComponent('https://app.local/');
      final title = Uri.encodeComponent('多秘工具箱-$pageName');

      final queryParams = {
        'cc': '1',
        'ck': '1',
        'cl': '24-bit',
        'ds': '1920x1080',
        'vl': '1080',
        'et': '0', // 页面访问
        'fl': '-',
        'ja': '1',
        'ln': 'zh-cn',
        'lo': '0',
        'lt': timestamp.toString(),
        'rnd': timestamp.toString(),
        'si': _siteId,
        'st': '4',
        'su': referer,
        'tt': title,
        'u': 'https://app.local/$pageName',
        'v': '1.2.45',
        'lv': '1',
        'sn': '1',
        'r': '0',
      };

      final uri = Uri.parse(_apiUrl).replace(queryParameters: queryParams);

      http
          .get(uri)
          .timeout(
            const Duration(seconds: 5),
          )
          .then((response) {
        if (response.statusCode == 200 || response.statusCode == 204) {
          debugPrint('[BaiduAnalytics] 页面访问上报成功: $pageName');
        }
      }).catchError((e) {
        debugPrint('[BaiduAnalytics] 页面访问上报失败: $e');
      });
    } catch (e) {
      debugPrint('[BaiduAnalytics] 发送页面访问异常: $e');
    }
  }

  /// 生成匿名用户ID
  String _generateUserId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = timestamp.toString() + Platform.localHostname;
    final bytes = utf8.encode(random);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// 加载设备信息
  Future<void> _loadDeviceInfo() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isWindows) {
        final info = await deviceInfo.windowsInfo;
        _deviceInfo = 'Windows ${info.productName}';
      }
    } catch (e) {
      _deviceInfo = 'Unknown';
      debugPrint('[BaiduAnalytics] 获取设备信息失败: $e');
    }
  }

  /// 加载应用版本
  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      _appVersion = packageInfo.version;
    } catch (e) {
      _appVersion = '1.0.0';
      debugPrint('[BaiduAnalytics] 获取应用版本失败: $e');
    }
  }
}
