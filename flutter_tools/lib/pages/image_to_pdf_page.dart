import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:image/image.dart' as img;

class ImageToPdfPage extends StatefulWidget {
  const ImageToPdfPage({super.key});

  @override
  State<ImageToPdfPage> createState() => _ImageToPdfPageState();
}

class _ImageToPdfPageState extends State<ImageToPdfPage> {
  final List<File> _imageFiles = [];
  bool _isConverting = false;
  String _pageSize = 'A4';

  // 选择图片文件
  Future<void> _pickImages() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
      );

      if (result != null) {
        setState(() {
          _imageFiles.addAll(
            result.paths.where((p) => p != null).map((p) => File(p!))
          );
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已添加 ${result.files.length} 张图片')),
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

  // 转换为 PDF
  Future<void> _convertToPdf() async {
    if (_imageFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先添加图片')),
      );
      return;
    }

    setState(() {
      _isConverting = true;
    });

    try {
      // 选择保存位置
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存 PDF',
        fileName: 'images_${DateTime.now().millisecondsSinceEpoch}.pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (outputPath == null) {
        setState(() {
          _isConverting = false;
        });
        return;
      }

      // 创建 PDF 文档
      final pdf = pw.Document();

      // 获取页面格式
      final pageFormat = _getPageFormat();

      // 处理每张图片
      for (final imageFile in _imageFiles) {
        try {
          // 读取图片
          final imageBytes = await imageFile.readAsBytes();
          final image = img.decodeImage(imageBytes);
          
          if (image != null) {
            // 创建 PDF 图片
            final pdfImage = pw.MemoryImage(imageBytes);
            
            // 添加页面
            pdf.addPage(
              pw.Page(
                pageFormat: pageFormat,
                build: (context) => pw.Center(
                  child: pw.Image(pdfImage, fit: pw.BoxFit.contain),
                ),
              ),
            );
          }
        } catch (e) {
          print('处理图片失败: ${imageFile.path}, 错误: $e');
        }
      }

      // 保存 PDF
      final outputFile = File(outputPath);
      await outputFile.writeAsBytes(await pdf.save());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF 已保存到: $outputPath'),
            duration: const Duration(seconds: 3),
          ),
        );
        
        // 清空列表
        setState(() {
          _imageFiles.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('转换失败: $e')),
        );
      }
    } finally {
      setState(() {
        _isConverting = false;
      });
    }
  }

  // 获取页面格式
  PdfPageFormat _getPageFormat() {
    switch (_pageSize) {
      case 'A4':
        return PdfPageFormat.a4;
      case 'A3':
        return PdfPageFormat.a3;
      case 'Letter':
        return PdfPageFormat.letter;
      default:
        return PdfPageFormat.a4;
    }
  }

  // 移动图片顺序
  void _moveUp(int index) {
    if (index > 0) {
      setState(() {
        final file = _imageFiles.removeAt(index);
        _imageFiles.insert(index - 1, file);
      });
    }
  }

  void _moveDown(int index) {
    if (index < _imageFiles.length - 1) {
      setState(() {
        final file = _imageFiles.removeAt(index);
        _imageFiles.insert(index + 1, file);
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
        title: const Text('图片转 PDF'),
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
                      '图片转 PDF 工具\n\n'
                      '功能说明：\n\n'
                      '1. 添加图片\n'
                      '   • 支持多图片选择\n'
                      '   • 支持常见图片格式\n'
                      '   • JPG, PNG, BMP, GIF 等\n\n'
                      '2. 调整顺序\n'
                      '   • 使用上下箭头调整顺序\n'
                      '   • 按列表顺序生成 PDF\n'
                      '   • 可随时移除图片\n\n'
                      '3. 页面设置\n'
                      '   • A4：标准 A4 纸张\n'
                      '   • A3：大尺寸 A3 纸张\n'
                      '   • Letter：美式信纸\n\n'
                      '4. 转换 PDF\n'
                      '   • 每张图片一页\n'
                      '   • 自动适应页面大小\n'
                      '   • 保持图片比例\n\n'
                      '使用场景：\n'
                      '• 扫描文档整理\n'
                      '• 图片集合归档\n'
                      '• 电子书制作',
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
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.image, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '添加要转换的图片',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          if (_imageFiles.isNotEmpty)
                            Text(
                              '已添加 ${_imageFiles.length} 张图片',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _pickImages,
                      icon: const Icon(Icons.add_photo_alternate),
                      label: const Text('添加图片'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _imageFiles.isEmpty || _isConverting ? null : _convertToPdf,
                      icon: _isConverting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf),
                      label: Text(_isConverting ? '转换中...' : '转换为 PDF'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.settings, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('页面大小：', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'A4', label: Text('A4')),
                        ButtonSegment(value: 'A3', label: Text('A3')),
                        ButtonSegment(value: 'Letter', label: Text('Letter')),
                      ],
                      selected: {_pageSize},
                      onSelectionChanged: (Set<String> newSelection) {
                        setState(() {
                          _pageSize = newSelection.first;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 图片列表
          Expanded(
            child: _imageFiles.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 100,
                          color: theme.colorScheme.onSurface.withOpacity(0.3),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '请添加要转换的图片',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '支持 JPG, PNG, BMP, GIF 等格式',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _imageFiles.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) {
                          newIndex -= 1;
                        }
                        final file = _imageFiles.removeAt(oldIndex);
                        _imageFiles.insert(newIndex, file);
                      });
                    },
                    itemBuilder: (context, index) {
                      final file = _imageFiles[index];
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
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: Image.file(
                                  file,
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.image, size: 40);
                                  },
                                ),
                              ),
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
                                onPressed: index == _imageFiles.length - 1
                                    ? null
                                    : () => _moveDown(index),
                                tooltip: '下移',
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () {
                                  setState(() {
                                    _imageFiles.removeAt(index);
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
