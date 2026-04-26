import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';

class ImageInfoPage extends StatefulWidget {
  const ImageInfoPage({super.key});

  @override
  State<ImageInfoPage> createState() => _ImageInfoPageState();
}

class _ImageInfoPageState extends State<ImageInfoPage> {
  File? _file;
  Map<String, String> _info = {};
  bool _isLoading = false;

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      setState(() {
        _file = File(result.files.single.path!);
        _isLoading = true;
      });
      await _loadInfo();
    }
  }

  Future<void> _loadInfo() async {
    if (_file == null) return;

    try {
      final stat = await _file!.stat();
      final bytes = await _file!.readAsBytes();
      final image = img.decodeImage(bytes);

      final info = <String, String>{
        '文件名': _file!.path.split(Platform.pathSeparator).last,
        '文件路径': _file!.path,
        '文件大小': _formatSize(stat.size),
        '修改时间': '${stat.modified}',
      };

      if (image != null) {
        info['图片宽度'] = '${image.width} px';
        info['图片高度'] = '${image.height} px';
        info['分辨率'] = '${image.width} x ${image.height}';
        info['像素数量'] = '${(image.width * image.height / 1000000).toStringAsFixed(2)} MP';
        info['色彩通道'] = '${image.numChannels}';
        
        final ext = _file!.path.split('.').last.toLowerCase();
        info['文件格式'] = ext.toUpperCase();
      }

      setState(() {
        _info = info;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _info = {'错误': e.toString()};
        _isLoading = false;
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }

  void _copyInfo() {
    final text = _info.entries.map((e) => '${e.key}: ${e.value}').join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片信息'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // 图片预览
            Expanded(
              child: Card(
                child: _file == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.image, size: 64, color: theme.colorScheme.outline),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _pickImage,
                              icon: const Icon(Icons.add_photo_alternate),
                              label: const Text('选择图片'),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(16),
                        child: Image.file(_file!, fit: BoxFit.contain),
                      ),
              ),
            ),
            const SizedBox(width: 16),
            // 信息面板
            SizedBox(
              width: 350,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('图片信息', style: theme.textTheme.titleMedium),
                          const Spacer(),
                          if (_file != null)
                            IconButton(
                              icon: const Icon(Icons.refresh),
                              onPressed: _pickImage,
                              tooltip: '选择其他图片',
                            ),
                          if (_info.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.copy),
                              onPressed: _copyInfo,
                              tooltip: '复制信息',
                            ),
                        ],
                      ),
                      const Divider(),
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : _info.isEmpty
                                ? Center(child: Text('选择图片查看信息', style: theme.textTheme.bodyLarge))
                                : ListView(
                                    children: _info.entries.map((e) => Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(
                                            width: 80,
                                            child: Text(
                                              e.key,
                                              style: TextStyle(
                                                color: theme.colorScheme.outline,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: SelectableText(
                                              e.value,
                                              style: const TextStyle(fontFamily: 'monospace'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )).toList(),
                                  ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
