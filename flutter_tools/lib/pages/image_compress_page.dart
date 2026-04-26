import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

class ImageCompressPage extends StatefulWidget {
  const ImageCompressPage({super.key});

  @override
  State<ImageCompressPage> createState() => _ImageCompressPageState();
}

class _ImageCompressPageState extends State<ImageCompressPage> {
  List<_CompressItem> _items = [];
  int _quality = 80;
  bool _isProcessing = false;
  String _outputDir = '';

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );

    if (result != null) {
      setState(() {
        _items = result.paths.map((p) {
          final file = File(p!);
          return _CompressItem(
            file: file,
            originalSize: file.lengthSync(),
          );
        }).toList();
      });
    }
  }

  Future<void> _selectOutputDir() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result != null) {
      setState(() => _outputDir = result);
    }
  }

  Future<void> _compress() async {
    if (_items.isEmpty || _outputDir.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请选择图片和输出目录')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      try {
        final bytes = await item.file.readAsBytes();
        final image = img.decodeImage(bytes);
        
        if (image != null) {
          final ext = item.file.path.split('.').last.toLowerCase();
          Uint8List compressed;
          
          if (ext == 'png') {
            compressed = Uint8List.fromList(img.encodePng(image, level: 9 - (_quality ~/ 12)));
          } else {
            compressed = Uint8List.fromList(img.encodeJpg(image, quality: _quality));
          }
          
          final outputPath = '$_outputDir${Platform.pathSeparator}${item.file.path.split(Platform.pathSeparator).last}';
          await File(outputPath).writeAsBytes(compressed);
          
          setState(() {
            _items[i] = _CompressItem(
              file: item.file,
              originalSize: item.originalSize,
              compressedSize: compressed.length,
              done: true,
            );
          });
        }
      } catch (e) {
        setState(() {
          _items[i] = _CompressItem(
            file: item.file,
            originalSize: item.originalSize,
            error: e.toString(),
          );
        });
      }
    }

    setState(() => _isProcessing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('压缩完成')),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片压缩'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _isProcessing ? null : _pickImages,
                          icon: const Icon(Icons.add_photo_alternate),
                          label: const Text('选择图片'),
                        ),
                        const SizedBox(width: 16),
                        OutlinedButton.icon(
                          onPressed: _isProcessing ? null : _selectOutputDir,
                          icon: const Icon(Icons.folder_open),
                          label: Text(_outputDir.isEmpty ? '选择输出目录' : '输出: ${_outputDir.split(Platform.pathSeparator).last}'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Text('压缩质量: '),
                        Expanded(
                          child: Slider(
                            value: _quality.toDouble(),
                            min: 10,
                            max: 100,
                            divisions: 9,
                            label: '$_quality%',
                            onChanged: _isProcessing ? null : (v) => setState(() => _quality = v.toInt()),
                          ),
                        ),
                        Text('$_quality%', style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 16),
                        FilledButton.icon(
                          onPressed: _isProcessing || _items.isEmpty ? null : _compress,
                          icon: _isProcessing 
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.compress),
                          label: Text(_isProcessing ? '处理中...' : '开始压缩'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _items.isEmpty
                  ? Center(child: Text('选择图片开始压缩', style: theme.textTheme.titleMedium))
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final saved = item.compressedSize != null 
                            ? item.originalSize - item.compressedSize! 
                            : 0;
                        final percent = item.compressedSize != null 
                            ? (saved / item.originalSize * 100).toStringAsFixed(1)
                            : '0';

                        return Card(
                          child: ListTile(
                            leading: Icon(
                              item.error != null ? Icons.error : (item.done ? Icons.check_circle : Icons.image),
                              color: item.error != null ? Colors.red : (item.done ? Colors.green : null),
                            ),
                            title: Text(item.file.path.split(Platform.pathSeparator).last),
                            subtitle: Text(
                              item.error ?? 
                              (item.done 
                                  ? '${_formatSize(item.originalSize)} → ${_formatSize(item.compressedSize!)} (节省 $percent%)'
                                  : _formatSize(item.originalSize)),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompressItem {
  final File file;
  final int originalSize;
  final int? compressedSize;
  final bool done;
  final String? error;

  _CompressItem({
    required this.file,
    required this.originalSize,
    this.compressedSize,
    this.done = false,
    this.error,
  });
}
