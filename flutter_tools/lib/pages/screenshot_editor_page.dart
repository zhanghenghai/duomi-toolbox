import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class ScreenshotEditorPage extends StatefulWidget {
  final Uint8List imageBytes;
  final Function(Uint8List)? onSave;

  const ScreenshotEditorPage({
    super.key,
    required this.imageBytes,
    this.onSave,
  });

  @override
  State<ScreenshotEditorPage> createState() => _ScreenshotEditorPageState();
}

class _ScreenshotEditorPageState extends State<ScreenshotEditorPage> {
  final GlobalKey _canvasKey = GlobalKey();
  final List<DrawingItem> _drawings = [];
  final TextEditingController _textController = TextEditingController();
  
  DrawingTool _currentTool = DrawingTool.none;
  Color _currentColor = Colors.red;
  double _strokeWidth = 3.0;
  Offset? _startPoint;
  Offset? _currentPoint;
  
  ui.Image? _backgroundImage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    setState(() {
      _backgroundImage = frame.image;
      _isLoading = false;
    });
  }

  void _onPanStart(DragStartDetails details) {
    if (_currentTool == DrawingTool.none) return;
    
    final RenderBox renderBox = _canvasKey.currentContext!.findRenderObject() as RenderBox;
    final localPosition = renderBox.globalToLocal(details.globalPosition);
    
    setState(() {
      _startPoint = localPosition;
      _currentPoint = localPosition;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_currentTool == DrawingTool.none || _startPoint == null) return;
    
    final RenderBox renderBox = _canvasKey.currentContext!.findRenderObject() as RenderBox;
    final localPosition = renderBox.globalToLocal(details.globalPosition);
    
    setState(() {
      _currentPoint = localPosition;
      
      if (_currentTool == DrawingTool.pen) {
        _drawings.add(DrawingItem(
          tool: DrawingTool.pen,
          points: [_startPoint!, localPosition],
          color: _currentColor,
          strokeWidth: _strokeWidth,
        ));
        _startPoint = localPosition;
      }
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_currentTool == DrawingTool.none || _startPoint == null || _currentPoint == null) {
      return;
    }
    
    if (_currentTool == DrawingTool.text) {
      _showTextDialog(_currentPoint!);
    } else if (_currentTool != DrawingTool.pen) {
      setState(() {
        _drawings.add(DrawingItem(
          tool: _currentTool,
          points: [_startPoint!, _currentPoint!],
          color: _currentColor,
          strokeWidth: _strokeWidth,
        ));
      });
    }
    
    setState(() {
      _startPoint = null;
      _currentPoint = null;
    });
  }

  void _showTextDialog(Offset position) {
    _textController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加文字'),
        content: TextField(
          controller: _textController,
          decoration: const InputDecoration(
            hintText: '输入文字',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (_textController.text.isNotEmpty) {
                setState(() {
                  _drawings.add(DrawingItem(
                    tool: DrawingTool.text,
                    points: [position],
                    color: _currentColor,
                    strokeWidth: _strokeWidth,
                    text: _textController.text,
                  ));
                });
              }
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveImage() async {
    try {
      final boundary = _canvasKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存截图',
        fileName: 'edited_screenshot_${DateTime.now().millisecondsSinceEpoch}.png',
        type: FileType.image,
      );

      if (outputPath == null) return;

      final file = File(outputPath);
      await file.writeAsBytes(bytes);

      if (widget.onSave != null) {
        widget.onSave!(bytes);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已保存到: $outputPath')),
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

  void _undo() {
    if (_drawings.isNotEmpty) {
      setState(() {
        _drawings.removeLast();
      });
    }
  }

  void _clear() {
    setState(() {
      _drawings.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑截图'),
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
                      '编辑操作：\n\n'
                      '• 选择工具后，在图片上拖动绘制\n'
                      '• 文字工具：点击位置后输入文字\n'
                      '• 可以选择颜色和粗细\n\n'
                      '查看操作：\n\n'
                      '• 鼠标滚轮：缩放图片\n'
                      '• 按住Ctrl+滚轮：更精细的缩放\n'
                      '• 双指捏合：触摸板缩放\n'
                      '• 拖动：平移查看不同区域\n\n'
                      '提示：如果图片很大，可以先缩小查看全貌',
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
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: '撤销',
            onPressed: _drawings.isEmpty ? null : _undo,
          ),
          IconButton(
            icon: const Icon(Icons.clear_all),
            tooltip: '清空',
            onPressed: _drawings.isEmpty ? null : _clear,
          ),
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: '保存',
            onPressed: _saveImage,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // 工具栏
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    border: Border(
                      bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                  ),
                  child: Column(
                    children: [
                      // 工具选择
                      Row(
                        children: [
                          const Text('工具: '),
                          const SizedBox(width: 8),
                          _buildToolButton(DrawingTool.pen, Icons.edit, '画笔'),
                          _buildToolButton(DrawingTool.line, Icons.remove, '直线'),
                          _buildToolButton(DrawingTool.rectangle, Icons.crop_square, '矩形'),
                          _buildToolButton(DrawingTool.circle, Icons.circle_outlined, '圆形'),
                          _buildToolButton(DrawingTool.arrow, Icons.arrow_forward, '箭头'),
                          _buildToolButton(DrawingTool.text, Icons.text_fields, '文字'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 颜色和粗细
                      Row(
                        children: [
                          const Text('颜色: '),
                          const SizedBox(width: 8),
                          _buildColorButton(Colors.red),
                          _buildColorButton(Colors.blue),
                          _buildColorButton(Colors.green),
                          _buildColorButton(Colors.yellow),
                          _buildColorButton(Colors.orange),
                          _buildColorButton(Colors.purple),
                          _buildColorButton(Colors.black),
                          _buildColorButton(Colors.white),
                          const SizedBox(width: 24),
                          const Text('粗细: '),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Slider(
                              value: _strokeWidth,
                              min: 1,
                              max: 10,
                              divisions: 9,
                              label: _strokeWidth.round().toString(),
                              onChanged: (value) {
                                setState(() => _strokeWidth = value);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 画布
                Expanded(
                  child: Container(
                    color: Colors.grey[200],
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // 计算缩放比例以适应屏幕
                        final imageWidth = _backgroundImage?.width.toDouble() ?? 800;
                        final imageHeight = _backgroundImage?.height.toDouble() ?? 600;
                        final scaleX = constraints.maxWidth / imageWidth;
                        final scaleY = constraints.maxHeight / imageHeight;
                        final scale = (scaleX < scaleY ? scaleX : scaleY) * 0.9;
                        
                        return InteractiveViewer(
                          minScale: 0.1,
                          maxScale: 4.0,
                          boundaryMargin: const EdgeInsets.all(100),
                          constrained: false,
                          child: Center(
                            child: _currentTool == DrawingTool.none
                                ? RepaintBoundary(
                                    key: _canvasKey,
                                    child: CustomPaint(
                                      painter: ScreenshotPainter(
                                        backgroundImage: _backgroundImage,
                                        drawings: _drawings,
                                        currentTool: _currentTool,
                                        startPoint: _startPoint,
                                        currentPoint: _currentPoint,
                                        currentColor: _currentColor,
                                        strokeWidth: _strokeWidth,
                                      ),
                                      size: Size(imageWidth, imageHeight),
                                    ),
                                  )
                                : GestureDetector(
                                    onPanStart: _onPanStart,
                                    onPanUpdate: _onPanUpdate,
                                    onPanEnd: _onPanEnd,
                                    child: RepaintBoundary(
                                      key: _canvasKey,
                                      child: CustomPaint(
                                        painter: ScreenshotPainter(
                                          backgroundImage: _backgroundImage,
                                          drawings: _drawings,
                                          currentTool: _currentTool,
                                          startPoint: _startPoint,
                                          currentPoint: _currentPoint,
                                          currentColor: _currentColor,
                                          strokeWidth: _strokeWidth,
                                        ),
                                        size: Size(imageWidth, imageHeight),
                                      ),
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildToolButton(DrawingTool tool, IconData icon, String tooltip) {
    final isSelected = _currentTool == tool;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        isSelected: isSelected,
        onPressed: () {
          setState(() {
            _currentTool = tool;
          });
        },
        style: IconButton.styleFrom(
          backgroundColor: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
        ),
      ),
    );
  }

  Widget _buildColorButton(Color color) {
    final isSelected = _currentColor == color;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        onTap: () {
          setState(() => _currentColor = color);
        },
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? Colors.blue : Colors.grey,
              width: isSelected ? 3 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

enum DrawingTool {
  none,
  pen,
  line,
  rectangle,
  circle,
  arrow,
  text,
}

class DrawingItem {
  final DrawingTool tool;
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final String? text;

  DrawingItem({
    required this.tool,
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.text,
  });
}

class ScreenshotPainter extends CustomPainter {
  final ui.Image? backgroundImage;
  final List<DrawingItem> drawings;
  final DrawingTool currentTool;
  final Offset? startPoint;
  final Offset? currentPoint;
  final Color currentColor;
  final double strokeWidth;

  ScreenshotPainter({
    this.backgroundImage,
    required this.drawings,
    required this.currentTool,
    this.startPoint,
    this.currentPoint,
    required this.currentColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制背景图片
    if (backgroundImage != null) {
      canvas.drawImage(backgroundImage!, Offset.zero, Paint());
    }

    // 绘制已完成的图形
    for (var item in drawings) {
      _drawItem(canvas, item);
    }

    // 绘制当前正在绘制的图形
    if (startPoint != null && currentPoint != null && currentTool != DrawingTool.none) {
      final tempItem = DrawingItem(
        tool: currentTool,
        points: [startPoint!, currentPoint!],
        color: currentColor,
        strokeWidth: strokeWidth,
      );
      _drawItem(canvas, tempItem);
    }
  }

  void _drawItem(Canvas canvas, DrawingItem item) {
    final paint = Paint()
      ..color = item.color
      ..strokeWidth = item.strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    switch (item.tool) {
      case DrawingTool.pen:
        if (item.points.length >= 2) {
          canvas.drawLine(item.points[0], item.points[1], paint);
        }
        break;
      case DrawingTool.line:
        if (item.points.length >= 2) {
          canvas.drawLine(item.points[0], item.points[1], paint);
        }
        break;
      case DrawingTool.rectangle:
        if (item.points.length >= 2) {
          final rect = Rect.fromPoints(item.points[0], item.points[1]);
          canvas.drawRect(rect, paint);
        }
        break;
      case DrawingTool.circle:
        if (item.points.length >= 2) {
          final center = item.points[0];
          final radius = (item.points[1] - item.points[0]).distance;
          canvas.drawCircle(center, radius, paint);
        }
        break;
      case DrawingTool.arrow:
        if (item.points.length >= 2) {
          _drawArrow(canvas, item.points[0], item.points[1], paint);
        }
        break;
      case DrawingTool.text:
        if (item.text != null && item.points.isNotEmpty) {
          final textPainter = TextPainter(
            text: TextSpan(
              text: item.text,
              style: TextStyle(
                color: item.color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          );
          textPainter.layout();
          textPainter.paint(canvas, item.points[0]);
        }
        break;
      case DrawingTool.none:
        break;
    }
  }

  void _drawArrow(Canvas canvas, Offset start, Offset end, Paint paint) {
    canvas.drawLine(start, end, paint);
    
    // 绘制箭头
    const arrowSize = 15.0;
    final angle = (end - start).direction;
    
    final arrowPoint1 = end + Offset(
      arrowSize * (angle + 2.5).cos,
      arrowSize * (angle + 2.5).sin,
    );
    final arrowPoint2 = end + Offset(
      arrowSize * (angle - 2.5).cos,
      arrowSize * (angle - 2.5).sin,
    );
    
    canvas.drawLine(end, arrowPoint1, paint);
    canvas.drawLine(end, arrowPoint2, paint);
  }

  @override
  bool shouldRepaint(ScreenshotPainter oldDelegate) => true;
}

extension OffsetExtension on Offset {
  double get cos => dx / distance;
  double get sin => dy / distance;
}

extension DoubleExtension on double {
  double get cos => this * 3.14159 / 180;
  double get sin => this * 3.14159 / 180;
}
