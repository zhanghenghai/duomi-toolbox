import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class IcoGeneratorPage extends StatefulWidget {
  const IcoGeneratorPage({super.key});

  @override
  State<IcoGeneratorPage> createState() => _IcoGeneratorPageState();
}

class _IcoGeneratorPageState extends State<IcoGeneratorPage> {
  Uint8List? _imageBytes;
  String? _fileName;
  img.Image? _originalImage;
  
  // 预设尺寸选项
  final List<int> _availableSizes = [16, 24, 32, 48, 64, 128, 256];
  Set<int> _selectedSizes = {16, 32, 48, 256};
  
  // 预览图标
  Map<int, Uint8List> _previewIcons = {};
  
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ICO生成器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '选择图片',
            onPressed: _pickImage,
          ),
        ],
      ),
      body: _imageBytes == null ? _buildEmptyState(theme) : _buildMainContent(theme),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.apps,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '选择图片生成ICO图标',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '建议使用正方形PNG图片，至少256×256像素',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.4),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.folder_open),
            label: const Text('选择图片'),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(ThemeData theme) {
    return Row(
      children: [
        // 左侧：原图和设置
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 原图预览
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('原图', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        if (_originalImage != null)
                          Text(
                            '尺寸: ${_originalImage!.width} × ${_originalImage!.height} px',
                            style: theme.textTheme.bodySmall,
                          ),
                        const SizedBox(height: 12),
                        Center(
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 200, maxWidth: 200),
                            decoration: BoxDecoration(
                              border: Border.all(color: theme.colorScheme.outline),
                              borderRadius: BorderRadius.circular(8),
                              // 棋盘格背景显示透明度
                              color: Colors.white,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 尺寸选择
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('选择尺寸', style: theme.textTheme.titleMedium),
                            const Spacer(),
                            TextButton(
                              onPressed: () {
                                setState(() => _selectedSizes = _availableSizes.toSet());
                                _generatePreviews();
                              },
                              child: const Text('全选'),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() => _selectedSizes = {16, 32, 48, 256});
                                _generatePreviews();
                              },
                              child: const Text('常用'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _availableSizes.map((size) {
                            final isSelected = _selectedSizes.contains(size);
                            return FilterChip(
                              label: Text('$size×$size'),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedSizes.add(size);
                                  } else {
                                    _selectedSizes.remove(size);
                                  }
                                });
                                _generatePreviews();
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '已选择 ${_selectedSizes.length} 个尺寸',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 操作按钮
                FilledButton.icon(
                  onPressed: _selectedSizes.isNotEmpty && !_isProcessing
                      ? _generateAndSaveIco
                      : null,
                  icon: _isProcessing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save),
                  label: Text(_isProcessing ? '处理中...' : '生成并保存ICO'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _selectedSizes.isNotEmpty && !_isProcessing
                      ? _saveSeparatePngs
                      : null,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('另存为单独的PNG'),
                ),
              ],
            ),
          ),
        ),
        
        // 右侧：预览
        Expanded(
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('预览', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    '不同尺寸的图标效果',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _previewIcons.isEmpty
                        ? Center(
                            child: Text(
                              '选择尺寸后自动生成预览',
                              style: theme.textTheme.bodyMedium,
                            ),
                          )
                        : GridView.builder(
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 150,
                              mainAxisSpacing: 16,
                              crossAxisSpacing: 16,
                              childAspectRatio: 1,
                            ),
                            itemCount: _selectedSizes.length,
                            itemBuilder: (context, index) {
                              final size = _selectedSizes.toList()..sort();
                              final s = size[index];
                              final bytes = _previewIcons[s];
                              
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Center(
                                          child: Container(
                                            width: s.toDouble().clamp(16, 80),
                                            height: s.toDouble().clamp(16, 80),
                                            decoration: BoxDecoration(
                                              border: Border.all(color: theme.colorScheme.outline.withOpacity(0.3)),
                                              color: Colors.white,
                                            ),
                                            child: bytes != null
                                                ? Image.memory(bytes, fit: BoxFit.contain)
                                                : const Icon(Icons.hourglass_empty),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$s×$s',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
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
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickImage() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        final image = img.decodeImage(bytes);
        
        if (image == null) {
          _showError('无法解析图片');
          return;
        }

        setState(() {
          _imageBytes = bytes;
          _fileName = result.files.single.name;
          _originalImage = image;
          _previewIcons.clear();
        });
        
        _generatePreviews();
      }
    } catch (e) {
      _showError('加载失败: $e');
    }
  }

  Future<void> _generatePreviews() async {
    if (_originalImage == null || _selectedSizes.isEmpty) return;
    
    setState(() => _isProcessing = true);
    
    try {
      final newPreviews = <int, Uint8List>{};
      
      for (final size in _selectedSizes) {
        final resized = img.copyResize(
          _originalImage!,
          width: size,
          height: size,
          interpolation: img.Interpolation.cubic,
        );
        newPreviews[size] = Uint8List.fromList(img.encodePng(resized));
      }
      
      setState(() => _previewIcons = newPreviews);
    } catch (e) {
      _showError('生成预览失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _generateAndSaveIco() async {
    if (_originalImage == null || _selectedSizes.isEmpty) return;
    
    setState(() => _isProcessing = true);
    
    try {
      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'icon';
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存ICO',
        fileName: '$baseName.ico',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.ico')) {
        outputPath += '.ico';
      }

      // 生成各尺寸图标，创建多帧Image
      final sortedSizes = _selectedSizes.toList()..sort((a, b) => b.compareTo(a));
      
      // 创建第一帧（最大尺寸）
      final firstSize = sortedSizes.first;
      final firstFrame = img.copyResize(
        _originalImage!,
        width: firstSize,
        height: firstSize,
        interpolation: img.Interpolation.cubic,
      );
      
      // 添加其他帧
      for (int i = 1; i < sortedSizes.length; i++) {
        final size = sortedSizes[i];
        final resized = img.copyResize(
          _originalImage!,
          width: size,
          height: size,
          interpolation: img.Interpolation.cubic,
        );
        firstFrame.addFrame(resized);
      }
      
      // 编码为ICO (使用 encodeIco 函数)
      final icoBytes = img.encodeIco(firstFrame);
      
      final file = File(outputPath);
      await file.writeAsBytes(Uint8List.fromList(icoBytes));

      _showSuccess('已保存到: $outputPath');
    } catch (e) {
      _showError('保存失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveSeparatePngs() async {
    if (_originalImage == null || _selectedSizes.isEmpty) return;
    
    setState(() => _isProcessing = true);
    
    try {
      String? outputDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择保存目录',
      );

      if (outputDir == null) return;

      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'icon';
      
      for (final size in _selectedSizes) {
        final resized = img.copyResize(
          _originalImage!,
          width: size,
          height: size,
          interpolation: img.Interpolation.cubic,
        );
        final pngBytes = img.encodePng(resized);
        
        final file = File('$outputDir/${baseName}_${size}x$size.png');
        await file.writeAsBytes(pngBytes);
      }

      _showSuccess('已保存${_selectedSizes.length}个PNG到: $outputDir');
    } catch (e) {
      _showError('保存失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
