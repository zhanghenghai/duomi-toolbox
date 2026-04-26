import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tools/models/app_lock_info.dart';
import 'package:url_launcher/url_launcher.dart';

/// 应用锁定提示对话框
class AppLockDialog extends StatelessWidget {
  final AppLockInfo lockInfo;

  const AppLockDialog({
    super.key,
    required this.lockInfo,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.lock,
            color: Colors.red,
            size: 28,
          ),
          const SizedBox(width: 12),
          const Text('应用已停用'),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 停用原因
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.red.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      lockInfo.reason,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            // 详细说明
            Text(
              lockInfo.message,
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
              ),
            ),
            if (lockInfo.contactUrl != null) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              // 联系方式提示
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Colors.blue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '如有疑问,请点击"了解详情"联系我们',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (lockInfo.contactUrl != null)
          TextButton.icon(
            onPressed: () => _onContactUs(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('了解详情'),
          ),
        FilledButton.icon(
          onPressed: () => _onExit(context),
          icon: const Icon(Icons.exit_to_app),
          label: const Text('退出应用'),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.red,
          ),
        ),
      ],
    );
  }

  /// 联系我们
  Future<void> _onContactUs(BuildContext context) async {
    if (lockInfo.contactUrl == null) return;

    try {
      final uri = Uri.parse(lockInfo.contactUrl!);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('[AppLockDialog] 打开联系页面失败: $e');
    }

    // 打开联系页面后也退出应用
    if (context.mounted) {
      _onExit(context);
    }
  }

  /// 退出应用
  void _onExit(BuildContext context) {
    debugPrint('[AppLockDialog] 用户选择退出应用');
    exit(0);
  }
}

/// 显示应用锁定对话框
Future<void> showAppLockDialog(BuildContext context, AppLockInfo lockInfo) async {
  await showDialog(
    context: context,
    barrierDismissible: false, // 不允许点击外部关闭
    builder: (context) => PopScope(
      canPop: false, // 不允许返回键关闭
      child: AppLockDialog(lockInfo: lockInfo),
    ),
  );
}
