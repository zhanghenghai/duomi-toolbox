import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:url_launcher/url_launcher.dart';

class PdfInfoPage extends StatefulWidget {
  const PdfInfoPage({super.key});

  @override
  State<PdfInfoPage> createState() => _PdfInfoPageState();
}

class _PdfInfoPageState extends State<PdfInfoPage> {
  File? _selectedPdf;
  Map<String, dynamic>? _pdfInfo;

  // 选择 PDF 文件
  Future<void> _pickPdf() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        setState(() {
          _selectedPdf = file;
          _pdfInfo = _getPdfInfo(file);
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF 文件已加载')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加载失败: $e')),
        );
      }
    }
  }

  // 获取 PDF 信息
  Map<String, dynamic> _getPdfInfo(File file) {
    final stat = file.statSync();
    final fileName = path.basename(file.path);
    final fileSize = _formatFileSize(stat.size);
    final filePath = file.path;
    final directory = path.dirname(file.path);
    final modified = stat.modified;
    final created = stat.changed;

    return {
      'fileName': fileName,
      'fileSize': fileSize,
      'fileSizeBytes': stat.size,
      'filePath': filePath,
      'directory': directory,
      'modified': modified,
      'created': created,
      'extension': path.extension(file.path),
    };
  }

  // 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  // 用系统默认应用打开 PDF
  Future<void> _openPdf() async {
    if (_selectedPdf == null) return;

    try {
      final uri = Uri.file(_selectedPdf!.path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无法打开 PDF 文件')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('打开失败: $e')),
        );
      }
    }
  }

  // 在文件管理器中显示
  Future<void> _showInExplorer() async {
    if (_selectedPdf == null) return;

    try {
      final directory = path.dirname(_selectedPdf!.path);
      await Process.run('explorer', ['/select,', _selectedPdf!.path]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('打开失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF 信息查看'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('使用说明'),
                  content: const SingleChildScrollView(
                    child: Text(
                      'PDF 信息查看工具\n\n'
                      '功能说明：\n\n'
                      '1. 文件信息\n'
                      '   • 文件名称\n'
                      '   • 文件大小\n'
                      '   • 文件路径\n'
                      '   • 创建时间\n'
                      '   • 修改时间\n\n'
                      '2. 快捷操作\n'
                      '   • 用默认应用打开 PDF\n'
                      '   • 在文件管理器中显示\n'
                      '   • 查看完整路径\n\n'
                      '使用方法：\n'
                      '1. 点击"选择 PDF"按钮\n'
                      '2. 选择要查看的 PDF 文件\n'
                      '3. 查看文件详细信息\n'
                      '4. 使用快捷操作按钮',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 顶部操作栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.picture_as_pdf, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                const Text(
                  '选择 PDF 文件查看详细信息',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _pickPdf,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('选择 PDF'),
                ),
              ],
            ),
          ),

          // 内容区域
          Expanded(
            child: _selectedPdf == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 100,
                          color: theme.colorScheme.onSurface.withOpacity(0.3),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '请选择 PDF 文件',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '点击"选择 PDF"按钮开始',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // PDF 图标和文件名
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.picture_as_pdf,
                                  size: 80,
                                  color: Colors.red,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _pdfInfo!['fileName'],
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // 文件信息
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.info_outline, color: theme.colorScheme.primary),
                                    const SizedBox(width: 8),
                                    Text(
                                      '文件信息',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                _buildInfoRow('文件名', _pdfInfo!['fileName'], Icons.description),
                                const Divider(),
                                _buildInfoRow('文件大小', _pdfInfo!['fileSize'], Icons.storage),
                                const Divider(),
                                _buildInfoRow('文件类型', _pdfInfo!['extension'].toUpperCase(), Icons.category),
                                const Divider(),
                                _buildInfoRow(
                                  '修改时间',
                                  _formatDateTime(_pdfInfo!['modified']),
                                  Icons.edit_calendar,
                                ),
                                const Divider(),
                                _buildInfoRow(
                                  '创建时间',
                                  _formatDateTime(_pdfInfo!['created']),
                                  Icons.calendar_today,
                                ),
                              ],
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // 文件路径
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.folder_outlined, color: theme.colorScheme.primary),
                                    const SizedBox(width: 8),
                                    Text(
                                      '文件位置',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: SelectableText(
                                    _pdfInfo!['filePath'],
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 24),
                        
                        // 操作按钮
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: _openPdf,
                              icon: const Icon(Icons.open_in_new),
                              label: const Text('打开 PDF'),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: _showInExplorer,
                              icon: const Icon(Icons.folder_open),
                              label: const Text('在文件夹中显示'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
        '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
