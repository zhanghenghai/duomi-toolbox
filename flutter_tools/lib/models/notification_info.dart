/// 通知信息模型
class NotificationInfo {
  final String id;
  final String title;
  final String content;
  final DateTime publishTime;
  final bool enabled;  // 是否启用该通知

  NotificationInfo({
    required this.id,
    required this.title,
    required this.content,
    required this.publishTime,
    this.enabled = true,  // 默认为 true（启用）
  });

  factory NotificationInfo.fromJson(Map<String, dynamic> json) {
    return NotificationInfo(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      publishTime: DateTime.parse(json['publishTime'] as String),
      enabled: json['enabled'] as bool? ?? true,  // 如果 JSON 中没有该字段，默认为 true
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'publishTime': publishTime.toIso8601String(),
      'enabled': enabled,
    };
  }
}
