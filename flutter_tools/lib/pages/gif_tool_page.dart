import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class GifToolPage extends StatefulWidget {
  const GifToolPage({super.key});

  @override
  State<GifToolPage> createState() => _GifToolPageState();
}

class _GifToolPageState extends State<GifToolPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GIF工具'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'GIF拆帧', icon: Icon(Icons.burst_mode)),
            Tab(text: '合成GIF', icon: Icon(Icons.gif)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _GifSplitTab(),
          _GifCreateTab(),
        ],
      ),
    );
  }
}

// GIF拆帧标签页
class _GifSplitTab extends StatefulWidget {
  const _GifSplitTab();

  @override
  State<_GifSplitTab> createState() => _GifSplitTabState();
}

class _GifSplitTabState extends State<_GifSplitTab> {
  Uint8List? _gifBytes;
  String? _fileName;
  List<img.Image> _frames = [];
  int _selectedFrameIndex = 0;
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_gifBytes == null) {
      return _buildEmptyState(theme);
    }

    return Row(
      children: [
        // 左侧：帧列表
        SizedBox(
          width: 180,
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text('帧列表', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      Text('${_frames.length}帧', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: _frames.length,
                    itemBuilder: (context, index) {
                      final isSelected = index == _selectedFrameIndex;
                      return ListTile(
                        dense: true,
                        selected: isSelected,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isSelected ? theme.colorScheme.primary : theme.colorScheme.outline,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.memory(
                              Uint8List.fromList(img.encodePng(_frames[index])),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        title: Text('帧 ${index + 1}'),
                        subtitle: Text('${_frames[index].width}×${_frames[index].height}'),
                        onTap: () => setState(() => _selectedFrameIndex = index),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // 右侧：预览和操作
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // 预览
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('帧 ${_selectedFrameIndex + 1} 预览', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          Expanded(
                            child: Center(
                              child: _frames.isNotEmpty
                                  ? Image.memory(
                                      Uint8List.fromList(img.encodePng(_frames[_selectedFrameIndex])),
                                      fit: BoxFit.contain,
                                    )
                                  : const Text('无帧数据'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 操作按钮
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickGif,
                        icon: const Icon(Icons.folder_open),
                        label: const Text('选择GIF'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _frames.isNotEmpty ? _saveCurrentFrame : null,
                        icon: const Icon(Icons.save),
                        label: const Text('保存当前帧'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _frames.isNotEmpty ? _saveAllFrames : null,
                        icon: const Icon(Icons.save_alt),
                        label: const Text('保存所有帧'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.burst_mode,
            size: 100,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 24),
          Text(
            '选择GIF文件进行拆帧',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickGif,
            icon: const Icon(Icons.folder_open),
            label: const Text('选择GIF'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickGif() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gif'],
      );

      if (result != null && result.files.single.path != null) {
        setState(() => _isProcessing = true);
        
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        
        // 解码GIF
        final decoder = img.GifDecoder();
        final animation = decoder.decode(bytes);
        if (animation == null || animation.frames.isEmpty) {
          _showError('无法解析GIF');
          return;
        }

        setState(() {
          _gifBytes = bytes;
          _fileName = result.files.single.name;
          _frames = animation.frames.map((f) => f).toList();
          _selectedFrameIndex = 0;
        });
      }
    } catch (e) {
      _showError('加载失败: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveCurrentFrame() async {
    if (_frames.isEmpty) return;
    
    try {
      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'frame';
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存帧',
        fileName: '${baseName}_frame_${_selectedFrameIndex + 1}.png',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.png')) {
        outputPath += '.png';
      }

      final file = File(outputPath);
      await file.writeAsBytes(img.encodePng(_frames[_selectedFrameIndex]));

      _showSuccess('已保存');
    } catch (e) {
      _showError('保存失败: $e');
    }
  }

  Future<void> _saveAllFrames() async {
    if (_frames.isEmpty) return;
    
    try {
      String? outputDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择保存目录',
      );

      if (outputDir == null) return;

      final baseName = _fileName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'frame';
      
      for (int i = 0; i < _frames.length; i++) {
        final file = File('$outputDir/${baseName}_frame_${i + 1}.png');
        await file.writeAsBytes(img.encodePng(_frames[i]));
      }

      _showSuccess('已保存${_frames.length}帧到: $outputDir');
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

// 合成GIF标签页
class _GifCreateTab extends StatefulWidget {
  const _GifCreateTab();

  @override
  State<_GifCreateTab> createState() => _GifCreateTabState();
}

class _GifCreateTabState extends State<_GifCreateTab> {
  final List<File> _imageFiles = [];
  final List<Uint8List> _imageBytesCache = [];
  int _frameDelay = 100;  // ms
  bool _loop = true;
  bool _isProcessing = false;
  Uint8List? _previewGif;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        // 左侧：图片列表
        SizedBox(
          width: 200,
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text('图片列表', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.add, size: 20),
                        tooltip: '添加图片',
                        onPressed: _addImages,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _imageFiles.isEmpty
                      ? Center(
                          child: Text(
                            '点击上方按钮添加图片',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ReorderableListView.builder(
                          itemCount: _imageFiles.length,
                          onReorder: _reorderImages,
                          itemBuilder: (context, index) {
                            return ListTile(
                              key: ValueKey(_imageFiles[index].path),
                              dense: true,
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  border: Border.all(color: theme.colorScheme.outline),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: _imageBytesCache.length > index
                                      ? Image.memory(
                                          _imageBytesCache[index],
                                          fit: BoxFit.cover,
                                        )
                                      : const Icon(Icons.image),
                                ),
                              ),
                              title: Text(
                                '${index + 1}. ${_imageFiles[index].path.split(RegExp(r'[\\/]')).last}',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.close, size: 16),
                                onPressed: () => _removeImage(index),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: OutlinedButton.icon(
                    onPressed: _imageFiles.isNotEmpty ? _clearImages : null,
                    icon: const Icon(Icons.clear_all, size: 18),
                    label: const Text('清空'),
                  ),
                ),
              ],
            ),
          ),
        ),
        
        // 右侧：设置和预览
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // 设置
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('GIF设置', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Text('帧延迟:'),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Slider(
                                value: _frameDelay.toDouble(),
                                min: 20,
                                max: 1000,
                                divisions: 49,
                                label: '$_frameDelay ms',
                                onChanged: (v) => setState(() => _frameDelay = v.round()),
                              ),
                            ),
                            SizedBox(
                              width: 80,
                              child: Text(
                                '$_frameDelay ms',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Text('循环播放:'),
                            const SizedBox(width: 16),
                            Switch(
                              value: _loop,
                              onChanged: (v) => setState(() => _loop = v),
                            ),
                            Text(_loop ? '是' : '否'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '提示: 可拖动左侧列表调整帧顺序',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 预览
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                              child: _previewGif != null
                                  ? Image.memory(
                                      _previewGif!,
                                      fit: BoxFit.contain,
                                    )
                                  : Text(
                                      _imageFiles.isEmpty
                                          ? '添加图片后生成预览'
                                          : '点击"生成预览"查看效果',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // 操作按钮
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _imageFiles.length >= 2 && !_isProcessing
                            ? _generatePreview
                            : null,
                        icon: const Icon(Icons.preview),
                        label: const Text('生成预览'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _imageFiles.length >= 2 && !_isProcessing
                            ? _saveGif
                            : null,
                        icon: const Icon(Icons.save),
                        label: const Text('保存GIF'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _addImages() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
      );

      if (result != null) {
        for (final file in result.files) {
          if (file.path != null) {
            final f = File(file.path!);
            final bytes = await f.readAsBytes();
            setState(() {
              _imageFiles.add(f);
              _imageBytesCache.add(bytes);
            });
          }
        }
      }
    } catch (e) {
      _showError('添加失败: $e');
    }
  }

  void _removeImage(int index) {
    setState(() {
      _imageFiles.removeAt(index);
      _imageBytesCache.removeAt(index);
      _previewGif = null;
    });
  }

  void _clearImages() {
    setState(() {
      _imageFiles.clear();
      _imageBytesCache.clear();
      _previewGif = null;
    });
  }

  void _reorderImages(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final file = _imageFiles.removeAt(oldIndex);
      final bytes = _imageBytesCache.removeAt(oldIndex);
      _imageFiles.insert(newIndex, file);
      _imageBytesCache.insert(newIndex, bytes);
      _previewGif = null;
    });
  }

  Future<Uint8List?> _createGif() async {
    if (_imageFiles.length < 2) return null;
    
    try {
      List<img.Image> frames = [];
      int? targetWidth;
      int? targetHeight;
      
      // 解码所有图片
      for (final bytes in _imageBytesCache) {
        final image = img.decodeImage(bytes);
        if (image != null) {
          targetWidth ??= image.width;
          targetHeight ??= image.height;
          
          // 调整所有帧到相同尺寸
          if (image.width != targetWidth || image.height != targetHeight) {
            frames.add(img.copyResize(image, width: targetWidth, height: targetHeight));
          } else {
            frames.add(image);
          }
        }
      }
      
      if (frames.isEmpty) return null;
      
      // 创建GIF动画
      final animation = img.GifEncoder();
      animation.repeat = _loop ? 0 : 1;
      
      for (final frame in frames) {
        animation.addFrame(frame, duration: _frameDelay ~/ 10);
      }
      
      return Uint8List.fromList(animation.finish()!);
    } catch (e) {
      _showError('生成失败: $e');
      return null;
    }
  }

  Future<void> _generatePreview() async {
    setState(() => _isProcessing = true);
    
    try {
      final gif = await _createGif();
      setState(() => _previewGif = gif);
      
      if (gif != null) {
        _showSuccess('预览生成完成');
      }
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveGif() async {
    setState(() => _isProcessing = true);
    
    try {
      final gif = await _createGif();
      if (gif == null) {
        _showError('生成GIF失败');
        return;
      }
      
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存GIF',
        fileName: 'animation.gif',
      );

      if (outputPath == null) return;
      if (!outputPath.toLowerCase().endsWith('.gif')) {
        outputPath += '.gif';
      }

      final file = File(outputPath);
      await file.writeAsBytes(gif);

      _showSuccess('已保存到: $outputPath');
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
