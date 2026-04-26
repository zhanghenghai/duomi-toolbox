import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class PingToolPage extends StatefulWidget {
  const PingToolPage({super.key});

  @override
  State<PingToolPage> createState() => _PingToolPageState();
}

class _PingToolPageState extends State<PingToolPage> {
  // 固定测试地址（仅公共DNS服务器）
  final List<Map<String, String>> _targets = [
    {'name': '本地回环', 'host': '127.0.0.1'},
    {'name': '国内DNS (114)', 'host': '114.114.114.114'},
    {'name': '国内DNS (阿里)', 'host': '223.5.5.5'},
    {'name': '国内DNS (腾讯)', 'host': '119.29.29.29'},
  ];
  
  int _selectedTarget = 1;
  List<String> _results = [];
  bool _isPinging = false;
  Process? _pingProcess;

  @override
  void dispose() {
    _pingProcess?.kill();
    super.dispose();
  }

  Future<void> _startPing() async {
    final target = _targets[_selectedTarget];
    final host = target['host']!;
    final name = target['name']!;

    setState(() {
      _isPinging = true;
      _results = ['正在测试 $name 的网络连通性...\n'];
    });

    try {
      if (Platform.isWindows) {
        _pingProcess = await Process.start(
          'ping',
          ['-n', '4', host],
          runInShell: true,
        );
      } else {
        _pingProcess = await Process.start(
          'ping',
          ['-c', '4', host],
        );
      }

      _pingProcess!.stdout.transform(const SystemEncoding().decoder).listen((data) {
        setState(() => _results.add(data));
      });

      _pingProcess!.stderr.transform(const SystemEncoding().decoder).listen((data) {
        setState(() => _results.add('错误: $data'));
      });

      final exitCode = await _pingProcess!.exitCode;
      setState(() {
        _isPinging = false;
        _results.add(exitCode == 0 ? '\n✓ 网络连通正常' : '\n✗ 网络连通异常');
      });
    } catch (e) {
      setState(() {
        _isPinging = false;
        _results.add('测试失败: $e');
      });
    }
  }

  void _stopPing() {
    _pingProcess?.kill();
    setState(() {
      _isPinging = false;
      _results.add('\n--- 已停止 ---');
    });
  }

  void _copyResults() {
    Clipboard.setData(ClipboardData(text: _results.join('')));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('网络连通性测试'),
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
                    Text('测试设置', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      '测试本机到公共服务器的网络连通性',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('选择测试目标:', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _targets.asMap().entries.map((entry) {
                        final index = entry.key;
                        final target = entry.value;
                        final isSelected = _selectedTarget == index;
                        return ChoiceChip(
                          label: Text(target['name']!),
                          selected: isSelected,
                          onSelected: _isPinging ? null : (selected) {
                            if (selected) setState(() => _selectedTarget = index);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _isPinging ? null : _startPing,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('开始测试'),
                        ),
                        const SizedBox(width: 12),
                        if (_isPinging)
                          OutlinedButton.icon(
                            onPressed: _stopPing,
                            icon: const Icon(Icons.stop),
                            label: const Text('停止'),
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
                        Text('测试结果', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        if (_isPinging)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (_results.isNotEmpty && !_isPinging)
                          TextButton.icon(
                            onPressed: _copyResults,
                            icon: const Icon(Icons.copy, size: 16),
                            label: const Text('复制'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      height: 320,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _results.isEmpty 
                              ? '点击"开始测试"检查网络连通性' 
                              : _results.join(''),
                          style: const TextStyle(
                            fontFamily: 'Consolas',
                            fontSize: 13,
                            color: Colors.greenAccent,
                          ),
                        ),
                      ),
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
