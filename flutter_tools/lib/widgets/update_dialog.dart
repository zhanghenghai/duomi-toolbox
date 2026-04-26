import 'package:flutter/material.dart';
import 'package:flutter_tools/models/update_info.dart';
import 'package:flutter_tools/services/update_service.dart';
import 'package:intl/intl.dart';

/// 更新提示对话框
class UpdateDialog extends StatefulWidget {
  final UpdateInfo updateInfo;

  const UpdateDialog({
    super.key,
    required this.updateInfo,
  });

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String _statusMessage = '';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.system_update,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          const Text('发现新版本'),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildVersionInfo(),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              _buildReleaseNotes(),
              if (_isDownloading) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
                _buildDownloadProgress(),
              ],
            ],
          ),
        ),
      ),
      actions: _isDownloading ? null : _buildActions(),
    );
  }

  /// 构建版本信息
  Widget _buildVersionInfo() {
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '当前版本：',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(widget.updateInfo.currentVersion),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text(
              '最新版本：',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(
              widget.updateInfo.latestVersion,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text(
              '发布时间：',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(dateFormat.format(widget.updateInfo.releaseDate)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text(
              '文件大小：',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            Text(widget.updateInfo.fileSizeFormatted),
          ],
        ),
      ],
    );
  }

  /// 构建更新日志
  Widget _buildReleaseNotes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '更新内容',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...widget.updateInfo.releaseNotes.map((note) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _getNoteTypeColor(note.type).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    note.typeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      color: _getNoteTypeColor(note.type),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(note.description),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// 构建下载进度
  Widget _buildDownloadProgress() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _statusMessage,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _downloadProgress,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
        const SizedBox(height: 8),
        Text(
          '${(_downloadProgress * 100).toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
      ],
    );
  }

  /// 构建操作按钮
  List<Widget> _buildActions() {
    return [
      TextButton(
        onPressed: _onRemindLater,
        child: const Text('稍后提醒'),
      ),
      FilledButton.icon(
        onPressed: _onUpdateNow,
        icon: const Icon(Icons.download),
        label: const Text('立即更新'),
      ),
    ];
  }

  /// 获取更新类型颜色
  Color _getNoteTypeColor(String type) {
    switch (type) {
      case 'feature':
        return Colors.green;
      case 'fix':
        return Colors.orange;
      case 'improvement':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  /// 稍后提醒
  void _onRemindLater() {
    UpdateService.instance.setRemindLater(widget.updateInfo.latestVersion);
    Navigator.of(context).pop();
  }

  /// 立即更新
  Future<void> _onUpdateNow() async {
    setState(() {
      _isDownloading = true;
      _statusMessage = '正在下载更新...';
      _downloadProgress = 0.0;
    });

    try {
      final filePath = await UpdateService.instance.downloadUpdate(
        widget.updateInfo.downloadUrl,
        (progress) {
          setState(() {
            _downloadProgress = progress;
          });
        },
      );

      if (filePath == null) {
        _showError('下载失败，请稍后重试');
        return;
      }

      setState(() {
        _statusMessage = '正在安装更新...';
      });

      final success = await UpdateService.instance.installUpdate(filePath);
      
      if (!success) {
        _showError('安装失败，请手动安装');
      }
    } catch (e) {
      _showError('更新失败: $e');
    }
  }

  /// 显示错误提示
  void _showError(String message) {
    setState(() {
      _isDownloading = false;
    });

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }
}

/// 显示更新对话框
Future<void> showUpdateDialog(BuildContext context, UpdateInfo updateInfo) async {
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => UpdateDialog(updateInfo: updateInfo),
  );
}
