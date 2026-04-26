import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

class ImageColorPickerPage extends StatefulWidget {
  const ImageColorPickerPage({super.key});

  @override
  State<ImageColorPickerPage> createState() => _ImageColorPickerPageState();
}

class _ImageColorPickerPageState extends State<ImageColorPickerPage> {
  Uint8List? _imageBytes;
  String? _fileName;
  ui.Image? _uiImage;
  
  Color? _pickedColor;
  Offset? _pickedPosition;
  final List<Color> _colorHistory = [];
  
  final GlobalKey _imageKey = GlobalKey();
  final TransformationController _transformController = TransformationController();

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片取色器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '选择图片',
            onPressed: _pickImage,
          ),
          if (_colorHistory.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '清除历史',
              onPressed: () => setState(() => _colorHistory.clear()),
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
            Icons.colorize,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '选择一张图片开始取色',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击图片上任意位置获取颜色',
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
        // 左侧：图片区域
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
                      Text('图片预览', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      if (_fileName != null)
                        Text(
                          _fileName!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.zoom_in, size: 20),
                        tooltip: '放大',
                        onPressed: () => _zoom(1.2),
                      ),
                      IconButton(
                        icon: const Icon(Icons.zoom_out, size: 20),
                        tooltip: '缩小',
                        onPressed: () => _zoom(0.8),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh, size: 20),
                        tooltip: '重置缩放',
                        onPressed: () => _transformController.value = Matrix4.identity(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: theme.colorScheme.outline),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: InteractiveViewer(
                          transformationController: _transformController,
                          minScale: 0.5,
                          maxScale: 10.0,
                          child: GestureDetector(
                            onTapDown: _onImageTap,
                            child: Stack(
                              children: [
                                Image.memory(
                                  _imageBytes!,
                                  key: _imageKey,
                                  fit: BoxFit.contain,
                                ),
                                if (_pickedPosition != null)
                                  Positioned(
                                    left: _pickedPosition!.dx - 15,
                                    top: _pickedPosition!.dy - 15,
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.3),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _pickedColor,
                                          border: Border.all(color: Colors.black, width: 1),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '提示：点击图片任意位置取色，可滚轮缩放查看细节',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        
        // 右侧：颜色信息
        SizedBox(
          width: 320,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 当前颜色
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('当前颜色', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 16),
                        if (_pickedColor != null) ...[
                          // 颜色预览
                          Container(
                            height: 80,
                            decoration: BoxDecoration(
                              color: _pickedColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: theme.colorScheme.outline),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // 颜色信息
                          _buildColorInfo(theme, 'HEX', _colorToHex(_pickedColor!)),
                          _buildColorInfo(theme, 'RGB', _colorToRgb(_pickedColor!)),
                          _buildColorInfo(theme, 'RGBA', _colorToRgba(_pickedColor!)),
                          _buildColorInfo(theme, 'HSL', _colorToHsl(_pickedColor!)),
                          _buildColorInfo(theme, 'HSV', _colorToHsv(_pickedColor!)),
                        ] else
                          Center(
                            child: Text(
                              '点击图片选取颜色',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 颜色历史
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('取色历史', style: theme.textTheme.titleMedium),
                            const Spacer(),
                            Text(
                              '${_colorHistory.length} 个',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_colorHistory.isEmpty)
                          Center(
                            child: Text(
                              '暂无历史',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _colorHistory.reversed.map((color) {
                              return Tooltip(
                                message: _colorToHex(color),
                                child: InkWell(
                                  onTap: () {
                                    setState(() => _pickedColor = color);
                                  },
                                  onLongPress: () {
                                    _copyToClipboard(_colorToHex(color));
                                  },
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: color,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: theme.colorScheme.outline),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        if (_colorHistory.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            '点击选中，长按复制HEX',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildColorInfo(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            tooltip: '复制',
            onPressed: () => _copyToClipboard(value),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  void _zoom(double factor) {
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    final newScale = (currentScale * factor).clamp(0.5, 10.0);
    _transformController.value = Matrix4.identity()..scale(newScale);
  }

  Future<void> _pickImage() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        
        // 解码图片以便获取像素数据
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        
        setState(() {
          _imageBytes = bytes;
          _fileName = result.files.single.name;
          _uiImage = frame.image;
          _pickedColor = null;
          _pickedPosition = null;
          _transformController.value = Matrix4.identity();
        });
      }
    } catch (e) {
      _showError('图片加载失败: $e');
    }
  }

  Future<void> _onImageTap(TapDownDetails details) async {
    if (_uiImage == null || _imageKey.currentContext == null) return;
    
    try {
      final RenderBox renderBox = _imageKey.currentContext!.findRenderObject() as RenderBox;
      final localPosition = renderBox.globalToLocal(details.globalPosition);
      final size = renderBox.size;
      
      // 计算图片实际显示区域
      final imageWidth = _uiImage!.width.toDouble();
      final imageHeight = _uiImage!.height.toDouble();
      
      // 计算fit: contain的缩放比例
      final scaleX = size.width / imageWidth;
      final scaleY = size.height / imageHeight;
      final scale = scaleX < scaleY ? scaleX : scaleY;
      
      final displayWidth = imageWidth * scale;
      final displayHeight = imageHeight * scale;
      
      // 计算偏移
      final offsetX = (size.width - displayWidth) / 2;
      final offsetY = (size.height - displayHeight) / 2;
      
      // 转换为图片坐标
      final imgX = ((localPosition.dx - offsetX) / scale).round();
      final imgY = ((localPosition.dy - offsetY) / scale).round();
      
      if (imgX < 0 || imgX >= imageWidth || imgY < 0 || imgY >= imageHeight) {
        return; // 点击在图片外
      }
      
      // 获取像素颜色
      final byteData = await _uiImage!.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (byteData == null) return;
      
      final pixelIndex = (imgY * imageWidth.toInt() + imgX) * 4;
      if (pixelIndex + 3 >= byteData.lengthInBytes) return;
      
      final r = byteData.getUint8(pixelIndex);
      final g = byteData.getUint8(pixelIndex + 1);
      final b = byteData.getUint8(pixelIndex + 2);
      final a = byteData.getUint8(pixelIndex + 3);
      
      final color = Color.fromARGB(a, r, g, b);
      
      setState(() {
        _pickedColor = color;
        _pickedPosition = localPosition;
        
        // 添加到历史（避免重复）
        if (!_colorHistory.contains(color)) {
          _colorHistory.add(color);
          if (_colorHistory.length > 20) {
            _colorHistory.removeAt(0);
          }
        }
      });
    } catch (e) {
      _showError('取色失败: $e');
    }
  }

  String _colorToHex(Color color) {
    return '#${color.red.toRadixString(16).padLeft(2, '0')}'
        '${color.green.toRadixString(16).padLeft(2, '0')}'
        '${color.blue.toRadixString(16).padLeft(2, '0')}'.toUpperCase();
  }

  String _colorToRgb(Color color) {
    return 'rgb(${color.red}, ${color.green}, ${color.blue})';
  }

  String _colorToRgba(Color color) {
    final alpha = (color.alpha / 255).toStringAsFixed(2);
    return 'rgba(${color.red}, ${color.green}, ${color.blue}, $alpha)';
  }

  String _colorToHsl(Color color) {
    final hsl = HSLColor.fromColor(color);
    return 'hsl(${hsl.hue.round()}, ${(hsl.saturation * 100).round()}%, ${(hsl.lightness * 100).round()}%)';
  }

  String _colorToHsv(Color color) {
    final hsv = HSVColor.fromColor(color);
    return 'hsv(${hsv.hue.round()}, ${(hsv.saturation * 100).round()}%, ${(hsv.value * 100).round()}%)';
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制: $text'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }
}
