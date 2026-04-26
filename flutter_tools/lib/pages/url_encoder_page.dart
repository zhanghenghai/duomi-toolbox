import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class UrlEncoderPage extends StatefulWidget {
  const UrlEncoderPage({super.key});

  @override
  State<UrlEncoderPage> createState() => _UrlEncoderPageState();
}

class _UrlEncoderPageState extends State<UrlEncoderPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _encodeInputController = TextEditingController();
  final TextEditingController _decodeInputController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  
  String _encodeOutput = '';
  String _decodeOutput = '';
  Map<String, String> _urlParts = {};
  Map<String, String> _queryParams = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _encodeInputController.text = 'Hello World! 你好世界';
    _urlController.text = 'https://example.com/path?name=张三&age=25&city=北京';
  }

  @override
  void dispose() {
    _tabController.dispose();
    _encodeInputController.dispose();
    _decodeInputController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _encode() {
    final input = _encodeInputController.text;
    setState(() {
      _encodeOutput = Uri.encodeComponent(input);
    });
  }

  void _decode() {
    try {
      final input = _decodeInputController.text;
      setState(() {
        _decodeOutput = Uri.decodeComponent(input);
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('解码失败: $e')),
      );
    }
  }

  void _parseUrl() {
    try {
      final input = _urlController.text.trim();
      if (input.isEmpty) return;

      final uri = Uri.parse(input);
      
      setState(() {
        _urlParts = {
          'Scheme (协议)': uri.scheme,
          'Host (主机)': uri.host,
          'Port (端口)': uri.hasPort ? uri.port.toString() : '默认',
          'Path (路径)': uri.path,
          'Query (查询)': uri.query,
          'Fragment (片段)': uri.fragment,
        };
        
        _queryParams = uri.queryParameters;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('URL解析失败: $e')),
      );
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
        title: const Text('URL 编解码'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '编码', icon: Icon(Icons.lock_outline)),
            Tab(text: '解码', icon: Icon(Icons.lock_open)),
            Tab(text: 'URL 解析', icon: Icon(Icons.link)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildEncodeTab(theme),
          _buildDecodeTab(theme),
          _buildParseTab(theme),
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
                  Text('输入文本', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _encodeInputController,
                    decoration: const InputDecoration(
                      hintText: '输入要编码的文本...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 5,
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
                            setState(() => _encodeOutput = '');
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
                  if (_encodeOutput.isEmpty)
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
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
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
                  Text('说明', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'URL编码会将特殊字符转换为 %XX 格式，其中 XX 是字符的十六进制ASCII值。\n\n'
                    '常见转换：\n'
                    '• 空格 → %20\n'
                    '• ! → %21\n'
                    '• # → %23\n'
                    '• \$ → %24\n'
                    '• & → %26\n'
                    '• + → %2B\n'
                    '• / → %2F\n'
                    '• : → %3A\n'
                    '• = → %3D\n'
                    '• ? → %3F\n'
                    '• @ → %40',
                    style: theme.textTheme.bodySmall,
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
                  Text('URL 编码文本', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _decodeInputController,
                    decoration: const InputDecoration(
                      hintText: '输入URL编码的文本...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 5,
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
                            setState(() => _decodeOutput = '');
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
                  if (_decodeOutput.isEmpty)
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
                      child: SelectableText(_decodeOutput),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParseTab(ThemeData theme) {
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
                  Text('输入 URL', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlController,
                    decoration: const InputDecoration(
                      hintText: 'https://example.com/path?key=value',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.link),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _parseUrl,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('解析'),
                  ),
                ],
              ),
            ),
          ),
          if (_urlParts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('URL 组成部分', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ..._urlParts.entries.map((entry) => _buildInfoItem(theme, entry.key, entry.value)),
                  ],
                ),
              ),
            ),
          ],
          if (_queryParams.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('查询参数', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ..._queryParams.entries.map((entry) => _buildParamItem(theme, entry.key, entry.value)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoItem(ThemeData theme, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () => _copyToClipboard(value),
            tooltip: '复制',
          ),
        ],
      ),
    );
  }

  Widget _buildParamItem(ThemeData theme, String key, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              key,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Text('='),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () => _copyToClipboard('$key=$value'),
            tooltip: '复制',
          ),
        ],
      ),
    );
  }
}
