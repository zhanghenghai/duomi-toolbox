/// 应用锁定状态信息模型
class AppLockInfo {
  final bool isEnabled;
  final String reason;
  final String message;
  final String? contactUrl;

  AppLockInfo({
    required this.isEnabled,
    required this.reason,
    required this.message,
    this.contactUrl,
  });

  factory AppLockInfo.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    return AppLockInfo(
      isEnabled: data['isEnabled'] as bool? ?? true,
      reason: data['reason'] as String? ?? '',
      message: data['message'] as String? ?? '',
      contactUrl: data['contactUrl'] as String?,
    );
  }

  /// 是否被锁定(停用)
  bool get isLocked => !isEnabled;
}
