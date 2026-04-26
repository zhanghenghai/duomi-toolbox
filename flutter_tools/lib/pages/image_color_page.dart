import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class ImageColorPage extends StatefulWidget {
  const ImageColorPage({super.key});

  @override
  State<ImageColorPage> createState() => _ImageColorPageState();
}

class _ImageColorPageState extends State<ImageColorPage> {
  Uint8List? _imageBytes;
  Uint8List? _processedBytes;
  String? _fileName;
  img.Image? _originalImage;
  
  // 调整参数
  double _brightness = 0;      // -100 to 100
  double _contrast = 0;        // -100 to 100
  double _saturation = 0;      // -100 to 100
  double _exposure = 0;        // -100 to 100
  double _gamma = 1.0;         // 0.1 to 3.0
  
  // 滤镜
  String _currentFilter = '无';
  final List<Map<String, dynamic>> _filters = [
    {'name': '无', 'icon': Icons.block},
    {'name': '灰度', 'icon': Icons.filter_b_and_w},
    {'name': '反色', 'icon': Icons.invert_colors},
    {'name': '复古', 'icon': Icons.filter_vintage},
    {'name': '模糊', 'icon': Icons.blur_on},
    {'name': '锐化', 'icon': Icons.details},
    {'name': '浮雕', 'icon': Icons.terrain},
    {'name': '边缘检测', 'icon': Icons.border_style},
  ];
  
  bool _isProcessing = false;
  bool _autoApply = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('色彩调整'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '选择图片',
            onPressed: _pickImage,
          ),
          if (_imageBytes != null) ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: '重置',
              onPressed: _resetAdjustments,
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
            Icons.color_lens,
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
    return Row(
      children: [
        // 左侧：图片预览
        Expanded(
          flex: 2,
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('预览', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      if (_isProcessing)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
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
                            _processedBytes ?? _imageBytes!,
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
        
        // 右侧：控制面板
        SizedBox(
          width: 350,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 滤镜选择
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('滤镜', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _filters.map((filter) {
                            final isSelected = _currentFilter == filter['name'];
                            return ActionChip(
                              avatar: Icon(
                                filter['icon'],
                                size: 18,
                                color: isSelected ? theme.colorScheme.onPrimary : null,
                              ),
                              label: Text(filter['name']),
                              backgroundColor: isSelected ? theme.colorScheme.primary : null,
                              labelStyle: TextStyle(
                                color: isSelected ? theme.colorScheme.onPrimary : null,
                              ),
                              onPressed: () {
                                setState(() => _currentFilter = filter['name']);
                                if (_autoApply) _applyAdjustments();
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 色彩调整
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('色彩调整', style: theme.textTheme.titleMedium),
                            const Spacer(),
                            Row(
                              children: [
                                Text('自动应用', style: theme.textTheme.bodySmall),
                                Switch(
                                  value: _autoApply,
                                  onChanged: (v) => setState(() => _autoApply = v),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildSlider(
                          label: '亮度',
                          value: _brightness,
                          min: -100,
                          max: 100,
                          icon: Icons.brightness_6,
                          onChanged: (v) {
                            setState(() => _brightness = v);
                            if (_autoApply) _applyAdjustments();
                          },
                        ),
                        _buildSlider(
                          label: '对比度',
                          value: _contrast,
                          min: -100,
                          max: 100,
                          icon: Icons.contrast,
                          onChanged: (v) {
                            setState(() => _contrast = v);
                            if (_autoApply) _applyAdjustments();
                          },
                        ),
                        _buildSlider(
                          label: '饱和度',
                          value: _saturation,
                          min: -100,
                          max: 100,
                          icon: Icons.palette,
                          onChanged: (v) {
                            setState(() => _saturation = v);
                            if (_autoApply) _applyAdjustments();
                          },
                        ),
                        _buildSlider(
                          label: '曝光',
                          value: _exposure,
                          min: -100,
                          max: 100,
                          icon: Icons.exposure,
                          onChanged: (v) {
                            setState(() => _exposure = v);
                            if (_autoApply) _applyAdjustments();
                          },
                        ),
                        _buildSlider(
                          label: 'Gamma',
                          value: _gamma,
                          min: 0.1,
                          max: 3.0,
                          icon: Icons.tune,
                          displayValue: _gamma.toStringAsFixed(2),
                          onChanged: (v) {
                            setState(() => _gamma = v);
                            if (_autoApply) _applyAdjustments();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 应用按钮
                if (!_autoApply)
                  FilledButton.icon(
                    onPressed: _isProcessing ? null : _applyAdjustments,
                    icon: const Icon(Icons.check),
                    label: const Text('应用调整'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required IconData icon,
    required ValueChanged<double> onChanged,
    String? displayValue,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Text(label),
              const Spacer(),
              Text(
                displayValue ?? value.round().toString(),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeEnd: (_) {
              if (!_autoApply) return;
              _applyAdjustments();
            },
          ),
        ],
      ),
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
          _resetValues();
        });
      }
    } catch (e) {
      _showError('图片加载失败: $e');
    }
  }

  void _resetValues() {
    _brightness = 0;
    _contrast = 0;
    _saturation = 0;
    _exposure = 0;
    _gamma = 1.0;
    _currentFilter = '无';
  }

  void _resetAdjustments() {
    setState(() {
      _resetValues();
      _processedBytes = null;
    });
  }

  Future<void> _applyAdjustments() async {
    if (_originalImage == null) return;
    
    setState(() => _isProcessing = true);
    
    try {
      img.Image result = _originalImage!.clone();
      
      // 应用色彩调整
      if (_brightness != 0 || _contrast != 0 || _saturation != 0 || _exposure != 0) {
        result = img.adjustColor(
          result,
          brightness: _brightness / 100,
          contrast: _contrast / 100,
          saturation: _saturation / 100,
          exposure: _exposure / 100,
        );
      }
      
      // 应用 Gamma
      if (_gamma != 1.0) {
        result = img.gamma(result, gamma: _gamma);
      }
      
      // 应用滤镜
      result = _applyFilter(result);
      
      final bytes = img.encodePng(result);
      
      setState(() {
        _processedBytes = Uint8List.fromList(bytes);
      });
    } catch (e) {
      _showError('处理失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  img.Image _applyFilter(img.Image image) {
    switch (_currentFilter) {
      case '灰度':
        return img.grayscale(image);
      case '反色':
        return img.invert(image);
      case '复古':
        return img.sepia(image);
      case '模糊':
        return img.gaussianBlur(image, radius: 3);
      case '锐化':
        return img.convolution(image, filter: [
          0, -1, 0,
          -1, 5, -1,
          0, -1, 0,
        ]);
      case '浮雕':
        return img.emboss(image);
      case '边缘检测':
        return img.sobel(image);
      default:
        return image;
    }
  }

  Future<void> _saveImage() async {
    final bytesToSave = _processedBytes ?? _imageBytes;
    if (bytesToSave == null) return;
    
    try {
      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'adjusted';
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存图片',
        fileName: '${baseName}_adjusted.png',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.png')) {
        outputPath += '.png';
      }

      final file = File(outputPath);
      await file.writeAsBytes(bytesToSave);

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
