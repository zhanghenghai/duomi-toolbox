import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:math';

class UuidGeneratorPage extends StatefulWidget {
  const UuidGeneratorPage({super.key});

  @override
  State<UuidGeneratorPage> createState() => _UuidGeneratorPageState();
}

class _UuidGeneratorPageState extends State<UuidGeneratorPage> {
  final TextEditingController _namespaceController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _countController = TextEditingController(text: '10');
  
  String _currentUuid = '';
  List<String> _batchUuids = [];
  String _selectedVersion = 'v4';
  bool _uppercase = false;
  bool _withHyphens = true;

  final List<String> _versions = ['v1', 'v4', 'v5'];
  final Random _random = Random.secure();

  @override
  void initState() {
    super.initState();
    _generateUuid();
  }

  @override
  void dispose() {
    _namespaceController.dispose();
    _nameController.dispose();
    _countController.dispose();
    super.dispose();
  }

  void _generateUuid() {
    String uuid;
    
    switch (_selectedVersion) {
      case 'v1':
        uuid = _generateUuidV1();
        break;
      case 'v4':
        uuid = _generateUuidV4();
        break;
      case 'v5':
        uuid = _generateUuidV5();
        break;
      default:
        uuid = _generateUuidV4();
    }

    setState(() {
      _currentUuid = _formatUuid(uuid);
    });
  }

  String _generateUuidV1() {
    // 简化的 UUID v1 实现（基于时间戳和随机数）
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final clockSeq = _random.nextInt(0x3FFF);
    final node = List.generate(6, (_) => _random.nextInt(256));
    
    final timeLow = timestamp & 0xFFFFFFFF;
    final timeMid = (timestamp >> 32) & 0xFFFF;
    final timeHi = ((timestamp >> 48) & 0x0FFF) | 0x1000; // Version 1
    
    return '${timeLow.toRadixString(16).padLeft(8, '0')}'
           '${timeMid.toRadixString(16).padLeft(4, '0')}'
           '${timeHi.toRadixString(16).padLeft(4, '0')}'
           '${((clockSeq & 0x3FFF) | 0x8000).toRadixString(16).padLeft(4, '0')}'
           '${node.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
  }

  String _generateUuidV4() {
    // UUID v4 (随机)
    final bytes = List.generate(16, (_) => _random.nextInt(256));
    
    // 设置版本 (4) 和变体位
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String _generateUuidV5() {
    // UUID v5 (基于 SHA-1 哈希)
    final namespace = _namespaceController.text.isEmpty 
      ? '6ba7b810-9dad-11d1-80b4-00c04fd430c8' // DNS namespace
      : _namespaceController.text;
    final name = _nameController.text.isEmpty ? 'example.com' : _nameController.text;
    
    final input = '$namespace$name';
    final hash = sha1.convert(utf8.encode(input));
    final bytes = hash.bytes.sublist(0, 16);
    
    // 设置版本 (5) 和变体位
    bytes[6] = (bytes[6] & 0x0F) | 0x50;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String _formatUuid(String uuid) {
    String formatted = uuid;
    
    if (_withHyphens && uuid.length == 32) {
      formatted = '${uuid.substring(0, 8)}-${uuid.substring(8, 12)}-'
                  '${uuid.substring(12, 16)}-${uuid.substring(16, 20)}-'
                  '${uuid.substring(20)}';
    }
    
    return _uppercase ? formatted.toUpperCase() : formatted.toLowerCase();
  }

  void _generateBatch() {
    final count = int.tryParse(_countController.text) ?? 10;
    final uuids = <String>[];
    
    for (int i = 0; i < count; i++) {
      String uuid;
      switch (_selectedVersion) {
        case 'v1':
          uuid = _generateUuidV1();
          break;
        case 'v4':
          uuid = _generateUuidV4();
          break;
        case 'v5':
          uuid = _generateUuidV5();
          break;
        default:
          uuid = _generateUuidV4();
      }
      uuids.add(_formatUuid(uuid));
    }
    
    setState(() {
      _batchUuids = uuids;
    });
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  void _copyAllBatch() {
    final text = _batchUuids.join('\n');
    _copyToClipboard(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('UUID/GUID 生成器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('UUID 版本说明'),
                  content: const SingleChildScrollView(
                    child: Text(
                      'UUID v1 (时间戳):\n'
                      '基于时间戳和MAC地址生成，包含时间信息。\n\n'
                      'UUID v4 (随机):\n'
                      '完全随机生成，最常用的版本。\n\n'
                      'UUID v5 (SHA-1):\n'
                      '基于命名空间和名称的SHA-1哈希生成，相同输入产生相同UUID。\n\n'
                      '格式：\n'
                      'xxxxxxxx-xxxx-Mxxx-Nxxx-xxxxxxxxxxxx\n'
                      'M = 版本号 (1, 4, 5)\n'
                      'N = 变体位 (8, 9, a, b)',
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 版本选择和选项
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UUID 版本', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'v1', label: Text('v1 (时间)')),
                        ButtonSegment(value: 'v4', label: Text('v4 (随机)')),
                        ButtonSegment(value: 'v5', label: Text('v5 (SHA-1)')),
                      ],
                      selected: {_selectedVersion},
                      onSelectionChanged: (Set<String> newSelection) {
                        setState(() {
                          _selectedVersion = newSelection.first;
                          _generateUuid();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('大写'),
                          selected: _uppercase,
                          onSelected: (value) {
                            setState(() {
                              _uppercase = value;
                              _generateUuid();
                              if (_batchUuids.isNotEmpty) _generateBatch();
                            });
                          },
                        ),
                        FilterChip(
                          label: const Text('带连字符'),
                          selected: _withHyphens,
                          onSelected: (value) {
                            setState(() {
                              _withHyphens = value;
                              _generateUuid();
                              if (_batchUuids.isNotEmpty) _generateBatch();
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // UUID v5 参数
            if (_selectedVersion == 'v5') ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('v5 参数', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _namespaceController,
                        decoration: const InputDecoration(
                          labelText: '命名空间 (可选)',
                          hintText: '默认使用 DNS 命名空间',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => _generateUuid(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: '名称',
                          hintText: '例如：example.com',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => _generateUuid(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 当前生成的 UUID
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('生成的 UUID', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.refresh),
                          onPressed: _generateUuid,
                          tooltip: '重新生成',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _currentUuid,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy),
                            onPressed: () => _copyToClipboard(_currentUuid),
                            tooltip: '复制',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 批量生成
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('批量生成', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _countController,
                            decoration: const InputDecoration(
                              labelText: '数量',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.numbers),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: _generateBatch,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('生成'),
                        ),
                      ],
                    ),
                    if (_batchUuids.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text('生成了 ${_batchUuids.length} 个 UUID', 
                            style: theme.textTheme.bodySmall),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _copyAllBatch,
                            icon: const Icon(Icons.copy_all, size: 18),
                            label: const Text('复制全部'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 300,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: ListView.builder(
                          itemCount: _batchUuids.length,
                          itemBuilder: (context, index) {
                            final uuid = _batchUuids[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    '${index + 1}.',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SelectableText(
                                      uuid,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.copy, size: 16),
                                    onPressed: () => _copyToClipboard(uuid),
                                    tooltip: '复制',
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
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
