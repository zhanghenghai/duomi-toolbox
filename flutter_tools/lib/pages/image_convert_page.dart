import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

class ImageConvertPage extends StatefulWidget {
  const ImageConvertPage({super.key});

  @override
  State<ImageConvertPage> createState() => _ImageConvertPageState();
}

class _ImageConvertPageState extends State<ImageConvertPage> {
  List<File> _files = [];
  String _targetFormat = 'png';
  String _outputDir = '';
  bool _isProcessing = false;
  int _processed = 0;

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (result != null) {
      setState(() => _files = result.paths.map((p) => File(p!)).toList());
    }
  }

  Future<void> _selectOutputDir() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result != null) {
      setState(() => _outputDir = result);
    }
  }

  Future<void> _convert() async {
    if (_files.isEmpty || _outputDir.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请选择图片和输出目录')),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _processed = 0;
    });

    for (final file in _files) {
      try {
        final bytes = await file.readAsBytes();
        final image = img.decodeImage(bytes);
        
        if (image != null) {
          Uint8List output;
          switch (_targetFormat) {
            case 'jpg':
              output = Uint8List.fromList(img.encodeJpg(image, quality: 90));
              break;
            case 'png':
              output = Uint8List.fromList(img.encodePng(image));
              break;
            case 'bmp':
              output = Uint8List.fromList(img.encodeBmp(image));
              break;
            case 'gif':
              output = Uint8List.fromList(img.encodeGif(image));
              break;
            default:
              output = Uint8List.fromList(img.encodePng(image));
          }
          
          final name = file.path.split(Platform.pathSeparator).last;
          final baseName = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
          final outputPath = '$_outputDir${Platform.pathSeparator}$baseName.$_targetFormat';
          await File(outputPath).writeAsBytes(output);
        }
      } catch (e) {
        debugPrint('转换失败: $e');
      }
      setState(() => _processed++);
    }

    setState(() => _isProcessing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('转换完成: $_processed/${_files.length}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片格式转换'),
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
                          label: Text('选择图片 (${_files.length})'),
                        ),
                        const SizedBox(width: 16),
                        OutlinedButton.icon(
                          onPressed: _isProcessing ? null : _selectOutputDir,
                          icon: const Icon(Icons.folder_open),
                          label: Text(_outputDir.isEmpty ? '选择输出目录' : '输出目录已选'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Text('转换为: '),
                        const SizedBox(width: 16),
                        ChoiceChip(
                          label: const Text('PNG'),
                          selected: _targetFormat == 'png',
                          onSelected: _isProcessing ? null : (_) => setState(() => _targetFormat = 'png'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('JPG'),
                          selected: _targetFormat == 'jpg',
                          onSelected: _isProcessing ? null : (_) => setState(() => _targetFormat = 'jpg'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('BMP'),
                          selected: _targetFormat == 'bmp',
                          onSelected: _isProcessing ? null : (_) => setState(() => _targetFormat = 'bmp'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('GIF'),
                          selected: _targetFormat == 'gif',
                          onSelected: _isProcessing ? null : (_) => setState(() => _targetFormat = 'gif'),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _isProcessing || _files.isEmpty ? null : _convert,
                          icon: _isProcessing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.transform),
                          label: Text(_isProcessing ? '转换中 $_processed/${_files.length}' : '开始转换'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _files.isEmpty
                  ? Center(child: Text('选择图片开始转换', style: theme.textTheme.titleMedium))
                  : ListView.builder(
                      itemCount: _files.length,
                      itemBuilder: (context, index) {
                        final file = _files[index];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.image),
                            title: Text(file.path.split(Platform.pathSeparator).last),
                            trailing: index < _processed
                                ? const Icon(Icons.check_circle, color: Colors.green)
                                : null,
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
