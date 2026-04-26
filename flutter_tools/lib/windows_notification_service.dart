import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:windows_notification/notification_message.dart';
import 'package:windows_notification/windows_notification.dart';

class WindowsNotificationService {
  WindowsNotificationService._internal();
  static final WindowsNotificationService instance =
      WindowsNotificationService._internal();

  final WindowsNotification _plugin = WindowsNotification(
    applicationId: 'FlutterTools',
  );

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || !Platform.isWindows) return;
    try {
      _initialized = true;
      debugPrint('WindowsNotification initialized');
    } catch (e) {
      debugPrint('WindowsNotification init error: $e');
    }
  }

  Future<void> showAlarmNotification(String title, String message) async {
    if (!_initialized || !Platform.isWindows) return;
    try {
      final notification = NotificationMessage.fromPluginTemplate(
        'alarm',
        title,
        message,
      );

      await _plugin.showNotificationPluginTemplate(notification);
      debugPrint('WindowsNotification toast sent: $title - $message');
    } catch (e) {
      debugPrint('WindowsNotification show error: $e');
    }
  }

  Future<void> showNotification({required String title, required String body}) async {
    if (!_initialized || !Platform.isWindows) return;
    try {
      final notification = NotificationMessage.fromPluginTemplate(
        'pomodoro',
        title,
        body,
      );

      await _plugin.showNotificationPluginTemplate(notification);
      debugPrint('WindowsNotification toast sent: $title - $body');
    } catch (e) {
      debugPrint('WindowsNotification show error: $e');
    }
  }
}
