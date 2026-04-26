import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class ImageBrowserPage extends StatefulWidget {
  const ImageBrowserPage({super.key});

  @override
  State<ImageBrowserPage> createState() => _ImageBrowserPageState();
}

class _ImageBrowserPageState extends State<ImageBrowserPage> {
  List<File> _images = [];
  int _currentIndex = 0;
  double _scale = 1.0;

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );

    if (result != null) {
      setState(() {
        _images = result.paths.map((p) => File(p!)).toList();
        _currentIndex = 0;
        _scale = 1.0;
      });
    }
  }

  Future<void> _pickFolder() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result != null) {
      final dir = Directory(result);
      final files = <File>[];
      await for (final entity in dir.list()) {
        if (entity is File) {
          final ext = entity.path.split('.').last.toLowerCase();
          if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(ext)) {
            files.add(entity);
          }
        }
      }
      setState(() {
        _images = files;
        _currentIndex = 0;
        _scale = 1.0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片查看器'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 工具栏
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('选择图片'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _pickFolder,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('选择文件夹'),
                ),
                const Spacer(),
                if (_images.isNotEmpty) ...[
                  IconButton(
                    icon: const Icon(Icons.zoom_out),
                    onPressed: () => setState(() => _scale = (_scale - 0.2).clamp(0.1, 5.0)),
                  ),
                  Text('${(_scale * 100).toInt()}%'),
                  IconButton(
                    icon: const Icon(Icons.zoom_in),
                    onPressed: () => setState(() => _scale = (_scale + 0.2).clamp(0.1, 5.0)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.fit_screen),
                    onPressed: () => setState(() => _scale = 1.0),
                    tooltip: '适应窗口',
                  ),
                ],
              ],
            ),
          ),
          // 图片显示
          Expanded(
            child: _images.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image, size: 64, color: theme.colorScheme.outline),
                        const SizedBox(height: 16),
                        Text('选择图片开始查看', style: theme.textTheme.titleMedium),
                      ],
                    ),
                  )
                : InteractiveViewer(
                    minScale: 0.1,
                    maxScale: 5.0,
                    child: Center(
                      child: Transform.scale(
                        scale: _scale,
                        child: Image.file(
                          _images[_currentIndex],
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 64),
                        ),
                      ),
                    ),
                  ),
          ),
          // 缩略图导航
          if (_images.isNotEmpty)
            Container(
              height: 100,
              padding: const EdgeInsets.all(8),
              color: theme.colorScheme.surfaceContainerHighest,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios),
                    onPressed: _currentIndex > 0 
                        ? () => setState(() => _currentIndex--) 
                        : null,
                  ),
                  Expanded(
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _images.length,
                      itemBuilder: (context, index) {
                        final isSelected = index == _currentIndex;
                        return GestureDetector(
                          onTap: () => setState(() => _currentIndex = index),
                          child: Container(
                            width: 80,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: isSelected ? theme.colorScheme.primary : Colors.transparent,
                                width: 3,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.file(
                                _images[index],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios),
                    onPressed: _currentIndex < _images.length - 1 
                        ? () => setState(() => _currentIndex++) 
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Text('${_currentIndex + 1} / ${_images.length}'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
