import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Base64ToImagePage extends StatefulWidget {
  const Base64ToImagePage({super.key});

  @override
  State<Base64ToImagePage> createState() => _Base64ToImagePageState();
}

class _Base64ToImagePageState extends State<Base64ToImagePage> {
  final TextEditingController _base64InputController = TextEditingController();
  Uint8List? _decodedBytes;
  String _decodeError = '';

  @override
  void dispose() {
    _base64InputController.dispose();
    super.dispose();
  }

  void _decodeBase64() {
    setState(() {
      _decodeError = '';
      _decodedBytes = null;
    });

    String input = _base64InputController.text.trim();
    if (input.isEmpty) {
      setState(() => _decodeError = '请输入Base64字符串');
      return;
    }

    // Remove data URI scheme if present
    if (input.contains(',')) {
      input = input.split(',').last;
    }

    // Remove whitespace
    input = input.replaceAll(RegExp(r'\s+'), '');

    try {
      final bytes = base64.decode(input);
      setState(() {
        _decodedBytes = bytes;
      });
    } catch (e) {
      setState(() => _decodeError = '解码失败: 无效的Base64字符串');
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _base64InputController.text = data!.text!;
      _decodeBase64();
    }
  }

  Future<void> _saveImage() async {
    if (_decodedBytes == null) return;

    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存图片',
        fileName: 'image.${_guessExtension(_decodedBytes!)}',
      );

      if (outputPath == null) return;

      final file = File(outputPath);
      await file.writeAsBytes(_decodedBytes!);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('图片已保存到: $outputPath')),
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

  String _guessExtension(Uint8List bytes) {
    if (bytes.length < 4) return 'png';
    // Simple magic number check
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return 'png';
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) return 'jpg';
    if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) return 'gif';
    if (bytes[0] == 0x42 && bytes[1] == 0x4D) return 'bmp';
    return 'png'; // Default
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Base64 转图片'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Base64 字符串', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: _pasteFromClipboard,
                          icon: const Icon(Icons.paste, size: 18),
                          label: const Text('粘贴'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            _base64InputController.clear();
                            setState(() {
                              _decodedBytes = null;
                              _decodeError = '';
                            });
                          },
                          icon: const Icon(Icons.clear, size: 18),
                          label: const Text('清空'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _base64InputController,
                      decoration: const InputDecoration(
                        hintText: '粘贴 Base64 字符串 (支持带 data:image... 前缀)',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 8,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _decodeBase64,
                      icon: const Icon(Icons.refresh),
                      label: const Text('转换为图片'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_decodeError.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _decodeError,
                        style: TextStyle(color: theme.colorScheme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            if (_decodedBytes != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('图片预览', style: theme.textTheme.titleMedium),
                          const Spacer(),
                          Chip(label: Text('大小: ${_formatFileSize(_decodedBytes!.length)}')),
                          const SizedBox(width: 8),
                          Chip(label: Text('格式: ${_guessExtension(_decodedBytes!).toUpperCase()}')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Container(
                          constraints: const BoxConstraints(maxHeight: 300),
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(_decodedBytes!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saveImage,
                        icon: const Icon(Icons.save),
                        label: const Text('保存图片'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
