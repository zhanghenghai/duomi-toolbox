import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class ImageRotatePage extends StatefulWidget {
  const ImageRotatePage({super.key});

  @override
  State<ImageRotatePage> createState() => _ImageRotatePageState();
}

class _ImageRotatePageState extends State<ImageRotatePage> {
  Uint8List? _imageBytes;
  Uint8List? _processedBytes;
  String? _fileName;
  img.Image? _originalImage;
  img.Image? _currentImage;
  
  // 变换状态
  int _rotationDegrees = 0;
  bool _flipHorizontal = false;
  bool _flipVertical = false;
  
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片旋转/翻转'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '选择图片',
            onPressed: _pickImage,
          ),
          if (_processedBytes != null) ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: '重置',
              onPressed: _resetTransform,
            ),
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: '保存',
              onPressed: _saveImage,
            ),
          ],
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
            Icons.rotate_90_degrees_ccw,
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

  Widget _buildMainContent(ThemeData theme) {
    return Column(
      children: [
        // 图片预览区
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outline),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        _processedBytes ?? _imageBytes!,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  if (_isProcessing)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        
        // 信息栏
        if (_currentImage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              '尺寸: ${_currentImage!.width} × ${_currentImage!.height} px  |  '
              '旋转: $_rotationDegrees°  |  '
              '水平翻转: ${_flipHorizontal ? "是" : "否"}  |  '
              '垂直翻转: ${_flipVertical ? "是" : "否"}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        
        const SizedBox(height: 16),
        
        // 控制面板
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // 旋转按钮
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionButton(
                    icon: Icons.rotate_left,
                    label: '左转90°',
                    onPressed: () => _rotate(-90),
                  ),
                  _buildActionButton(
                    icon: Icons.rotate_right,
                    label: '右转90°',
                    onPressed: () => _rotate(90),
                  ),
                  _buildActionButton(
                    icon: Icons.rotate_90_degrees_cw,
                    label: '旋转180°',
                    onPressed: () => _rotate(180),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // 翻转按钮
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionButton(
                    icon: Icons.flip,
                    label: '水平翻转',
                    onPressed: _flipH,
                    isActive: _flipHorizontal,
                  ),
                  _buildActionButton(
                    icon: Icons.flip_outlined,
                    label: '垂直翻转',
                    onPressed: _flipV,
                    isActive: _flipVertical,
                    rotateIcon: true,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // 自定义角度
              Row(
                children: [
                  Text('自定义角度:', style: theme.textTheme.bodyMedium),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Slider(
                      value: _rotationDegrees.toDouble(),
                      min: -180,
                      max: 180,
                      divisions: 360,
                      label: '$_rotationDegrees°',
                      onChanged: (value) {
                        setState(() => _rotationDegrees = value.round());
                      },
                      onChangeEnd: (value) => _applyTransform(),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      '$_rotationDegrees°',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool isActive = false,
    bool rotateIcon = false,
  }) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: isActive ? theme.colorScheme.primary : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: _isProcessing ? null : onPressed,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              child: Transform.rotate(
                angle: rotateIcon ? 1.5708 : 0, // 90 degrees in radians
                child: Icon(
                  icon,
                  size: 32,
                  color: isActive ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: isActive ? theme.colorScheme.primary : null,
            fontWeight: isActive ? FontWeight.bold : null,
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
          _processedBytes = null;
          _fileName = result.files.single.name;
          _originalImage = image;
          _currentImage = image;
          _rotationDegrees = 0;
          _flipHorizontal = false;
          _flipVertical = false;
        });
      }
    } catch (e) {
      _showError('图片加载失败: $e');
    }
  }

  void _rotate(int degrees) {
    setState(() {
      _rotationDegrees = (_rotationDegrees + degrees) % 360;
      if (_rotationDegrees < -180) _rotationDegrees += 360;
      if (_rotationDegrees > 180) _rotationDegrees -= 360;
    });
    _applyTransform();
  }

  void _flipH() {
    setState(() => _flipHorizontal = !_flipHorizontal);
    _applyTransform();
  }

  void _flipV() {
    setState(() => _flipVertical = !_flipVertical);
    _applyTransform();
  }

  void _resetTransform() {
    setState(() {
      _rotationDegrees = 0;
      _flipHorizontal = false;
      _flipVertical = false;
      _processedBytes = null;
      _currentImage = _originalImage;
    });
  }

  Future<void> _applyTransform() async {
    if (_originalImage == null) return;
    
    setState(() => _isProcessing = true);
    
    try {
      img.Image result = _originalImage!;
      
      // 应用旋转
      if (_rotationDegrees != 0) {
        result = img.copyRotate(result, angle: _rotationDegrees.toDouble());
      }
      
      // 应用水平翻转
      if (_flipHorizontal) {
        result = img.flipHorizontal(result);
      }
      
      // 应用垂直翻转
      if (_flipVertical) {
        result = img.flipVertical(result);
      }
      
      final bytes = img.encodePng(result);
      
      setState(() {
        _processedBytes = Uint8List.fromList(bytes);
        _currentImage = result;
      });
    } catch (e) {
      _showError('处理失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveImage() async {
    if (_processedBytes == null) return;
    
    try {
      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'rotated';
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存图片',
        fileName: '${baseName}_transformed.png',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.png')) {
        outputPath += '.png';
      }

      final file = File(outputPath);
      await file.writeAsBytes(_processedBytes!);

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
