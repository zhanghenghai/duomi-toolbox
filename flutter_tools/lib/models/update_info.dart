/// 更新信息模型
class UpdateInfo {
  final String latestVersion;
  final String currentVersion;
  final bool hasUpdate;
  final DateTime releaseDate;
  final int fileSize;
  final String fileSizeFormatted;
  final String downloadUrl;
  final String changelog;
  final List<ReleaseNote> releaseNotes;

  UpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.hasUpdate,
    required this.releaseDate,
    required this.fileSize,
    required this.fileSizeFormatted,
    required this.downloadUrl,
    required this.changelog,
    required this.releaseNotes,
  });

  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    return UpdateInfo(
      latestVersion: data['latestVersion'] as String,
      currentVersion: data['currentVersion'] as String,
      hasUpdate: data['hasUpdate'] as bool,
      releaseDate: DateTime.parse(data['releaseDate'] as String),
      fileSize: data['fileSize'] as int,
      fileSizeFormatted: data['fileSizeFormatted'] as String,
      downloadUrl: data['downloadUrl'] as String,
      changelog: data['changelog'] as String,
      releaseNotes: (data['releaseNotes'] as List<dynamic>)
          .map((e) => ReleaseNote.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// 更新日志条目
class ReleaseNote {
  final String type;
  final String description;

  ReleaseNote({
    required this.type,
    required this.description,
  });

  factory ReleaseNote.fromJson(Map<String, dynamic> json) {
    return ReleaseNote(
      type: json['type'] as String,
      description: json['description'] as String,
    );
  }

  String get typeLabel {
    switch (type) {
      case 'feature':
        return '新功能';
      case 'fix':
        return '问题修复';
      case 'improvement':
        return '优化改进';
      default:
        return '其他';
    }
  }
}
