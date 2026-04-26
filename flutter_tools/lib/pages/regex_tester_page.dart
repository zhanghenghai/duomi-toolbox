import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RegexTesterPage extends StatefulWidget {
  const RegexTesterPage({super.key});

  @override
  State<RegexTesterPage> createState() => _RegexTesterPageState();
}

class _RegexTesterPageState extends State<RegexTesterPage> {
  final TextEditingController _patternController = TextEditingController();
  final TextEditingController _testStringController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  
  List<RegExpMatch> _matches = [];
  String _error = '';
  bool _caseSensitive = true;
  bool _multiLine = false;
  bool _dotAll = false;
  String _replaceResult = '';

  // 常用正则表达式模板
  final List<RegexTemplate> _templates = [
    RegexTemplate('邮箱', r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$', 'test@example.com'),
    RegexTemplate('手机号', r'^1[3-9]\d{9}$', '13800138000'),
    RegexTemplate('身份证', r'^\d{17}[\dXx]$', '110101199001011234'),
    RegexTemplate('URL', r'https?://[^\s]+', 'https://example.com'),
    RegexTemplate('IP地址', r'^(\d{1,3}\.){3}\d{1,3}$', '192.168.1.1'),
    RegexTemplate('日期(YYYY-MM-DD)', r'^\d{4}-\d{2}-\d{2}$', '2024-01-01'),
    RegexTemplate('时间(HH:MM:SS)', r'^([01]\d|2[0-3]):([0-5]\d):([0-5]\d)$', '12:30:45'),
    RegexTemplate('中文字符', r'[\u4e00-\u9fa5]+', '中文测试'),
    RegexTemplate('数字', r'\d+', '12345'),
    RegexTemplate('字母', r'[a-zA-Z]+', 'abcABC'),
    RegexTemplate('十六进制颜色', r'^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$', '#FF5733'),
    RegexTemplate('用户名', r'^[a-zA-Z0-9_-]{3,16}$', 'user_name123'),
    RegexTemplate('密码(强)', r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,}$', 'Pass@123'),
  ];

  @override
  void initState() {
    super.initState();
    _patternController.text = r'\d+';
    _testStringController.text = 'Test 123 string 456 with 789 numbers';
    _testRegex();
  }

  @override
  void dispose() {
    _patternController.dispose();
    _testStringController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  void _testRegex() {
    setState(() {
      _error = '';
      _matches = [];
      _replaceResult = '';
    });

    try {
      if (_patternController.text.isEmpty) {
        return;
      }

      final pattern = RegExp(
        _patternController.text,
        caseSensitive: _caseSensitive,
        multiLine: _multiLine,
        dotAll: _dotAll,
      );

      final matches = pattern.allMatches(_testStringController.text).toList();
      
      setState(() {
        _matches = matches;
      });

      // 计算替换结果
      if (_replaceController.text.isNotEmpty) {
        setState(() {
          _replaceResult = _testStringController.text.replaceAll(pattern, _replaceController.text);
        });
      }
    } catch (e) {
      setState(() {
        _error = '正则表达式错误: ${e.toString()}';
      });
    }
  }

  void _applyTemplate(RegexTemplate template) {
    setState(() {
      _patternController.text = template.pattern;
      _testStringController.text = template.example;
    });
    _testRegex();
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
        title: const Text('正则表达式测试器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('使用说明'),
                  content: const SingleChildScrollView(
                    child: Text(
                      '1. 输入正则表达式模式\n'
                      '2. 输入测试文本\n'
                      '3. 查看匹配结果和高亮显示\n'
                      '4. 可选：输入替换文本查看替换结果\n'
                      '5. 使用模板快速测试常用正则\n\n'
                      '特殊字符说明：\n'
                      '\\d - 数字\n'
                      '\\w - 字母数字下划线\n'
                      '\\s - 空白字符\n'
                      '. - 任意字符\n'
                      '* - 0次或多次\n'
                      '+ - 1次或多次\n'
                      '? - 0次或1次\n'
                      '{n,m} - n到m次\n'
                      '^ - 开始\n'
                      '\$ - 结束',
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
      body: Row(
        children: [
          // 左侧主要区域
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 正则表达式输入
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('正则表达式', style: theme.textTheme.titleMedium),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => _copyToClipboard(_patternController.text),
                                tooltip: '复制',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _patternController,
                            decoration: const InputDecoration(
                              hintText: r'输入正则表达式，例如：\d+',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.code),
                            ),
                            style: const TextStyle(fontFamily: 'monospace'),
                            onChanged: (value) => _testRegex(),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilterChip(
                                label: const Text('区分大小写'),
                                selected: _caseSensitive,
                                onSelected: (value) {
                                  setState(() => _caseSensitive = value);
                                  _testRegex();
                                },
                              ),
                              FilterChip(
                                label: const Text('多行模式'),
                                selected: _multiLine,
                                onSelected: (value) {
                                  setState(() => _multiLine = value);
                                  _testRegex();
                                },
                              ),
                              FilterChip(
                                label: const Text('点匹配所有'),
                                selected: _dotAll,
                                onSelected: (value) {
                                  setState(() => _dotAll = value);
                                  _testRegex();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 测试文本输入
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('测试文本', style: theme.textTheme.titleMedium),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => _copyToClipboard(_testStringController.text),
                                tooltip: '复制',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _testStringController,
                            decoration: const InputDecoration(
                              hintText: '输入要测试的文本...',
                              border: OutlineInputBorder(),
                            ),
                            maxLines: 5,
                            style: const TextStyle(fontFamily: 'monospace'),
                            onChanged: (value) => _testRegex(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 匹配结果
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('匹配结果', style: theme.textTheme.titleMedium),
                              const SizedBox(width: 12),
                              Chip(
                                label: Text('${_matches.length} 个匹配'),
                                backgroundColor: _matches.isEmpty 
                                  ? theme.colorScheme.errorContainer 
                                  : theme.colorScheme.primaryContainer,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_error.isNotEmpty)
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
                                      _error,
                                      style: TextStyle(color: theme.colorScheme.onErrorContainer),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (_matches.isEmpty)
                            const Text('没有匹配结果')
                          else
                            _buildHighlightedText(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 替换功能
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('替换', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _replaceController,
                            decoration: const InputDecoration(
                              hintText: '输入替换文本...',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.find_replace),
                            ),
                            onChanged: (value) => _testRegex(),
                          ),
                          if (_replaceResult.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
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
                                      Text('替换结果:', style: theme.textTheme.bodySmall),
                                      const Spacer(),
                                      IconButton(
                                        icon: const Icon(Icons.copy, size: 18),
                                        onPressed: () => _copyToClipboard(_replaceResult),
                                        tooltip: '复制',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    _replaceResult,
                                    style: const TextStyle(fontFamily: 'monospace'),
                                  ),
                                ],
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
          ),

          // 右侧模板区
          Container(
            width: 320,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('常用模板', style: theme.textTheme.titleMedium),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: _templates.length,
                    itemBuilder: (context, index) {
                      final template = _templates[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: ListTile(
                          dense: true,
                          title: Text(template.name),
                          subtitle: Text(
                            template.pattern,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.arrow_forward, size: 18),
                          onTap: () => _applyTemplate(template),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightedText() {
    final theme = Theme.of(context);
    final text = _testStringController.text;
    final spans = <TextSpan>[];
    int lastEnd = 0;

    for (var match in _matches) {
      // 添加未匹配的部分
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      
      // 添加匹配的部分（高亮）
      spans.add(TextSpan(
        text: match.group(0),
        style: TextStyle(
          backgroundColor: theme.colorScheme.primaryContainer,
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.bold,
        ),
      ));
      
      lastEnd = match.end;
    }

    // 添加剩余的文本
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SelectableText.rich(
        TextSpan(
          children: spans,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
        ),
      ),
    );
  }
}

class RegexTemplate {
  final String name;
  final String pattern;
  final String example;

  RegexTemplate(this.name, this.pattern, this.example);
}
