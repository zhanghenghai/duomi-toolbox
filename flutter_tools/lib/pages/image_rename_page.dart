import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class ImageRenamePage extends StatefulWidget {
  const ImageRenamePage({super.key});

  @override
  State<ImageRenamePage> createState() => _ImageRenamePageState();
}

class _ImageRenamePageState extends State<ImageRenamePage> {
  List<File> _files = [];
  final TextEditingController _prefixController = TextEditingController(text: 'IMG_');
  int _startNumber = 1;
  int _digits = 3;
  bool _isProcessing = false;

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (result != null) {
      setState(() => _files = result.paths.map((p) => File(p!)).toList());
    }
  }

  String _getNewName(int index, String ext) {
    final num = (_startNumber + index).toString().padLeft(_digits, '0');
    return '${_prefixController.text}$num.$ext';
  }

  Future<void> _rename() async {
    if (_files.isEmpty) return;

    setState(() => _isProcessing = true);

    int success = 0;
    for (var i = 0; i < _files.length; i++) {
      try {
        final file = _files[i];
        final ext = file.path.split('.').last;
        final dir = file.parent.path;
        final newPath = '$dir${Platform.pathSeparator}${_getNewName(i, ext)}';
        await file.rename(newPath);
        success++;
      } catch (e) {
        debugPrint('重命名失败: $e');
      }
    }

    setState(() {
      _isProcessing = false;
      _files = [];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('重命名完成: $success 个文件')),
    );
  }

  @override
  void dispose() {
    _prefixController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片批量重命名'),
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
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        SizedBox(
                          width: 150,
                          child: TextField(
                            controller: _prefixController,
                            decoration: const InputDecoration(
                              labelText: '前缀',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            decoration: const InputDecoration(
                              labelText: '起始数字',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            controller: TextEditingController(text: '$_startNumber'),
                            onChanged: (v) => setState(() => _startNumber = int.tryParse(v) ?? 1),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            decoration: const InputDecoration(
                              labelText: '位数',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            controller: TextEditingController(text: '$_digits'),
                            onChanged: (v) => setState(() => _digits = int.tryParse(v) ?? 3),
                          ),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _isProcessing || _files.isEmpty ? null : _rename,
                          icon: const Icon(Icons.drive_file_rename_outline),
                          label: const Text('开始重命名'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('预览', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Expanded(
              child: _files.isEmpty
                  ? Center(child: Text('选择图片开始', style: theme.textTheme.bodyLarge))
                  : ListView.builder(
                      itemCount: _files.length,
                      itemBuilder: (context, index) {
                        final file = _files[index];
                        final oldName = file.path.split(Platform.pathSeparator).last;
                        final ext = oldName.split('.').last;
                        final newName = _getNewName(index, ext);

                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.image),
                            title: Text(oldName),
                            subtitle: Text('→ $newName', style: TextStyle(color: theme.colorScheme.primary)),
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
