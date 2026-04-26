import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WordCountPage extends StatefulWidget {
  const WordCountPage({super.key});

  @override
  State<WordCountPage> createState() => _WordCountPageState();
}

class _WordCountPageState extends State<WordCountPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  
  int _charCount = 0;
  int _charCountNoSpaces = 0;
  int _wordCount = 0;
  int _lineCount = 1;
  int _paragraphCount = 1;
  int _chineseCharCount = 0;
  int _digitCount = 0;
  int _englishCharCount = 0;
  int _specialCharCount = 0;
  
  bool _isRealTime = true;
  Map<String, int> _charFrequency = {};

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (_isRealTime) {
      _analyzeText();
    }
  }

  void _analyzeText() {
    final text = _controller.text;
    
    setState(() {
      _charCount = text.length;
      _charCountNoSpaces = text.replaceAll(RegExp(r'\s'), '').length;
      
      // 单词统计（英文单词）
      final englishWords = text.split(RegExp(r'[^\w]+')).where((w) => w.isNotEmpty);
      _wordCount = englishWords.length;
      
      // 行数统计
      _lineCount = text.isEmpty ? 1 : text.split('\n').length;
      
      // 段落统计（以空行分隔）
      _paragraphCount = text.split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).length;
      if (_paragraphCount == 0) _paragraphCount = 1;
      
      // 中文字符统计
      _chineseCharCount = text.split('').where((c) => RegExp(r'[\u4e00-\u9fff]').hasMatch(c)).length;
      
      // 数字统计
      _digitCount = text.split('').where((c) => RegExp(r'[0-9]').hasMatch(c)).length;
      
      // 英文字母统计
      _englishCharCount = text.split('').where((c) => RegExp(r'[a-zA-Z]').hasMatch(c)).length;
      
      // 特殊字符统计
      _specialCharCount = text.split('').where((c) => 
        !RegExp(r'[\w\s]').hasMatch(c) && !RegExp(r'[\u4e00-\u9fff]').hasMatch(c)
      ).length;
      
      // 字符频率统计
      _charFrequency = {};
      final chars = text.split('');
      for (final char in chars) {
        if (char.trim().isNotEmpty) {
          _charFrequency[char] = (_charFrequency[char] ?? 0) + 1;
        }
      }
    });
  }

  void _clearText() {
    _controller.clear();
    setState(() {
      _charCount = 0;
      _charCountNoSpaces = 0;
      _wordCount = 0;
      _lineCount = 1;
      _paragraphCount = 1;
      _chineseCharCount = 0;
      _digitCount = 0;
      _englishCharCount = 0;
      _specialCharCount = 0;
      _charFrequency = {};
    });
  }

  void _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _controller.text = data!.text!;
      _analyzeText();
    }
  }

  void _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已复制到剪贴板'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _showFrequencyDialog() {
    final sortedChars = _charFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topChars = sortedChars.take(50).toList();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('字符使用频率 (Top 50)'),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: ListView.builder(
            itemCount: topChars.length,
            itemBuilder: (context, index) {
              final entry = topChars[index];
              return ListTile(
                leading: CircleAvatar(
                  radius: 14,
                  child: Text('${index + 1}'),
                ),
                title: Text(
                  entry.key == ' ' ? '(空格)' : entry.key,
                  style: const TextStyle(fontSize: 18),
                ),
                trailing: Text(
                  '${entry.value}次',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              );
            },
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
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('字数统计'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.content_paste),
            tooltip: '粘贴',
            onPressed: _pasteFromClipboard,
          ),
          IconButton(
            icon: const Icon(Icons.content_copy),
            tooltip: '复制',
            onPressed: _copyToClipboard,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '清空',
            onPressed: _clearText,
          ),
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            tooltip: '字符频率',
            onPressed: _charFrequency.isNotEmpty ? _showFrequencyDialog : null,
          ),
        ],
      ),
      body: Column(
        children: [
          // 统计概览卡片
          Container(
            padding: const EdgeInsets.all(16),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatItem(
                  label: '字符数',
                  value: '$_charCount',
                  icon: Icons.text_fields,
                  color: Colors.blue,
                ),
                _StatItem(
                  label: '字符(去空格)',
                  value: '$_charCountNoSpaces',
                  icon: Icons.text_format,
                  color: Colors.green,
                ),
                _StatItem(
                  label: '中文字符',
                  value: '$_chineseCharCount',
                  icon: Icons.language,
                  color: Colors.red,
                ),
                _StatItem(
                  label: '英文单词',
                  value: '$_wordCount',
                  icon: Icons.abc,
                  color: Colors.orange,
                ),
              ],
            ),
          ),
          
          // 更多统计
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _MiniStat(label: '行数', value: '$_lineCount'),
                  _MiniStat(label: '段落', value: '$_paragraphCount'),
                  _MiniStat(label: '数字', value: '$_digitCount'),
                  _MiniStat(label: '英文字母', value: '$_englishCharCount'),
                  _MiniStat(label: '特殊字符', value: '$_specialCharCount'),
                ],
              ),
            ),
          ),
          
          const Divider(height: 1),
          
          // 文本输入区
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  hintText: '请输入或粘贴需要统计的文本...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                ),
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.6,
                ),
              ),
            ),
          ),
          
          // 底部操作栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                top: BorderSide(color: theme.dividerColor),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _analyzeText,
                    icon: const Icon(Icons.calculate),
                    label: const Text('开始统计'),
                  ),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  label: const Text('实时统计'),
                  selected: _isRealTime,
                  onSelected: (value) {
                    setState(() {
                      _isRealTime = value;
                      if (value) _analyzeText();
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
