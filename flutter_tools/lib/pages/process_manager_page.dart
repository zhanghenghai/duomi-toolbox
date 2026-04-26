import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class ProcessManagerPage extends StatefulWidget {
  const ProcessManagerPage({super.key});

  @override
  State<ProcessManagerPage> createState() => _ProcessManagerPageState();
}

class _ProcessManagerPageState extends State<ProcessManagerPage> {
  List<Map<String, String>> _processes = [];
  bool _isLoading = false;
  String _sortBy = 'memory'; // name, pid, memory
  bool _sortAsc = false;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _loadProcesses();
  }

  Future<void> _loadProcesses() async {
    setState(() => _isLoading = true);

    try {
      // 使用 tasklist 获取进程列表
      final result = await Process.run(
        'tasklist',
        ['/FO', 'CSV', '/NH'],
        runInShell: true,
      );

      if (result.exitCode == 0) {
        final processes = <Map<String, String>>[];
        final lines = result.stdout.toString().split('\n');

        for (final line in lines) {
          if (line.trim().isEmpty) continue;
          
          // 解析 CSV 格式: "进程名","PID","会话名","会话#","内存使用"
          final match = RegExp(r'"([^"]+)","(\d+)","([^"]+)","(\d+)","([^"]+)"').firstMatch(line);
          if (match != null) {
            final name = match.group(1) ?? '';
            final pid = match.group(2) ?? '';
            final memoryStr = match.group(5) ?? '0';
            
            // 解析内存 (格式如 "12,345 K")
            final memoryNum = int.tryParse(memoryStr.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
            
            processes.add({
              'name': name,
              'pid': pid,
              'memory': memoryNum.toString(),
              'memoryDisplay': _formatMemory(memoryNum),
            });
          }
        }

        setState(() {
          _processes = processes;
          _sortProcesses();
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载失败: $e')),
      );
    }

    setState(() => _isLoading = false);
  }

  String _formatMemory(int kb) {
    if (kb < 1024) return '$kb KB';
    if (kb < 1024 * 1024) return '${(kb / 1024).toStringAsFixed(1)} MB';
    return '${(kb / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  void _sortProcesses() {
    _processes.sort((a, b) {
      int result;
      switch (_sortBy) {
        case 'name':
          result = a['name']!.toLowerCase().compareTo(b['name']!.toLowerCase());
          break;
        case 'pid':
          result = int.parse(a['pid']!).compareTo(int.parse(b['pid']!));
          break;
        case 'memory':
        default:
          result = int.parse(a['memory']!).compareTo(int.parse(b['memory']!));
          break;
      }
      return _sortAsc ? result : -result;
    });
  }

  List<Map<String, String>> get _filteredProcesses {
    if (_searchText.isEmpty) return _processes;
    final search = _searchText.toLowerCase();
    return _processes.where((p) {
      return p['name']!.toLowerCase().contains(search) ||
             p['pid']!.contains(search);
    }).toList();
  }

  // 计算统计信息
  Map<String, dynamic> get _stats {
    final totalMemory = _processes.fold<int>(
      0, (sum, p) => sum + int.parse(p['memory']!));
    return {
      'count': _processes.length,
      'totalMemory': _formatMemory(totalMemory),
    };
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filteredProcesses;
    final stats = _stats;

    return Scaffold(
      appBar: AppBar(
        title: const Text('进程管理器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadProcesses,
            tooltip: '刷新',
          ),
        ],
      ),
      body: Column(
        children: [
          // 统计和搜索栏
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 统计信息
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.memory, size: 20),
                        const SizedBox(width: 8),
                        Text('${stats['count']} 个进程'),
                        const SizedBox(width: 16),
                        const Icon(Icons.storage, size: 20),
                        const SizedBox(width: 8),
                        Text('总内存: ${stats['totalMemory']}'),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                // 搜索框
                SizedBox(
                  width: 250,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: '搜索进程名或PID...',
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
          // 表头
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Row(
              children: [
                _buildSortableHeader('进程名称', 'name', flex: 3),
                _buildSortableHeader('PID', 'pid', flex: 1),
                _buildSortableHeader('内存占用', 'memory', flex: 2),
                const SizedBox(width: 50), // 操作列
              ],
            ),
          ),
          // 进程列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Text(
                          _searchText.isEmpty ? '没有进程' : '没有匹配的进程',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final process = filtered[index];
                          return _buildProcessRow(theme, process, index);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortableHeader(String text, String sortKey, {int flex = 1}) {
    final isActive = _sortBy == sortKey;
    return Expanded(
      flex: flex,
      child: InkWell(
        onTap: () {
          setState(() {
            if (_sortBy == sortKey) {
              _sortAsc = !_sortAsc;
            } else {
              _sortBy = sortKey;
              _sortAsc = sortKey == 'name'; // 名称默认升序，其他默认降序
            }
            _sortProcesses();
          });
        },
        child: Row(
          children: [
            Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isActive ? Theme.of(context).colorScheme.primary : null,
              ),
            ),
            if (isActive)
              Icon(
                _sortAsc ? Icons.arrow_upward : Icons.arrow_downward,
                size: 14,
                color: Theme.of(context).colorScheme.primary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessRow(ThemeData theme, Map<String, String> process, int index) {
    final memoryKb = int.parse(process['memory']!);
    final memoryPercent = _processes.isNotEmpty
        ? memoryKb / _processes.map((p) => int.parse(p['memory']!)).reduce((a, b) => a > b ? a : b)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: index % 2 == 0 ? null : theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
        ),
      ),
      child: Row(
        children: [
          // 进程名
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Icon(
                  _getProcessIcon(process['name']!),
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    process['name']!,
                    style: const TextStyle(fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // PID
          Expanded(
            flex: 1,
            child: Text(
              process['pid']!,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
          // 内存
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        process['memoryDisplay']!,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: memoryKb > 500000 ? Colors.orange : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      LinearProgressIndicator(
                        value: memoryPercent,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        minHeight: 3,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 操作
          SizedBox(
            width: 50,
            child: IconButton(
              icon: const Icon(Icons.copy, size: 16),
              onPressed: () => _copyToClipboard('${process['name']} (PID: ${process['pid']})'),
              tooltip: '复制',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getProcessIcon(String name) {
    final lowerName = name.toLowerCase();
    if (lowerName.contains('chrome') || lowerName.contains('firefox') || lowerName.contains('edge')) {
      return Icons.language;
    }
    if (lowerName.contains('code') || lowerName.contains('studio')) {
      return Icons.code;
    }
    if (lowerName.contains('explorer')) {
      return Icons.folder;
    }
    if (lowerName.contains('system') || lowerName.contains('svchost')) {
      return Icons.settings;
    }
    return Icons.apps;
  }
}
