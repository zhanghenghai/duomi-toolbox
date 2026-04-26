import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TextFormatterPage extends StatefulWidget {
  const TextFormatterPage({super.key});

  @override
  State<TextFormatterPage> createState() => _TextFormatterPageState();
}

class _TextFormatterPageState extends State<TextFormatterPage> {
  final TextEditingController _textController = TextEditingController();
  
  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // 文本处理功能
  void _removeSpaces() {
    setState(() {
      _textController.text = _textController.text.replaceAll(' ', '');
    });
  }

  void _removeLineBreaks() {
    setState(() {
      _textController.text = _textController.text.replaceAll('\n', '');
    });
  }

  void _toUpperCase() {
    setState(() {
      _textController.text = _textController.text.toUpperCase();
    });
  }

  void _toLowerCase() {
    setState(() {
      _textController.text = _textController.text.toLowerCase();
    });
  }

  void _toTitleCase() {
    setState(() {
      final words = _textController.text.split(' ');
      final titleCase = words.map((word) {
        if (word.isEmpty) return word;
        return word[0].toUpperCase() + word.substring(1).toLowerCase();
      }).join(' ');
      _textController.text = titleCase;
    });
  }

  void _trimSpaces() {
    setState(() {
      _textController.text = _textController.text.trim();
    });
  }

  void _removeExtraSpaces() {
    setState(() {
      _textController.text = _textController.text.replaceAll(RegExp(r'\s+'), ' ');
    });
  }

  void _reverseText() {
    setState(() {
      _textController.text = _textController.text.split('').reversed.join('');
    });
  }

  void _sortLines() {
    setState(() {
      final lines = _textController.text.split('\n');
      lines.sort();
      _textController.text = lines.join('\n');
    });
  }

  void _removeDuplicateLines() {
    setState(() {
      final lines = _textController.text.split('\n');
      final uniqueLines = lines.toSet().toList();
      _textController.text = uniqueLines.join('\n');
    });
  }

  void _copyText() {
    Clipboard.setData(ClipboardData(text: _textController.text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板')),
    );
  }

  void _clearText() {
    setState(() {
      _textController.clear();
    });
  }

  void _pasteText() async {
    final data = await Clipboard.getData('text/plain');
    if (data != null && data.text != null) {
      setState(() {
        _textController.text = data.text!;
      });
    }
  }

  // 统计信息
  Map<String, int> _getTextStats() {
    final text = _textController.text;
    final lines = text.split('\n').where((line) => line.isNotEmpty).length;
    final words = text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).length;
    final chars = text.length;
    final charsNoSpaces = text.replaceAll(RegExp(r'\s'), '').length;
    
    return {
      'lines': lines,
      'words': words,
      'chars': chars,
      'charsNoSpaces': charsNoSpaces,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = _getTextStats();

    return Scaffold(
      appBar: AppBar(
        title: const Text('文本格式化'),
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
                      '文本格式化工具\n\n'
                      '功能说明：\n\n'
                      '1. 空格处理\n'
                      '   • 去除空格：删除所有空格\n'
                      '   • 修剪空格：删除首尾空格\n'
                      '   • 去除多余空格：多个空格合并为一个\n\n'
                      '2. 大小写转换\n'
                      '   • 全部大写：转换为大写字母\n'
                      '   • 全部小写：转换为小写字母\n'
                      '   • 首字母大写：每个单词首字母大写\n\n'
                      '3. 行处理\n'
                      '   • 去除换行：删除所有换行符\n'
                      '   • 排序行：按字母顺序排序\n'
                      '   • 去重：删除重复的行\n\n'
                      '4. 其他功能\n'
                      '   • 反转文本：颠倒文本顺序\n'
                      '   • 复制/粘贴/清空\n'
                      '   • 实时统计字数',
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
      body: Column(
        children: [
          // 统计信息
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('行数', stats['lines']!, Icons.format_list_numbered),
                _buildStatItem('单词', stats['words']!, Icons.text_fields),
                _buildStatItem('字符', stats['chars']!, Icons.text_format),
                _buildStatItem('字符(无空格)', stats['charsNoSpaces']!, Icons.compress),
              ],
            ),
          ),
          
          // 工具栏
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.space_bar, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('空格处理', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildActionChip('去除空格', Icons.space_bar, _removeSpaces),
                    _buildActionChip('修剪空格', Icons.content_cut, _trimSpaces),
                    _buildActionChip('去除多余空格', Icons.compress, _removeExtraSpaces),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.text_fields, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('大小写转换', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildActionChip('全部大写', Icons.arrow_upward, _toUpperCase),
                    _buildActionChip('全部小写', Icons.arrow_downward, _toLowerCase),
                    _buildActionChip('首字母大写', Icons.title, _toTitleCase),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.format_align_left, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('行处理', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildActionChip('去除换行', Icons.wrap_text, _removeLineBreaks),
                    _buildActionChip('排序行', Icons.sort_by_alpha, _sortLines),
                    _buildActionChip('去重', Icons.filter_list, _removeDuplicateLines),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.more_horiz, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('其他操作', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildActionChip('反转文本', Icons.flip, _reverseText),
                    _buildActionChip('粘贴', Icons.paste, _pasteText),
                    _buildActionChip('复制', Icons.copy, _copyText),
                    _buildActionChip('清空', Icons.clear, _clearText),
                  ],
                ),
              ],
            ),
          ),
          
          // 文本编辑区
          Expanded(
            child: TextField(
              controller: _textController,
              maxLines: null,
              expands: true,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
                hintText: '在此输入或粘贴文本...',
              ),
              onChanged: (value) {
                setState(() {}); // 更新统计信息
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, int value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(height: 4),
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildActionChip(String label, IconData icon, VoidCallback onPressed) {
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: onPressed,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
  }
}
