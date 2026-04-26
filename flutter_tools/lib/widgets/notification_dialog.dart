import 'package:flutter/material.dart';
import 'package:flutter_tools/models/notification_info.dart';
import 'package:flutter_tools/services/notification_service.dart';
import 'package:intl/intl.dart';

/// 通知弹窗
class NotificationDialog extends StatelessWidget {
  final NotificationInfo notification;
  final VoidCallback? onNextNotification;

  const NotificationDialog({
    super.key,
    required this.notification,
    this.onNextNotification,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.notifications_active,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              notification.title,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 发布时间
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 14,
                  color: Colors.grey[600],
                ),
                const SizedBox(width: 4),
                Text(
                  dateFormat.format(notification.publishTime),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            // 通知内容
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: SingleChildScrollView(
                child: Text(
                  notification.content,
                  style: const TextStyle(fontSize: 14, height: 1.6),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => _onClose(context),
          icon: const Icon(Icons.check),
          label: const Text('我知道了'),
        ),
      ],
    );
  }

  /// 关闭通知
  Future<void> _onClose(BuildContext context) async {
    // 标记为已读
    await NotificationService.instance.markAsRead(notification.id);
    
    if (!context.mounted) return;
    Navigator.of(context).pop();

    // 如果有下一条通知，触发回调
    if (onNextNotification != null) {
      onNextNotification!();
    }
  }
}

/// 显示通知对话框
/// 如果有多条通知，会依次显示
Future<void> showNotifications(
  BuildContext context,
  List<NotificationInfo> notifications,
) async {
  if (notifications.isEmpty) return;

  // 显示第一条通知
  await _showSingleNotification(context, notifications, 0);
}

/// 显示单条通知
Future<void> _showSingleNotification(
  BuildContext context,
  List<NotificationInfo> notifications,
  int index,
) async {
  if (index >= notifications.length) return;
  if (!context.mounted) return;

  final notification = notifications[index];
  
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => NotificationDialog(
      notification: notification,
      onNextNotification: () {
        // 显示下一条通知
        if (index + 1 < notifications.length) {
          _showSingleNotification(context, notifications, index + 1);
        }
      },
    ),
  );
}
