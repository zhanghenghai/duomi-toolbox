import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class FileSearchPage extends StatefulWidget {
  const FileSearchPage({super.key});

  @override
  State<FileSearchPage> createState() => _FileSearchPageState();
}

class _FileSearchPageState extends State<FileSearchPage> {
  final TextEditingController _pathController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _extController = TextEditingController();
  
  List<FileItem> _results = [];
  bool _isSearching = false;
  bool _stopRequested = false;
  int _scannedCount = 0;
  String _currentDir = '';
  String _sortBy = 'name'; // name, size, date
  bool _sortAsc = true;

  @override
  void initState() {
    super.initState();
    // 默认搜索目录为用户目录
    _pathController.text = Platform.environment['USERPROFILE'] ?? 'C:\\';
  }

  @override
  void dispose() {
    _pathController.dispose();
    _searchController.dispose();
    _extController.dispose();
    super.dispose();
  }

  Future<void> _startSearch() async {
    final path = _pathController.text.trim();
    final keyword = _searchController.text.trim().toLowerCase();
    final extensions = _extController.text.trim().toLowerCase()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入搜索目录')),
      );
      return;
    }

    final dir = Directory(path);
    if (!await dir.exists()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('目录不存在')),
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _stopRequested = false;
      _results = [];
      _scannedCount = 0;
    });

    try {
      await _searchDirectory(dir, keyword, extensions);
    } catch (e) {
      debugPrint('搜索错误: $e');
    }

    setState(() {
      _isSearching = false;
      _sortResults();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('搜索完成，找到 ${_results.length} 个文件')),
    );
  }

  Future<void> _searchDirectory(Directory dir, String keyword, List<String> extensions) async {
    if (_stopRequested) return;

    setState(() => _currentDir = dir.path);

    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (_stopRequested) return;

        setState(() => _scannedCount++);

        if (entity is File) {
          final name = entity.path.split(Platform.pathSeparator).last.toLowerCase();
          final ext = name.contains('.') ? name.split('.').last : '';

          // 检查文件名匹配
          bool nameMatch = keyword.isEmpty || name.contains(keyword);
          
          // 检查扩展名匹配
          bool extMatch = extensions.isEmpty || extensions.contains(ext);

          if (nameMatch && extMatch) {
            try {
              final stat = await entity.stat();
              setState(() {
                _results.add(FileItem(
                  path: entity.path,
                  name: entity.path.split(Platform.pathSeparator).last,
                  size: stat.size,
                  modified: stat.modified,
                  isDirectory: false,
                ));
              });
            } catch (_) {}
          }
        } else if (entity is Directory) {
          // 递归搜索子目录
          await _searchDirectory(entity, keyword, extensions);
        }
      }
    } catch (e) {
      // 权限不足等错误，跳过该目录
      debugPrint('无法访问目录: ${dir.path}');
    }
  }

  void _stopSearch() {
    setState(() => _stopRequested = true);
  }

  void _sortResults() {
    _results.sort((a, b) {
      int result;
      switch (_sortBy) {
        case 'size':
          result = a.size.compareTo(b.size);
          break;
        case 'date':
          result = a.modified.compareTo(b.modified);
          break;
        case 'name':
        default:
          result = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
      }
      return _sortAsc ? result : -result;
    });
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
           '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _openFile(String path) async {
    try {
      await Process.run('explorer', [path], runInShell: true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法打开: $e')),
      );
    }
  }

  void _openFolder(String path) async {
    try {
      final dir = File(path).parent.path;
      await Process.run('explorer', ['/select,', path], runInShell: true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法打开文件夹: $e')),
      );
    }
  }

  void _copyPath(String path) {
    Clipboard.setData(ClipboardData(text: path));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制路径'), duration: Duration(seconds: 1)),
    );
  }

  void _selectFolder() async {
    // 使用简单的文件夹选择对话框
    final result = await Process.run(
      'powershell',
      ['-Command', 'Add-Type -AssemblyName System.Windows.Forms; \$folder = New-Object System.Windows.Forms.FolderBrowserDialog; \$folder.ShowDialog() | Out-Null; \$folder.SelectedPath'],
      runInShell: true,
    );
    
    if (result.exitCode == 0) {
      final path = result.stdout.toString().trim();
      if (path.isNotEmpty) {
        setState(() => _pathController.text = path);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('文件搜索'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 搜索设置
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 搜索目录
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pathController,
                          decoration: const InputDecoration(
                            labelText: '搜索目录',
                            hintText: 'C:\\Users',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.folder),
                            isDense: true,
                          ),
                          enabled: !_isSearching,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.folder_open),
                        onPressed: _isSearching ? null : _selectFolder,
                        tooltip: '选择文件夹',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 搜索关键词和扩展名
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _searchController,
                          decoration: const InputDecoration(
                            labelText: '文件名关键词',
                            hintText: '留空搜索全部',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.search),
                            isDense: true,
                          ),
                          enabled: !_isSearching,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _extController,
                          decoration: const InputDecoration(
                            labelText: '扩展名',
                            hintText: 'txt,jpg,pdf',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.extension),
                            isDense: true,
                          ),
                          enabled: !_isSearching,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 常用扩展名快捷按钮
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildExtChip('文档', 'txt,doc,docx,pdf'),
                      _buildExtChip('图片', 'jpg,jpeg,png,gif,bmp'),
                      _buildExtChip('视频', 'mp4,avi,mkv,mov'),
                      _buildExtChip('音频', 'mp3,wav,flac,aac'),
                      _buildExtChip('压缩包', 'zip,rar,7z,tar'),
                      _buildExtChip('代码', 'dart,js,py,java,cpp'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 按钮
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _isSearching ? null : _startSearch,
                        icon: const Icon(Icons.search),
                        label: const Text('开始搜索'),
                      ),
                      const SizedBox(width: 12),
                      if (_isSearching)
                        OutlinedButton.icon(
                          onPressed: _stopSearch,
                          icon: const Icon(Icons.stop),
                          label: const Text('停止'),
                        ),
                      const Spacer(),
                      if (_isSearching)
                        Text(
                          '已扫描 $_scannedCount 个文件',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                  if (_isSearching && _currentDir.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '正在搜索: $_currentDir',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
          // 结果表头
          if (_results.isNotEmpty || _isSearching)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: theme.colorScheme.surfaceContainerHighest,
              child: Row(
                children: [
                  _buildSortableHeader('文件名', 'name', flex: 3),
                  _buildSortableHeader('大小', 'size', flex: 1),
                  _buildSortableHeader('修改时间', 'date', flex: 2),
                  const SizedBox(width: 100, child: Text('操作', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                ],
              ),
            ),
          // 结果列表
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isSearching ? Icons.hourglass_empty : Icons.search,
                          size: 64,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _isSearching ? '搜索中...' : '输入条件开始搜索',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final item = _results[index];
                      return _buildResultRow(theme, item, index);
                    },
                  ),
          ),
          // 底部统计
          if (_results.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              color: theme.colorScheme.surfaceContainerHighest,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '共 ${_results.length} 个文件，总大小 ${_formatSize(_results.fold(0, (sum, item) => sum + item.size))}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildExtChip(String label, String extensions) {
    return ActionChip(
      label: Text(label),
      onPressed: _isSearching ? null : () {
        setState(() => _extController.text = extensions);
      },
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
              _sortAsc = true;
            }
            _sortResults();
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

  Widget _buildResultRow(ThemeData theme, FileItem item, int index) {
    final ext = item.name.contains('.') ? item.name.split('.').last.toLowerCase() : '';
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: index % 2 == 0 ? null : theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
        ),
      ),
      child: Row(
        children: [
          // 文件名
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Icon(
                  _getFileIcon(ext),
                  size: 20,
                  color: _getFileColor(ext),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: item.path,
                    child: Text(
                      item.name,
                      style: const TextStyle(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 大小
          Expanded(
            flex: 1,
            child: Text(
              _formatSize(item.size),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          // 修改时间
          Expanded(
            flex: 2,
            child: Text(
              _formatDate(item.modified),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          // 操作
          SizedBox(
            width: 100,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.open_in_new, size: 16),
                  onPressed: () => _openFile(item.path),
                  tooltip: '打开文件',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.folder_open, size: 16),
                  onPressed: () => _openFolder(item.path),
                  tooltip: '打开所在文件夹',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.copy, size: 16),
                  onPressed: () => _copyPath(item.path),
                  tooltip: '复制路径',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getFileIcon(String ext) {
    switch (ext) {
      case 'pdf': return Icons.picture_as_pdf;
      case 'doc': case 'docx': return Icons.description;
      case 'xls': case 'xlsx': return Icons.table_chart;
      case 'ppt': case 'pptx': return Icons.slideshow;
      case 'txt': case 'md': return Icons.article;
      case 'jpg': case 'jpeg': case 'png': case 'gif': case 'bmp': return Icons.image;
      case 'mp4': case 'avi': case 'mkv': case 'mov': return Icons.movie;
      case 'mp3': case 'wav': case 'flac': return Icons.audio_file;
      case 'zip': case 'rar': case '7z': case 'tar': return Icons.archive;
      case 'exe': case 'msi': return Icons.apps;
      case 'dart': case 'js': case 'py': case 'java': case 'cpp': case 'c': case 'h': return Icons.code;
      default: return Icons.insert_drive_file;
    }
  }

  Color _getFileColor(String ext) {
    switch (ext) {
      case 'pdf': return Colors.red;
      case 'doc': case 'docx': return Colors.blue;
      case 'xls': case 'xlsx': return Colors.green;
      case 'ppt': case 'pptx': return Colors.orange;
      case 'jpg': case 'jpeg': case 'png': case 'gif': case 'bmp': return Colors.purple;
      case 'mp4': case 'avi': case 'mkv': case 'mov': return Colors.pink;
      case 'mp3': case 'wav': case 'flac': return Colors.teal;
      case 'zip': case 'rar': case '7z': return Colors.brown;
      case 'dart': case 'js': case 'py': case 'java': return Colors.cyan;
      default: return Colors.grey;
    }
  }
}

class FileItem {
  final String path;
  final String name;
  final int size;
  final DateTime modified;
  final bool isDirectory;

  FileItem({
    required this.path,
    required this.name,
    required this.size,
    required this.modified,
    required this.isDirectory,
  });
}
