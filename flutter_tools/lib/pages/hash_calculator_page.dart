import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

class HashCalculatorPage extends StatefulWidget {
  const HashCalculatorPage({super.key});

  @override
  State<HashCalculatorPage> createState() => _HashCalculatorPageState();
}

class _HashCalculatorPageState extends State<HashCalculatorPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _hmacKeyController = TextEditingController();
  final TextEditingController _compareController = TextEditingController();
  
  Map<String, String> _hashes = {};
  String? _selectedFilePath;
  Map<String, String> _fileHashes = {};
  bool _isCalculating = false;
  bool _uppercase = false;

  final List<String> _hashTypes = ['MD5', 'SHA-1', 'SHA-224', 'SHA-256', 'SHA-384', 'SHA-512'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _textController.text = 'Hello, World!';
    _calculateTextHash();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _textController.dispose();
    _hmacKeyController.dispose();
    _compareController.dispose();
    super.dispose();
  }

  void _calculateTextHash() {
    final text = _textController.text;
    final bytes = utf8.encode(text);
    final hmacKey = _hmacKeyController.text;

    setState(() {
      _hashes = {
        'MD5': _formatHash(md5.convert(bytes).toString()),
        'SHA-1': _formatHash(sha1.convert(bytes).toString()),
        'SHA-224': _formatHash(sha224.convert(bytes).toString()),
        'SHA-256': _formatHash(sha256.convert(bytes).toString()),
        'SHA-384': _formatHash(sha384.convert(bytes).toString()),
        'SHA-512': _formatHash(sha512.convert(bytes).toString()),
      };

      if (hmacKey.isNotEmpty) {
        final keyBytes = utf8.encode(hmacKey);
        _hashes['HMAC-MD5'] = _formatHash(Hmac(md5, keyBytes).convert(bytes).toString());
        _hashes['HMAC-SHA1'] = _formatHash(Hmac(sha1, keyBytes).convert(bytes).toString());
        _hashes['HMAC-SHA256'] = _formatHash(Hmac(sha256, keyBytes).convert(bytes).toString());
      }
    });
  }

  Future<void> _calculateFileHash() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();

      if (result != null && result.files.single.path != null) {
        setState(() {
          _isCalculating = true;
          _selectedFilePath = result.files.single.name;
          _fileHashes = {};
        });

        final file = File(result.files.single.path!);
        final bytes = await file.readAsBytes();

        setState(() {
          _fileHashes = {
            'MD5': _formatHash(md5.convert(bytes).toString()),
            'SHA-1': _formatHash(sha1.convert(bytes).toString()),
            'SHA-224': _formatHash(sha224.convert(bytes).toString()),
            'SHA-256': _formatHash(sha256.convert(bytes).toString()),
            'SHA-384': _formatHash(sha384.convert(bytes).toString()),
            'SHA-512': _formatHash(sha512.convert(bytes).toString()),
          };
          _isCalculating = false;
        });
      }
    } catch (e) {
      setState(() => _isCalculating = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('文件读取失败: $e')),
        );
      }
    }
  }

  String _formatHash(String hash) {
    return _uppercase ? hash.toUpperCase() : hash.toLowerCase();
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  bool _compareHash(String hash1, String hash2) {
    return hash1.toLowerCase() == hash2.toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('哈希计算器'),
        centerTitle: true,
        actions: [
          FilterChip(
            label: const Text('大写'),
            selected: _uppercase,
            onSelected: (value) {
              setState(() {
                _uppercase = value;
                if (_hashes.isNotEmpty) _calculateTextHash();
                if (_fileHashes.isNotEmpty) {
                  _fileHashes = _fileHashes.map((key, value) => 
                    MapEntry(key, _formatHash(value)));
                }
              });
            },
          ),
          const SizedBox(width: 16),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '文本哈希', icon: Icon(Icons.text_fields)),
            Tab(text: '文件哈希', icon: Icon(Icons.file_present)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTextHashTab(theme),
          _buildFileHashTab(theme),
        ],
      ),
    );
  }

  Widget _buildTextHashTab(ThemeData theme) {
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
                  Text('输入文本', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: '输入要计算哈希的文本...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 5,
                    onChanged: (value) => _calculateTextHash(),
                  ),
                  const SizedBox(height: 16),
                  Text('HMAC 密钥 (可选)', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _hmacKeyController,
                    decoration: const InputDecoration(
                      hintText: '输入HMAC密钥...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.key),
                    ),
                    onChanged: (value) => _calculateTextHash(),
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
                  Text('哈希结果', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  ..._hashes.entries.map((entry) => _buildHashItem(theme, entry.key, entry.value)),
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
                  Text('哈希对比', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _compareController,
                    decoration: const InputDecoration(
                      hintText: '粘贴哈希值进行对比...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.compare_arrows),
                    ),
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                  if (_compareController.text.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ..._hashes.entries.map((entry) {
                      final isMatch = _compareHash(entry.value, _compareController.text);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMatch 
                            ? theme.colorScheme.primaryContainer 
                            : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isMatch ? Icons.check_circle : Icons.cancel,
                              color: isMatch 
                                ? theme.colorScheme.primary 
                                : theme.colorScheme.onSurface.withOpacity(0.5),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${entry.key}: ${isMatch ? "匹配" : "不匹配"}',
                              style: TextStyle(
                                fontWeight: isMatch ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileHashTab(ThemeData theme) {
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
                  Text('选择文件', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isCalculating ? null : _calculateFileHash,
                    icon: _isCalculating 
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open),
                    label: Text(_isCalculating ? '计算中...' : '选择文件'),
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
          if (_fileHashes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('文件哈希值', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ..._fileHashes.entries.map((entry) => _buildHashItem(theme, entry.key, entry.value)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHashItem(ThemeData theme, String type, String hash) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  type,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => _copyToClipboard(hash),
                tooltip: '复制',
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            hash,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
