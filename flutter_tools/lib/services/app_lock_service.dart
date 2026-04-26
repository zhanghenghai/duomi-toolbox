import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tools/models/app_lock_info.dart';
import 'package:flutter_tools/services/app_config.dart';

/// 应用锁定检查服务
/// 用于检查应用是否被后端停用
class AppLockService {
  static final AppLockService instance = AppLockService._();
  AppLockService._();

  // 应用状态检查 API 地址，通过 --dart-define=DUOMI_APP_STATUS_URL 注入
  static const String _appStatusApiUrl = AppConfig.appStatusUrl;

  /// 检查应用是否被锁定
  /// 返回 null 表示网络错误或无法连接,应允许正常使用
  /// 返回 AppLockInfo 表示成功获取状态
  Future<AppLockInfo?> checkAppLock() async {
    try {
      if (_appStatusApiUrl.trim().isEmpty) {
        debugPrint('[AppLockService] 应用状态接口未配置，允许正常使用');
        return null;
      }

      debugPrint('[AppLockService] ========== 检查应用锁定状态 ==========');
      debugPrint('[AppLockService] 请求地址: $_appStatusApiUrl');

      // 发送 GET 请求,设置较短的超时时间(5秒)
      final response = await http
          .get(
        Uri.parse(_appStatusApiUrl),
      )
          .timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          debugPrint('[AppLockService] 请求超时,允许正常使用');
          throw Exception('请求超时');
        },
      );

      debugPrint('[AppLockService] 响应状态码: ${response.statusCode}');
      debugPrint('[AppLockService] 响应内容: ${response.body}');

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;

        if (jsonData['code'] == 200) {
          final lockInfo = AppLockInfo.fromJson(jsonData);

          if (lockInfo.isLocked) {
            debugPrint('[AppLockService] ⚠️ 应用已被停用');
            debugPrint('[AppLockService] 停用原因: ${lockInfo.reason}');
            debugPrint('[AppLockService] 详细说明: ${lockInfo.message}');
          } else {
            debugPrint('[AppLockService] ✅ 应用状态正常');
          }

          return lockInfo;
        } else {
          debugPrint('[AppLockService] 响应 code 不是 200: ${jsonData['code']}');
          debugPrint('[AppLockService] 无法确认状态,允许正常使用');
        }
      } else {
        debugPrint('[AppLockService] HTTP 状态码错误: ${response.statusCode}');
        debugPrint('[AppLockService] 无法确认状态,允许正常使用');
      }

      return null;
    } catch (e, stackTrace) {
      // 网络错误、超时等情况,允许正常使用
      debugPrint('[AppLockService] 检查失败: $e');
      debugPrint('[AppLockService] 堆栈跟踪: $stackTrace');
      debugPrint('[AppLockService] 网络异常,允许正常使用');
      return null;
    }
  }

  /// 启动时检查应用锁定状态
  /// 返回 true 表示应用被锁定,需要显示提示并退出
  /// 返回 false 表示应用正常或无法确认状态,允许继续使用
  Future<AppLockInfo?> checkAppLockOnStartup() async {
    try {
      debugPrint('[AppLockService] ========== 启动时检查应用锁定状态 ==========');
      final lockInfo = await checkAppLock();

      if (lockInfo != null && lockInfo.isLocked) {
        debugPrint('[AppLockService] 应用已被锁定,需要显示提示');
        return lockInfo;
      } else {
        debugPrint('[AppLockService] 应用状态正常或无法确认,允许继续使用');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('[AppLockService] 启动检查失败: $e');
      debugPrint('[AppLockService] 堆栈跟踪: $stackTrace');
      return null;
    }
  }
}
