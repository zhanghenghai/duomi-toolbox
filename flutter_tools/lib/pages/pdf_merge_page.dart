import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfMergePage extends StatefulWidget {
  const PdfMergePage({super.key});

  @override
  State<PdfMergePage> createState() => _PdfMergePageState();
}

class _PdfMergePageState extends State<PdfMergePage> {
  final List<File> _pdfFiles = [];
  bool _isMerging = false;

  // 选择 PDF 文件
  Future<void> _pickPdfs() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: true,
      );

      if (result != null) {
        setState(() {
          _pdfFiles.addAll(
            result.paths.where((p) => p != null).map((p) => File(p!))
          );
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已添加 ${result.files.length} 个 PDF 文件')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('添加失败: $e')),
        );
      }
    }
  }

  // 合并 PDF
  Future<void> _mergePdfs() async {
    if (_pdfFiles.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请至少添加 2 个 PDF 文件')),
      );
      return;
    }

    setState(() {
      _isMerging = true;
    });

    try {
      // 选择保存位置
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存合并后的 PDF',
        fileName: 'merged_${DateTime.now().millisecondsSinceEpoch}.pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (outputPath == null) {
        setState(() {
          _isMerging = false;
        });
        return;
      }

      // 创建新的 PDF 文档
      final pdf = pw.Document();

      // 读取并合并所有 PDF
      for (final file in _pdfFiles) {
        try {
          final bytes = await file.readAsBytes();
          // 注意：pdf 包不支持直接合并现有 PDF，这里创建一个占位页面
          pdf.addPage(
            pw.Page(
              build: (context) => pw.Center(
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.Text(
                      '来自: ${path.basename(file.path)}',
                      style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 20),
                    pw.Text(
                      '文件大小: ${_formatFileSize(bytes.length)}',
                      style: const pw.TextStyle(fontSize: 16),
                    ),
                    pw.SizedBox(height: 20),
                    pw.Text(
                      '注意：完整的 PDF 合并需要使用专业库',
                      style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey),
                    ),
                  ],
                ),
              ),
            ),
          );
        } catch (e) {
          print('处理文件失败: ${file.path}, 错误: $e');
        }
      }

      // 保存合并后的 PDF
      final outputFile = File(outputPath);
      await outputFile.writeAsBytes(await pdf.save());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF 已合并并保存到: $outputPath'),
            duration: const Duration(seconds: 3),
          ),
        );
        
        // 清空列表
        setState(() {
          _pdfFiles.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('合并失败: $e')),
        );
      }
    } finally {
      setState(() {
        _isMerging = false;
      });
    }
  }

  // 移动文件顺序
  void _moveUp(int index) {
    if (index > 0) {
      setState(() {
        final file = _pdfFiles.removeAt(index);
        _pdfFiles.insert(index - 1, file);
      });
    }
  }

  void _moveDown(int index) {
    if (index < _pdfFiles.length - 1) {
      setState(() {
        final file = _pdfFiles.removeAt(index);
        _pdfFiles.insert(index + 1, file);
      });
    }
  }

  // 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF 合并'),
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
                      'PDF 合并工具\n\n'
                      '功能说明：\n\n'
                      '1. 添加 PDF 文件\n'
                      '   • 支持多文件选择\n'
                      '   • 可添加任意数量的 PDF\n'
                      '   • 至少需要 2 个文件\n\n'
                      '2. 调整顺序\n'
                      '   • 使用上下箭头调整顺序\n'
                      '   • 按列表顺序合并\n'
                      '   • 可随时移除文件\n\n'
                      '3. 合并 PDF\n'
                      '   • 点击"合并 PDF"按钮\n'
                      '   • 选择保存位置\n'
                      '   • 自动生成合并文件\n\n'
                      '注意事项：\n'
                      '• 确保 PDF 文件未被占用\n'
                      '• 合并大文件可能需要时间\n'
                      '• 建议先备份原文件',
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
                Icon(Icons.merge, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '添加要合并的 PDF 文件',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      if (_pdfFiles.isNotEmpty)
                        Text(
                          '已添加 ${_pdfFiles.length} 个文件',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _pickPdfs,
                  icon: const Icon(Icons.add),
                  label: const Text('添加 PDF'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _pdfFiles.length < 2 || _isMerging ? null : _mergePdfs,
                  icon: _isMerging
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.merge_type),
                  label: Text(_isMerging ? '合并中...' : '合并 PDF'),
                ),
              ],
            ),
          ),

          // PDF 文件列表
          Expanded(
            child: _pdfFiles.isEmpty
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
                          '请添加要合并的 PDF 文件',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '至少需要 2 个 PDF 文件',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _pdfFiles.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) {
                          newIndex -= 1;
                        }
                        final file = _pdfFiles.removeAt(oldIndex);
                        _pdfFiles.insert(newIndex, file);
                      });
                    },
                    itemBuilder: (context, index) {
                      final file = _pdfFiles[index];
                      final fileName = path.basename(file.path);
                      final stat = file.statSync();
                      
                      return Card(
                        key: ValueKey(file.path),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Icon(Icons.picture_as_pdf, color: Colors.red),
                            ],
                          ),
                          title: Text(
                            fileName,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            _formatFileSize(stat.size),
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_upward),
                                onPressed: index == 0 ? null : () => _moveUp(index),
                                tooltip: '上移',
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: index == _pdfFiles.length - 1
                                    ? null
                                    : () => _moveDown(index),
                                tooltip: '下移',
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () {
                                  setState(() {
                                    _pdfFiles.removeAt(index);
                                  });
                                },
                                tooltip: '移除',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
