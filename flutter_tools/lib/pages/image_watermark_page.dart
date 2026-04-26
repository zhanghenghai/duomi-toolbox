import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:ui' as ui;

class ImageWatermarkPage extends StatefulWidget {
  const ImageWatermarkPage({super.key});

  @override
  State<ImageWatermarkPage> createState() => _ImageWatermarkPageState();
}

class _ImageWatermarkPageState extends State<ImageWatermarkPage> {
  List<File> _files = [];
  final TextEditingController _textController = TextEditingController(text: '水印文字');
  bool _isProcessing = false;
  int _processed = 0;
  
  // 水印位置（相对于图片的百分比 0.0 - 1.0）
  double _watermarkX = 0.8;
  double _watermarkY = 0.9;
  
  // 水印大小和颜色
  double _fontSize = 48;
  Color _watermarkColor = Colors.white;
  
  // 预设颜色列表
  final List<Color> _colorOptions = [
    Colors.white,
    Colors.black,
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.yellow,
    Colors.orange,
    Colors.purple,
  ];
  
  // 图片显示区域的key，用于获取尺寸
  final GlobalKey _imageKey = GlobalKey();
  Size _imageDisplaySize = Size.zero;
  Offset _imageOffset = Offset.zero;

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (result != null) {
      setState(() {
        _files = result.paths.map((p) => File(p!)).toList();
      });
      // 延迟获取图片显示尺寸
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateImageSize());
    }
  }

  
  void _updateImageSize() {
    final renderBox = _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      setState(() {
        _imageDisplaySize = renderBox.size;
        _imageOffset = renderBox.localToGlobal(Offset.zero);
      });
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_imageDisplaySize == Size.zero) return;
    
    setState(() {
      // 计算新的相对位置
      final localX = details.globalPosition.dx - _imageOffset.dx;
      final localY = details.globalPosition.dy - _imageOffset.dy;
      
      _watermarkX = (localX / _imageDisplaySize.width).clamp(0.0, 1.0);
      _watermarkY = (localY / _imageDisplaySize.height).clamp(0.0, 1.0);
    });
  }

  Future<void> _saveWithWatermark() async {
    // 防止重复点击
    if (_isProcessing || _files.isEmpty) {
      if (_files.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请先选择图片')),
        );
      }
      return;
    }

    // 选择保存目录
    final outputDir = await FilePicker.platform.getDirectoryPath();
    if (outputDir == null) return;

    // 复制文件列表，保存后清空
    final filesToProcess = List<File>.from(_files);
    final totalCount = filesToProcess.length;
    
    setState(() {
      _isProcessing = true;
      _processed = 0;
    });

    int successCount = 0;
    for (final file in filesToProcess) {
      if (!mounted) break;
      
      try {
        // 检查文件是否存在
        if (!await file.exists()) {
          debugPrint('文件不存在: ${file.path}');
          setState(() => _processed++);
          continue;
        }
        
        final bytes = await file.readAsBytes();
        
        // 使用 dart:ui 解码图片
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        final image = frame.image;
        
        // 创建绘制画布
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        
        // 绘制原图
        canvas.drawImage(image, Offset.zero, Paint());
        
        // 计算水印位置
        final x = _watermarkX * image.width;
        final y = _watermarkY * image.height;
        
        // 使用 TextPainter 绘制中文水印
        final textStyle = TextStyle(
          color: _watermarkColor,
          fontSize: _fontSize,
          fontWeight: FontWeight.bold,
          shadows: const [
            Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(2, 2)),
          ],
        );
        final textSpan = TextSpan(text: _textController.text, style: textStyle);
        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(x, y));
        
        // 结束绘制并转换为图片
        final picture = recorder.endRecording();
        final newImage = await picture.toImage(image.width, image.height);
        
        // 编码为 PNG
        final byteData = await newImage.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          debugPrint('图片编码失败');
          setState(() => _processed++);
          continue;
        }
        
        final name = file.path.split(Platform.pathSeparator).last;
        final outputPath = '$outputDir${Platform.pathSeparator}watermark_$name';
        
        await File(outputPath).writeAsBytes(byteData.buffer.asUint8List());
        successCount++;
        debugPrint('保存成功: $outputPath');
      } catch (e) {
        debugPrint('水印添加失败: $e');
      }
      setState(() => _processed++);
    }

    // 保存完成后重置处理状态（保留文件列表，允许重复保存）
    setState(() {
      _isProcessing = false;
      _processed = 0;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('保存完成: $successCount/$totalCount 张'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Widget _buildImagePreview() {
    if (_files.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('选择图片开始添加水印', style: TextStyle(color: Colors.grey[600], fontSize: 16)),
          ],
        ),
      );
    }

    final currentFile = _files.first;
    
    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _updateImageSize());
        
        return Stack(
          children: [
            // 图片显示
            Center(
              child: Container(
                key: _imageKey,
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth,
                  maxHeight: constraints.maxHeight,
                ),
                child: Image.file(
                  currentFile,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            // 可拖动的水印文字
            if (_imageDisplaySize != Size.zero)
              Positioned(
                left: _watermarkX * _imageDisplaySize.width + 
                      (constraints.maxWidth - _imageDisplaySize.width) / 2 - 40,
                top: _watermarkY * _imageDisplaySize.height +
                     (constraints.maxHeight - _imageDisplaySize.height) / 2 - 10,
                child: GestureDetector(
                  onPanUpdate: _onPanUpdate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _watermarkColor.withOpacity(0.7), width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.drag_indicator, color: _watermarkColor.withOpacity(0.7), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          _textController.text,
                          style: TextStyle(
                            color: _watermarkColor,
                            fontSize: _fontSize / 3, // 预览按比例缩小
                            fontWeight: FontWeight.bold,
                            shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('图片水印'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 工具栏
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _isProcessing ? null : _pickImages,
                          icon: const Icon(Icons.add_photo_alternate),
                          label: Text('选择图片 (${_files.length})'),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 180,
                          child: TextField(
                            controller: _textController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: '水印文字',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (_files.isNotEmpty)
                          Text(
                            '拖动水印调整位置',
                            style: TextStyle(color: Colors.grey[600], fontSize: 12),
                          ),
                        const SizedBox(width: 16),
                        FilledButton.icon(
                          onPressed: _isProcessing || _files.isEmpty ? null : _saveWithWatermark,
                          icon: _isProcessing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save),
                          label: Text(_isProcessing ? '处理中 $_processed/${_files.length}' : '保存'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 大小和颜色设置
                    Row(
                      children: [
                        const Text('字号: '),
                        SizedBox(
                          width: 150,
                          child: Slider(
                            value: _fontSize,
                            min: 24,
                            max: 120,
                            divisions: 16,
                            label: _fontSize.round().toString(),
                            onChanged: (v) => setState(() => _fontSize = v),
                          ),
                        ),
                        Text('${_fontSize.round()}px'),
                        const SizedBox(width: 24),
                        const Text('颜色: '),
                        ..._colorOptions.map((color) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: GestureDetector(
                            onTap: () => setState(() => _watermarkColor = color),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _watermarkColor == color 
                                      ? Theme.of(context).primaryColor 
                                      : Colors.grey[400]!,
                                  width: _watermarkColor == color ? 3 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 图片预览区域
            Expanded(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: _buildImagePreview(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
