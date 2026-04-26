import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class NetstatPage extends StatefulWidget {
  const NetstatPage({super.key});

  @override
  State<NetstatPage> createState() => _NetstatPageState();
}

class _NetstatPageState extends State<NetstatPage> {
  List<Map<String, String>> _connections = [];
  bool _isLoading = false;
  String _filter = 'all'; // all, listening, established, time_wait
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _loadConnections();
  }

  Future<void> _loadConnections() async {
    setState(() => _isLoading = true);

    try {
      final result = await Process.run(
        'netstat',
        ['-ano'],
        runInShell: true,
      );

      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        final connections = <Map<String, String>>[];

        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          if (trimmed.startsWith('Active') || trimmed.startsWith('Proto')) continue;

          final parts = trimmed.split(RegExp(r'\s+'));
          if (parts.length >= 5) {
            final proto = parts[0];
            final localAddr = parts[1];
            final foreignAddr = parts[2];
            final state = parts.length > 4 ? parts[3] : '';
            final pid = parts.length > 4 ? parts[4] : parts[3];

            // 解析本地地址和端口
            final localParts = localAddr.split(':');
            final localIp = localParts.length > 1 
                ? localParts.sublist(0, localParts.length - 1).join(':')
                : localAddr;
            final localPort = localParts.isNotEmpty ? localParts.last : '';

            // 解析远程地址和端口
            final foreignParts = foreignAddr.split(':');
            final foreignIp = foreignParts.length > 1 
                ? foreignParts.sublist(0, foreignParts.length - 1).join(':')
                : foreignAddr;
            final foreignPort = foreignParts.isNotEmpty ? foreignParts.last : '';

            connections.add({
              'proto': proto,
              'localIp': localIp,
              'localPort': localPort,
              'foreignIp': foreignIp,
              'foreignPort': foreignPort,
              'state': state,
              'pid': pid,
              'processName': '',
            });
          }
        }

        // 获取进程名称
        await _loadProcessNames(connections);

        setState(() {
          _connections = connections;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载失败: $e')),
      );
    }
  }

  Future<void> _loadProcessNames(List<Map<String, String>> connections) async {
    try {
      final result = await Process.run(
        'tasklist',
        ['/FO', 'CSV', '/NH'],
        runInShell: true,
      );

      if (result.exitCode == 0) {
        final processMap = <String, String>{};
        final lines = result.stdout.toString().split('\n');

        for (final line in lines) {
          final match = RegExp(r'"([^"]+)","(\d+)"').firstMatch(line);
          if (match != null) {
            processMap[match.group(2)!] = match.group(1)!;
          }
        }

        for (final conn in connections) {
          final pid = conn['pid'] ?? '';
          conn['processName'] = processMap[pid] ?? '';
        }
      }
    } catch (_) {}
  }

  List<Map<String, String>> get _filteredConnections {
    var filtered = _connections;

    // 状态过滤
    if (_filter != 'all') {
      filtered = filtered.where((c) {
        final state = c['state']?.toUpperCase() ?? '';
        switch (_filter) {
          case 'listening':
            return state == 'LISTENING';
          case 'established':
            return state == 'ESTABLISHED';
          case 'time_wait':
            return state == 'TIME_WAIT';
          default:
            return true;
        }
      }).toList();
    }

    // 搜索过滤
    if (_searchText.isNotEmpty) {
      final search = _searchText.toLowerCase();
      filtered = filtered.where((c) {
        return c.values.any((v) => v.toLowerCase().contains(search));
      }).toList();
    }

    return filtered;
  }

  Color _getStateColor(String state) {
    switch (state.toUpperCase()) {
      case 'LISTENING':
        return Colors.blue;
      case 'ESTABLISHED':
        return Colors.green;
      case 'TIME_WAIT':
        return Colors.orange;
      case 'CLOSE_WAIT':
        return Colors.red;
      case 'SYN_SENT':
        return Colors.purple;
      default:
        return Colors.grey;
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
    final filtered = _filteredConnections;

    // 统计
    final listeningCount = _connections.where((c) => c['state'] == 'LISTENING').length;
    final establishedCount = _connections.where((c) => c['state'] == 'ESTABLISHED').length;
    final timeWaitCount = _connections.where((c) => c['state'] == 'TIME_WAIT').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('网络连接'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadConnections,
            tooltip: '刷新',
          ),
        ],
      ),
      body: Column(
        children: [
          // 统计栏
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildStatChip(theme, '全部', _connections.length, 'all'),
                const SizedBox(width: 8),
                _buildStatChip(theme, 'LISTENING', listeningCount, 'listening'),
                const SizedBox(width: 8),
                _buildStatChip(theme, 'ESTABLISHED', establishedCount, 'established'),
                const SizedBox(width: 8),
                _buildStatChip(theme, 'TIME_WAIT', timeWaitCount, 'time_wait'),
                const Spacer(),
                SizedBox(
                  width: 200,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: '搜索...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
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
                _buildHeader('协议', 60),
                _buildHeader('本地地址', 150),
                _buildHeader('本地端口', 80),
                _buildHeader('远程地址', 150),
                _buildHeader('远程端口', 80),
                _buildHeader('状态', 100),
                _buildHeader('PID', 60),
                Expanded(child: _buildHeader('进程', 100)),
              ],
            ),
          ),
          // 连接列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Text(
                          '没有匹配的连接',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final conn = filtered[index];
                          return _buildConnectionRow(theme, conn, index);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(ThemeData theme, String label, int count, String filterValue) {
    final isSelected = _filter == filterValue;
    return FilterChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      onSelected: (_) => setState(() => _filter = filterValue),
    );
  }

  Widget _buildHeader(String text, double width) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Widget _buildConnectionRow(ThemeData theme, Map<String, String> conn, int index) {
    final state = conn['state'] ?? '';
    final stateColor = _getStateColor(state);

    return InkWell(
      onTap: () => _showConnectionDetails(conn),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: index % 2 == 0 ? null : theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
          border: Border(
            bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 60,
              child: Text(
                conn['proto'] ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            SizedBox(
              width: 150,
              child: Text(
                conn['localIp'] ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                conn['localPort'] ?? '',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            SizedBox(
              width: 150,
              child: Text(
                conn['foreignIp'] ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                conn['foreignPort'] ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            SizedBox(
              width: 100,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: stateColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  state,
                  style: TextStyle(
                    fontSize: 10,
                    color: stateColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 60,
              child: Text(
                conn['pid'] ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            Expanded(
              child: Text(
                conn['processName'] ?? '',
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showConnectionDetails(Map<String, String> conn) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('连接详情'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('协议', conn['proto'] ?? ''),
            _buildDetailRow('本地地址', '${conn['localIp']}:${conn['localPort']}'),
            _buildDetailRow('远程地址', '${conn['foreignIp']}:${conn['foreignPort']}'),
            _buildDetailRow('状态', conn['state'] ?? ''),
            _buildDetailRow('PID', conn['pid'] ?? ''),
            _buildDetailRow('进程', conn['processName'] ?? ''),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _copyToClipboard(
              '${conn['proto']} ${conn['localIp']}:${conn['localPort']} -> ${conn['foreignIp']}:${conn['foreignPort']} ${conn['state']} PID:${conn['pid']} ${conn['processName']}',
            ),
            child: const Text('复制'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
