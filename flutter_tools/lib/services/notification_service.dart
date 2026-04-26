import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/models/notification_info.dart';
import 'package:flutter_tools/services/app_config.dart';

/// 通知服务
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  // 通知 API 地址，通过 --dart-define=DUOMI_NOTIFICATION_URL 注入
  static const String _notificationApiUrl = AppConfig.notificationUrl;

  // 已读通知 ID 列表的存储 key
  static const String _readNotificationsKey = 'read_notifications';

  /// 获取未读通知列表
  Future<List<NotificationInfo>> getUnreadNotifications() async {
    try {
      if (_notificationApiUrl.trim().isEmpty) {
        debugPrint('[NotificationService] 通知接口未配置，跳过检查');
        return [];
      }

      debugPrint('[NotificationService] ========== 获取通知列表 ==========');
      debugPrint('[NotificationService] 请求地址: $_notificationApiUrl');

      // 获取已读通知 ID 列表
      final readIds = await _getReadNotificationIds();
      debugPrint('[NotificationService] 已读通知 ID: $readIds');

      // 发送 GET 请求获取通知列表
      final response = await http
          .get(
            Uri.parse(_notificationApiUrl),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[NotificationService] 响应状态码: ${response.statusCode}');
      debugPrint('[NotificationService] 响应内容: ${response.body}');

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;

        if (jsonData['code'] == 200) {
          final notificationsJson = jsonData['data'] as List<dynamic>;
          final allNotifications = notificationsJson
              .map((json) =>
                  NotificationInfo.fromJson(json as Map<String, dynamic>))
              .toList();

          debugPrint('[NotificationService] 总通知数: ${allNotifications.length}');

          // 过滤条件：1. enabled 为 true  2. 未读
          final unreadNotifications = allNotifications
              .where((notification) =>
                  notification.enabled && // 必须启用
                  !readIds.contains(notification.id)) // 必须未读
              .toList();

          debugPrint(
              '[NotificationService] 启用的通知数: ${allNotifications.where((n) => n.enabled).length}');
          debugPrint(
              '[NotificationService] 未读通知数: ${unreadNotifications.length}');

          if (unreadNotifications.isNotEmpty) {
            debugPrint('[NotificationService] 未读通知列表:');
            for (var notification in unreadNotifications) {
              debugPrint(
                  '[NotificationService]   - ID: ${notification.id}, 标题: ${notification.title}, 启用: ${notification.enabled}');
            }
          }

          return unreadNotifications;
        } else {
          debugPrint(
              '[NotificationService] 响应 code 不是 200: ${jsonData['code']}');
        }
      } else {
        debugPrint('[NotificationService] HTTP 状态码错误: ${response.statusCode}');
      }

      return [];
    } catch (e, stackTrace) {
      debugPrint('[NotificationService] 获取通知失败: $e');
      debugPrint('[NotificationService] 堆栈跟踪: $stackTrace');
      return [];
    }
  }

  /// 标记通知为已读
  Future<void> markAsRead(String notificationId) async {
    try {
      debugPrint('[NotificationService] 标记通知为已读: $notificationId');

      final prefs = await SharedPreferences.getInstance();
      final readIds = await _getReadNotificationIds();

      if (!readIds.contains(notificationId)) {
        readIds.add(notificationId);
        await prefs.setStringList(_readNotificationsKey, readIds);
        debugPrint('[NotificationService] 已读通知列表已更新: $readIds');
      } else {
        debugPrint('[NotificationService] 通知已经标记为已读');
      }
    } catch (e, stackTrace) {
      debugPrint('[NotificationService] 标记已读失败: $e');
      debugPrint('[NotificationService] 堆栈跟踪: $stackTrace');
    }
  }

  /// 获取已读通知 ID 列表
  Future<List<String>> _getReadNotificationIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_readNotificationsKey) ?? [];
    } catch (e) {
      debugPrint('[NotificationService] 获取已读列表失败: $e');
      return [];
    }
  }

  /// 清除所有已读记录（用于测试）
  Future<void> clearReadNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_readNotificationsKey);
      debugPrint('[NotificationService] 已清除所有已读记录');
    } catch (e) {
      debugPrint('[NotificationService] 清除已读记录失败: $e');
    }
  }
}
