import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

class ClipboardHistoryPage extends StatefulWidget {
  const ClipboardHistoryPage({super.key});

  @override
  State<ClipboardHistoryPage> createState() => _ClipboardHistoryPageState();
}

class _ClipboardHistoryPageState extends State<ClipboardHistoryPage> {
  List<ClipboardItem> _history = [];
  String _lastContent = '';
  Timer? _timer;
  bool _isMonitoring = true;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _startMonitoring();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startMonitoring() {
    // 每500ms检查一次剪贴板
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!_isMonitoring) return;
      
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final content = data?.text ?? '';
        
        if (content.isNotEmpty && content != _lastContent) {
          _lastContent = content;
          setState(() {
            // 检查是否已存在相同内容
            final existingIndex = _history.indexWhere((item) => item.content == content);
            if (existingIndex != -1) {
              // 如果存在，移到最前面
              final item = _history.removeAt(existingIndex);
              _history.insert(0, ClipboardItem(
                content: item.content,
                time: DateTime.now(),
                type: item.type,
              ));
            } else {
              // 添加新项
              _history.insert(0, ClipboardItem(
                content: content,
                time: DateTime.now(),
                type: _detectType(content),
              ));
            }
            
            // 限制历史记录数量
            if (_history.length > 100) {
              _history = _history.sublist(0, 100);
            }
          });
        }
      } catch (_) {}
    });
  }

  String _detectType(String content) {
    if (RegExp(r'^https?://').hasMatch(content)) return 'url';
    if (RegExp(r'^[\w.-]+@[\w.-]+\.\w+$').hasMatch(content)) return 'email';
    if (RegExp(r'^\d+$').hasMatch(content)) return 'number';
    if (content.contains('\n')) return 'multiline';
    return 'text';
  }

  List<ClipboardItem> get _filteredHistory {
    if (_searchText.isEmpty) return _history;
    final search = _searchText.toLowerCase();
    return _history.where((item) => 
      item.content.toLowerCase().contains(search)
    ).toList();
  }

  void _copyItem(ClipboardItem item) {
    Clipboard.setData(ClipboardData(text: item.content));
    _lastContent = item.content; // 防止重复添加
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制'), duration: Duration(seconds: 1)),
    );
  }

  void _deleteItem(int index) {
    setState(() {
      _history.removeAt(index);
    });
  }

  void _clearHistory() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空历史'),
        content: const Text('确定要清空所有剪贴板历史记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              setState(() => _history.clear());
              Navigator.pop(context);
            },
            child: const Text('清空'),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    
    if (diff.inSeconds < 60) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    return '${time.month}/${time.day} ${time.hour}:${time.minute.toString().padLeft(2, '0')}';
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'url': return Icons.link;
      case 'email': return Icons.email;
      case 'number': return Icons.numbers;
      case 'multiline': return Icons.notes;
      default: return Icons.text_fields;
    }
  }

  Color _getTypeColor(String type, ThemeData theme) {
    switch (type) {
      case 'url': return Colors.blue;
      case 'email': return Colors.orange;
      case 'number': return Colors.green;
      case 'multiline': return Colors.purple;
      default: return theme.colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filteredHistory;

    return Scaffold(
      appBar: AppBar(
        title: const Text('剪贴板历史'),
        centerTitle: true,
        actions: [
          // 监听开关
          Row(
            children: [
              Text(
                _isMonitoring ? '监听中' : '已暂停',
                style: TextStyle(
                  fontSize: 12,
                  color: _isMonitoring ? Colors.green : Colors.grey,
                ),
              ),
              Switch(
                value: _isMonitoring,
                onChanged: (v) => setState(() => _isMonitoring = v),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _history.isEmpty ? null : _clearHistory,
            tooltip: '清空历史',
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索栏和统计
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 统计
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          _isMonitoring ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 12,
                          color: _isMonitoring ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Text('${_history.length} 条记录'),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                // 搜索
                SizedBox(
                  width: 250,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: '搜索内容...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _searchText = v),
                  ),
                ),
              ],
            ),
          ),
          // 历史列表
          Expanded(
            child: _history.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.content_paste,
                          size: 64,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '剪贴板历史为空',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '复制任意文本后将自动记录',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                : filtered.isEmpty
                    ? Center(
                        child: Text(
                          '没有匹配的记录',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          return _buildHistoryItem(theme, item, index);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(ThemeData theme, ClipboardItem item, int index) {
    final typeColor = _getTypeColor(item.type, theme);
    final isLong = item.content.length > 200;
    final displayContent = isLong 
        ? '${item.content.substring(0, 200)}...' 
        : item.content;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _copyItem(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 头部：类型、时间、操作
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_getTypeIcon(item.type), size: 14, color: typeColor),
                        const SizedBox(width: 4),
                        Text(
                          _getTypeName(item.type),
                          style: TextStyle(
                            fontSize: 11,
                            color: typeColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatTime(item.time),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  if (isLong) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${item.content.length} 字符',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => _copyItem(item),
                    tooltip: '复制',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => _deleteItem(_history.indexOf(item)),
                    tooltip: '删除',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // 内容
              SelectableText(
                displayContent,
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: item.type == 'url' || item.type == 'number' 
                      ? 'monospace' 
                      : null,
                ),
                maxLines: 5,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getTypeName(String type) {
    switch (type) {
      case 'url': return '链接';
      case 'email': return '邮箱';
      case 'number': return '数字';
      case 'multiline': return '多行';
      default: return '文本';
    }
  }
}

class ClipboardItem {
  final String content;
  final DateTime time;
  final String type;

  ClipboardItem({
    required this.content,
    required this.time,
    required this.type,
  });
}
