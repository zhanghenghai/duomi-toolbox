import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_tools/pages/screenshot_editor_page.dart';
import 'package:flutter_tools/services/screenshot_service.dart';
import 'package:flutter_tools/services/window_hide_helper.dart';

class ScreenshotToolPage extends StatefulWidget {
  const ScreenshotToolPage({super.key});

  @override
  State<ScreenshotToolPage> createState() => _ScreenshotToolPageState();
}

class _ScreenshotToolPageState extends State<ScreenshotToolPage> {
  late final ScreenshotService _screenshotService;
  late final WindowHideHelper _windowHideHelper;
  
  final List<ScreenshotItem> _screenshots = [];
  bool _isCapturing = false;
  
  @override
  void initState() {
    super.initState();
    _screenshotService = ScreenshotService();
    _windowHideHelper = WindowHideHelper();
    _checkToolAvailability();
  }

  /// 执行截图操作的包装方法，确保窗口隐藏和恢复
  Future<T> _executeWithHiddenWindow<T>(Future<T> Function() action) async {
    return await _windowHideHelper.executeWithHiddenWindow(action);
  }

  Future<void> _checkToolAvailability() async {
    if (!_screenshotService.isToolAvailable()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('截图工具不可用，请检查安装'),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _captureFullscreen({int delay = 0}) async {
    if (_isCapturing) return;
    
    setState(() => _isCapturing = true);
    
    try {
      // 延时提示（窗口保持显示）
      if (delay > 0) {
        for (int i = delay; i > 0; i--) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$i 秒后截图...'),
              duration: const Duration(seconds: 1),
            ),
          );
          await Future.delayed(const Duration(seconds: 1));
        }
      }
      
      // 隐藏窗口后执行截图
      final imageBytes = await _executeWithHiddenWindow(() async {
        return await _screenshotService.captureFullscreen(delay: 0);
      });
      
      final screenshot = ScreenshotItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        imageBytes: imageBytes,
        timestamp: DateTime.now(),
      );
      
      setState(() {
        _screenshots.insert(0, screenshot);
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('截图成功！'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } on ScreenshotException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('截图失败: ${e.userMessage}'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('截图失败: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _captureDrag({int delay = 0}) async {
    if (_isCapturing) return;
    
    setState(() => _isCapturing = true);
    
    try {
      // 延时提示（窗口保持显示）
      if (delay > 0) {
        for (int i = delay; i > 0; i--) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$i 秒后进入拖拽模式...'),
              duration: const Duration(seconds: 1),
            ),
          );
          await Future.delayed(const Duration(seconds: 1));
        }
      }
      
      // 隐藏窗口后执行拖拽截图
      final imageBytes = await _executeWithHiddenWindow(() async {
        return await _screenshotService.captureDrag(delay: 0);
      });
      
      final screenshot = ScreenshotItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        imageBytes: imageBytes,
        timestamp: DateTime.now(),
      );
      
      setState(() {
        _screenshots.insert(0, screenshot);
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('截图成功！'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } on ScreenshotException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('截图失败: ${e.userMessage}'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('截图失败: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _saveScreenshot(ScreenshotItem screenshot) async {
    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存截图',
        fileName: 'screenshot_${screenshot.id}.png',
        type: FileType.image,
      );

      if (outputPath == null) return;

      final file = File(outputPath);
      await file.writeAsBytes(screenshot.imageBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('截图已保存到: $outputPath')),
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

  Future<void> _copyToClipboard(ScreenshotItem screenshot) async {
    try {
      // 注意：Clipboard.setData 不直接支持图片，这里只是示意
      // 实际需要使用平台特定的方法或第三方包
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('图片复制功能需要平台特定实现'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('复制失败: $e')),
      );
    }
  }

  void _deleteScreenshot(ScreenshotItem screenshot) {
    setState(() {
      _screenshots.remove(screenshot);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已删除'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _openEditor(ScreenshotItem screenshot) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScreenshotEditorPage(
          imageBytes: screenshot.imageBytes,
          onSave: (editedBytes) {
            setState(() {
              screenshot.imageBytes = editedBytes;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('截图工具'),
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
                      '功能说明：\n\n'
                      '1. 全屏截图：立即截取整个屏幕\n'
                      '2. 拖拽截图：通过鼠标拖拽选择截图区域\n'
                      '3. 延时截图：设置延时后自动截图\n'
                      '4. 编辑标注：对截图进行标注和裁剪\n'
                      '5. 保存导出：保存截图到本地\n\n'
                      '注意事项：\n'
                      '• 截图会捕获所有屏幕内容\n'
                      '• 拖拽截图会显示半透明遮罩，按 ESC 取消\n'
                      '• 延时截图可用于捕获菜单等临时界面\n'
                      '• 编辑器支持绘制和文字标注\n'
                      '• 截图仅保存在内存中，请及时保存\n\n'
                      '使用 C# 工具实现，性能更好更稳定',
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
          // 控制面板
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isCapturing ? null : () => _captureFullscreen(),
                        icon: const Icon(Icons.screenshot),
                        label: const Text('全屏截图'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isCapturing ? null : () => _captureDrag(),
                        icon: const Icon(Icons.crop_free),
                        label: const Text('拖拽截图'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isCapturing ? null : () => _captureFullscreen(delay: 3),
                        icon: const Icon(Icons.timer_3_outlined),
                        label: const Text('延时3秒'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isCapturing ? null : () => _captureFullscreen(delay: 5),
                        icon: const Icon(Icons.timer_outlined),
                        label: const Text('延时5秒'),
                      ),
                    ),
                  ],
                ),
                if (_isCapturing) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),

          // 截图列表
          Expanded(
            child: _screenshots.isEmpty
                ? _buildEmptyState(theme)
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 300,
                      childAspectRatio: 1.5,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: _screenshots.length,
                    itemBuilder: (context, index) {
                      final screenshot = _screenshots[index];
                      return _buildScreenshotCard(theme, screenshot);
                    },
                  ),
          ),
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
            Icons.screenshot_outlined,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '还没有截图',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击上方按钮开始截图',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScreenshotCard(ThemeData theme, ScreenshotItem screenshot) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openEditor(screenshot),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    screenshot.imageBytes,
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _formatTime(screenshot.timestamp),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, size: 18),
                    tooltip: '编辑',
                    onPressed: () => _openEditor(screenshot),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save, size: 18),
                    tooltip: '保存',
                    onPressed: () => _saveScreenshot(screenshot),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: '复制',
                    onPressed: () => _copyToClipboard(screenshot),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, size: 18),
                    tooltip: '删除',
                    onPressed: () => _deleteScreenshot(screenshot),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}:'
        '${time.second.toString().padLeft(2, '0')}';
  }
}

class ScreenshotItem {
  final String id;
  Uint8List imageBytes;
  final DateTime timestamp;

  ScreenshotItem({
    required this.id,
    required this.imageBytes,
    required this.timestamp,
  });
}
