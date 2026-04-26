import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:convert';

class ImageToolPage extends StatefulWidget {
  const ImageToolPage({super.key});

  @override
  State<ImageToolPage> createState() => _ImageToolPageState();
}

class _ImageToolPageState extends State<ImageToolPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  File? _selectedFile;
  Uint8List? _imageBytes;
  String? _fileName;
  Map<String, dynamic> _imageInfo = {};
  
  // Base64
  String _base64String = '';
  
  // 尺寸调整
  int _targetWidth = 800;
  int _targetHeight = 600;
  bool _maintainAspectRatio = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        
        // 获取图片信息
        final image = await decodeImageFromList(bytes);
        
        setState(() {
          _selectedFile = file;
          _imageBytes = bytes;
          _fileName = result.files.single.name;
          _imageInfo = {
            '文件名': result.files.single.name,
            '文件大小': _formatFileSize(bytes.length),
            '宽度': '${image.width} px',
            '高度': '${image.height} px',
            '宽高比': (image.width / image.height).toStringAsFixed(2),
            '格式': result.files.single.extension?.toUpperCase() ?? '未知',
          };
          _targetWidth = image.width;
          _targetHeight = image.height;
          _base64String = base64.encode(bytes);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('图片加载失败: $e')),
      );
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _saveImage(Uint8List bytes, String fileName) async {
    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存图片',
        fileName: fileName,
      );

      if (outputPath == null) return;

      final file = File(outputPath);
      await file.writeAsBytes(bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('图片已保存到: $outputPath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  void _updateDimensions(int width, int height, bool isWidth) {
    if (_maintainAspectRatio && _imageBytes != null) {
      decodeImageFromList(_imageBytes!).then((image) {
        final aspectRatio = image.width / image.height;
        setState(() {
          if (isWidth) {
            _targetWidth = width;
            _targetHeight = (width / aspectRatio).round();
          } else {
            _targetHeight = height;
            _targetWidth = (height * aspectRatio).round();
          }
        });
      });
    } else {
      setState(() {
        if (isWidth) {
          _targetWidth = width;
        } else {
          _targetHeight = height;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片工具'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '选择图片',
            onPressed: _pickImage,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '信息', icon: Icon(Icons.info_outline)),
            Tab(text: 'Base64', icon: Icon(Icons.code)),
            Tab(text: '尺寸调整', icon: Icon(Icons.photo_size_select_large)),
          ],
        ),
      ),
      body: _imageBytes == null
          ? _buildEmptyState(theme)
          : TabBarView(
              controller: _tabController,
              children: [
                _buildInfoTab(theme),
                _buildBase64Tab(theme),
                _buildResizeTab(theme),
              ],
            ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_outlined,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '请选择一张图片',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.folder_open),
            label: const Text('选择图片'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 图片预览
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('图片预览', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: Image.memory(_imageBytes!),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 图片信息
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('图片信息', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  ..._imageInfo.entries.map((entry) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 100,
                              child: Text(
                                entry.key,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                entry.value.toString(),
                                style: const TextStyle(fontFamily: 'monospace'),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.copy, size: 18),
                              onPressed: () => _copyToClipboard(entry.value.toString()),
                              tooltip: '复制',
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBase64Tab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Base64 编码', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () => _copyToClipboard(_base64String),
                        tooltip: '复制',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 200,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        _base64String,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '长度: ${_base64String.length} 字符',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Data URL', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            'data:image/${_imageInfo['格式']?.toLowerCase() ?? 'png'};base64,$_base64String',
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                            maxLines: 3,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () => _copyToClipboard(
                            'data:image/${_imageInfo['格式']?.toLowerCase() ?? 'png'};base64,$_base64String',
                          ),
                          tooltip: '复制',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResizeTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('目标尺寸', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: '宽度 (px)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          controller: TextEditingController(text: _targetWidth.toString()),
                          onChanged: (value) {
                            final width = int.tryParse(value);
                            if (width != null) {
                              _updateDimensions(width, _targetHeight, true);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('×'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: '高度 (px)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          controller: TextEditingController(text: _targetHeight.toString()),
                          onChanged: (value) {
                            final height = int.tryParse(value);
                            if (height != null) {
                              _updateDimensions(_targetWidth, height, false);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    title: const Text('保持宽高比'),
                    value: _maintainAspectRatio,
                    onChanged: (value) {
                      setState(() => _maintainAspectRatio = value ?? true);
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _targetWidth = (_targetWidth * 0.5).round();
                              _targetHeight = (_targetHeight * 0.5).round();
                            });
                          },
                          icon: const Icon(Icons.zoom_out),
                          label: const Text('50%'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _targetWidth = (_targetWidth * 0.75).round();
                              _targetHeight = (_targetHeight * 0.75).round();
                            });
                          },
                          icon: const Icon(Icons.zoom_out),
                          label: const Text('75%'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _targetWidth = (_targetWidth * 2).round();
                              _targetHeight = (_targetHeight * 2).round();
                            });
                          },
                          icon: const Icon(Icons.zoom_in),
                          label: const Text('200%'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('预览', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: Image.memory(
                        _imageBytes!,
                        width: _targetWidth.toDouble(),
                        height: _targetHeight.toDouble(),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '预览尺寸: $_targetWidth × $_targetHeight px',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('图片尺寸调整功能需要图像处理库支持，当前仅提供预览'),
                ),
              );
            },
            icon: const Icon(Icons.save),
            label: const Text('保存调整后的图片'),
          ),
        ],
      ),
    );
  }
}
