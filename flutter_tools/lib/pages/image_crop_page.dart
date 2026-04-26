import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class ImageCropPage extends StatefulWidget {
  const ImageCropPage({super.key});

  @override
  State<ImageCropPage> createState() => _ImageCropPageState();
}

class _ImageCropPageState extends State<ImageCropPage> {
  File? _selectedFile;
  Uint8List? _imageBytes;
  Uint8List? _croppedBytes;
  String? _fileName;
  img.Image? _originalImage;
  
  // 裁剪参数
  double _cropX = 0;
  double _cropY = 0;
  double _cropWidth = 100;
  double _cropHeight = 100;
  
  // 预设比例
  String _aspectRatio = '自由';
  final List<String> _aspectRatios = ['自由', '1:1', '4:3', '3:2', '16:9', '9:16', '3:4', '2:3'];
  
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片裁剪'),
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
            Icons.crop,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '请选择一张图片进行裁剪',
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

  Widget _buildMainContent(ThemeData theme) {
    return Row(
      children: [
        // 左侧：图片预览区
        Expanded(
          flex: 2,
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('原图预览', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (_originalImage != null)
                    Text(
                      '尺寸: ${_originalImage!.width} × ${_originalImage!.height} px',
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Center(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.colorScheme.outline),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _imageBytes!,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // 右侧：控制面板和预览
        Expanded(
          flex: 1,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 比例选择
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('裁剪比例', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _aspectRatios.map((ratio) {
                            final isSelected = _aspectRatio == ratio;
                            return ChoiceChip(
                              label: Text(ratio),
                              selected: isSelected,
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() => _aspectRatio = ratio);
                                  _applyAspectRatio(ratio);
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 裁剪参数
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('裁剪区域', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                decoration: const InputDecoration(
                                  labelText: 'X',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(text: _cropX.round().toString()),
                                onChanged: (v) {
                                  final val = double.tryParse(v);
                                  if (val != null) setState(() => _cropX = val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                decoration: const InputDecoration(
                                  labelText: 'Y',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(text: _cropY.round().toString()),
                                onChanged: (v) {
                                  final val = double.tryParse(v);
                                  if (val != null) setState(() => _cropY = val);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                decoration: const InputDecoration(
                                  labelText: '宽度',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(text: _cropWidth.round().toString()),
                                onChanged: (v) {
                                  final val = double.tryParse(v);
                                  if (val != null) {
                                    setState(() => _cropWidth = val);
                                    if (_aspectRatio != '自由') {
                                      _adjustHeightByRatio();
                                    }
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                decoration: const InputDecoration(
                                  labelText: '高度',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(text: _cropHeight.round().toString()),
                                onChanged: (v) {
                                  final val = double.tryParse(v);
                                  if (val != null) {
                                    setState(() => _cropHeight = val);
                                    if (_aspectRatio != '自由') {
                                      _adjustWidthByRatio();
                                    }
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _resetCropArea,
                                child: const Text('重置'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _centerCropArea,
                                child: const Text('居中'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 操作按钮
                FilledButton.icon(
                  onPressed: _isProcessing ? null : _cropImage,
                  icon: _isProcessing 
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.crop),
                  label: Text(_isProcessing ? '处理中...' : '裁剪图片'),
                ),
                const SizedBox(height: 16),
                
                // 裁剪预览
                if (_croppedBytes != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('裁剪结果', style: theme.textTheme.titleMedium),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.save),
                                tooltip: '保存',
                                onPressed: _saveCroppedImage,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: Container(
                              constraints: const BoxConstraints(maxHeight: 200),
                              decoration: BoxDecoration(
                                border: Border.all(color: theme.colorScheme.outline),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(_croppedBytes!),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '裁剪尺寸: ${_cropWidth.round()} × ${_cropHeight.round()} px',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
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
          _selectedFile = file;
          _imageBytes = bytes;
          _fileName = result.files.single.name;
          _originalImage = image;
          _cropX = 0;
          _cropY = 0;
          _cropWidth = image.width.toDouble();
          _cropHeight = image.height.toDouble();
          _croppedBytes = null;
        });
      }
    } catch (e) {
      _showError('图片加载失败: $e');
    }
  }

  void _applyAspectRatio(String ratio) {
    if (_originalImage == null) return;
    
    double targetRatio;
    switch (ratio) {
      case '1:1':
        targetRatio = 1.0;
        break;
      case '4:3':
        targetRatio = 4 / 3;
        break;
      case '3:2':
        targetRatio = 3 / 2;
        break;
      case '16:9':
        targetRatio = 16 / 9;
        break;
      case '9:16':
        targetRatio = 9 / 16;
        break;
      case '3:4':
        targetRatio = 3 / 4;
        break;
      case '2:3':
        targetRatio = 2 / 3;
        break;
      default:
        return;
    }
    
    final imgWidth = _originalImage!.width.toDouble();
    final imgHeight = _originalImage!.height.toDouble();
    
    double newWidth, newHeight;
    if (imgWidth / imgHeight > targetRatio) {
      newHeight = imgHeight;
      newWidth = imgHeight * targetRatio;
    } else {
      newWidth = imgWidth;
      newHeight = imgWidth / targetRatio;
    }
    
    setState(() {
      _cropWidth = newWidth;
      _cropHeight = newHeight;
      _cropX = (imgWidth - newWidth) / 2;
      _cropY = (imgHeight - newHeight) / 2;
    });
  }

  void _adjustHeightByRatio() {
    if (_aspectRatio == '自由') return;
    final ratio = _parseRatio(_aspectRatio);
    if (ratio != null) {
      setState(() => _cropHeight = _cropWidth / ratio);
    }
  }

  void _adjustWidthByRatio() {
    if (_aspectRatio == '自由') return;
    final ratio = _parseRatio(_aspectRatio);
    if (ratio != null) {
      setState(() => _cropWidth = _cropHeight * ratio);
    }
  }

  double? _parseRatio(String ratio) {
    final parts = ratio.split(':');
    if (parts.length == 2) {
      final w = double.tryParse(parts[0]);
      final h = double.tryParse(parts[1]);
      if (w != null && h != null && h != 0) {
        return w / h;
      }
    }
    return null;
  }

  void _resetCropArea() {
    if (_originalImage == null) return;
    setState(() {
      _cropX = 0;
      _cropY = 0;
      _cropWidth = _originalImage!.width.toDouble();
      _cropHeight = _originalImage!.height.toDouble();
      _aspectRatio = '自由';
    });
  }

  void _centerCropArea() {
    if (_originalImage == null) return;
    setState(() {
      _cropX = (_originalImage!.width - _cropWidth) / 2;
      _cropY = (_originalImage!.height - _cropHeight) / 2;
    });
  }

  Future<void> _cropImage() async {
    if (_originalImage == null) return;
    
    setState(() => _isProcessing = true);
    
    try {
      // 边界检查
      int x = _cropX.round().clamp(0, _originalImage!.width - 1);
      int y = _cropY.round().clamp(0, _originalImage!.height - 1);
      int w = _cropWidth.round().clamp(1, _originalImage!.width - x);
      int h = _cropHeight.round().clamp(1, _originalImage!.height - y);
      
      final cropped = img.copyCrop(_originalImage!, x: x, y: y, width: w, height: h);
      final bytes = img.encodePng(cropped);
      
      setState(() {
        _croppedBytes = Uint8List.fromList(bytes);
      });
      
      _showSuccess('裁剪完成');
    } catch (e) {
      _showError('裁剪失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveCroppedImage() async {
    if (_croppedBytes == null) return;
    
    try {
      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'cropped';
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存裁剪图片',
        fileName: '${baseName}_cropped.png',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.png')) {
        outputPath += '.png';
      }

      final file = File(outputPath);
      await file.writeAsBytes(_croppedBytes!);

      _showSuccess('已保存到: $outputPath');
    } catch (e) {
      _showError('保存失败: $e');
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
