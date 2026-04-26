import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

class Base64ToolPage extends StatefulWidget {
  const Base64ToolPage({super.key});

  @override
  State<Base64ToolPage> createState() => _Base64ToolPageState();
}

class _Base64ToolPageState extends State<Base64ToolPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _encodeInputController = TextEditingController();
  final TextEditingController _decodeInputController = TextEditingController();
  
  String _encodeOutput = '';
  String _decodeOutput = '';
  String _encodeError = '';
  String _decodeError = '';
  bool _urlSafe = false;
  String? _selectedFilePath;
  String? _fileBase64;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _encodeInputController.dispose();
    _decodeInputController.dispose();
    super.dispose();
  }

  void _encode() {
    setState(() {
      _encodeError = '';
      _encodeOutput = '';
    });

    try {
      final input = _encodeInputController.text;
      if (input.isEmpty) {
        setState(() => _encodeError = '请输入要编码的文本');
        return;
      }

      final bytes = utf8.encode(input);
      String encoded = base64.encode(bytes);
      
      if (_urlSafe) {
        encoded = encoded.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
      }

      setState(() => _encodeOutput = encoded);
    } catch (e) {
      setState(() => _encodeError = '编码失败: ${e.toString()}');
    }
  }

  void _decode() {
    setState(() {
      _decodeError = '';
      _decodeOutput = '';
    });

    try {
      String input = _decodeInputController.text.trim();
      if (input.isEmpty) {
        setState(() => _decodeError = '请输入要解码的Base64文本');
        return;
      }

      // 处理URL Safe Base64
      if (_urlSafe) {
        input = input.replaceAll('-', '+').replaceAll('_', '/');
        // 补充缺失的 =
        while (input.length % 4 != 0) {
          input += '=';
        }
      }

      final bytes = base64.decode(input);
      final decoded = utf8.decode(bytes);

      setState(() => _decodeOutput = decoded);
    } catch (e) {
      setState(() => _decodeError = '解码失败: ${e.toString()}');
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();
        final encoded = base64.encode(bytes);

        setState(() {
          _selectedFilePath = result.files.single.name;
          _fileBase64 = encoded;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('文件读取失败: $e')),
      );
    }
  }

  Future<void> _saveFile() async {
    if (_fileBase64 == null) return;

    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存文件',
        fileName: 'decoded_file',
      );

      if (outputPath == null) return;

      final bytes = base64.decode(_fileBase64!);
      final file = File(outputPath);
      await file.writeAsBytes(bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('文件已保存到: $outputPath')),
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

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Base64 编解码'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '编码', icon: Icon(Icons.lock_outline)),
            Tab(text: '解码', icon: Icon(Icons.lock_open)),
            Tab(text: '文件', icon: Icon(Icons.file_present)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildEncodeTab(theme),
          _buildDecodeTab(theme),
          _buildFileTab(theme),
        ],
      ),
    );
  }

  Widget _buildEncodeTab(ThemeData theme) {
    return SingleChildScrollView(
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
                      Text('输入文本', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      FilterChip(
                        label: const Text('URL Safe'),
                        selected: _urlSafe,
                        onSelected: (value) {
                          setState(() => _urlSafe = value);
                          if (_encodeInputController.text.isNotEmpty) {
                            _encode();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _encodeInputController,
                    decoration: const InputDecoration(
                      hintText: '输入要编码的文本...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 8,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _encode,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('编码'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _encodeInputController.clear();
                            setState(() {
                              _encodeOutput = '';
                              _encodeError = '';
                            });
                          },
                          icon: const Icon(Icons.clear),
                          label: const Text('清空'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('编码结果', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      if (_encodeOutput.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () => _copyToClipboard(_encodeOutput),
                          tooltip: '复制',
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_encodeError.isNotEmpty)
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
                              _encodeError,
                              style: TextStyle(color: theme.colorScheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_encodeOutput.isEmpty)
                    Text(
                      '编码结果将显示在这里',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        _encodeOutput,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecodeTab(ThemeData theme) {
    return SingleChildScrollView(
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
                      Text('Base64 文本', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      FilterChip(
                        label: const Text('URL Safe'),
                        selected: _urlSafe,
                        onSelected: (value) {
                          setState(() => _urlSafe = value);
                          if (_decodeInputController.text.isNotEmpty) {
                            _decode();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _decodeInputController,
                    decoration: const InputDecoration(
                      hintText: '输入Base64编码的文本...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 8,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _decode,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('解码'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _decodeInputController.clear();
                            setState(() {
                              _decodeOutput = '';
                              _decodeError = '';
                            });
                          },
                          icon: const Icon(Icons.clear),
                          label: const Text('清空'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('解码结果', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      if (_decodeOutput.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () => _copyToClipboard(_decodeOutput),
                          tooltip: '复制',
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                    )
                  else if (_decodeOutput.isEmpty)
                    Text(
                      '解码结果将显示在这里',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        _decodeOutput,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileTab(ThemeData theme) {
    return SingleChildScrollView(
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
                  Text('文件编码', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('选择文件'),
                  ),
                  if (_selectedFilePath != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.insert_drive_file),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedFilePath!,
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_fileBase64 != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Base64 结果', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () => _copyToClipboard(_fileBase64!),
                          tooltip: '复制',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 200,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _fileBase64!,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '长度: ${_fileBase64!.length} 字符',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
