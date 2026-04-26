import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:path/path.dart' as path;

class BatchRenamePage extends StatefulWidget {
  const BatchRenamePage({super.key});

  @override
  State<BatchRenamePage> createState() => _BatchRenamePageState();
}

class _BatchRenamePageState extends State<BatchRenamePage> {
  final List<File> _filesToRename = [];
  final TextEditingController _prefixController = TextEditingController();
  final TextEditingController _suffixController = TextEditingController();
  final TextEditingController _replaceFromController = TextEditingController();
  final TextEditingController _replaceToController = TextEditingController();
  int _startNumber = 1;
  bool _addNumbering = false;
  
  @override
  void dispose() {
    _prefixController.dispose();
    _suffixController.dispose();
    _replaceFromController.dispose();
    _replaceToController.dispose();
    super.dispose();
  }

  // 选择文件
  Future<void> _pickFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
      );

      if (result != null) {
        setState(() {
          _filesToRename.addAll(
            result.paths.where((p) => p != null).map((p) => File(p!))
          );
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已添加 ${result.files.length} 个文件')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('添加失败: $e')),
        );
      }
    }
  }

  // 生成新文件名
  String _getNewFileName(File file, int index) {
    final fileName = path.basenameWithoutExtension(file.path);
    final extension = path.extension(file.path);
    
    String newName = fileName;
    
    // 替换文本
    if (_replaceFromController.text.isNotEmpty) {
      newName = newName.replaceAll(_replaceFromController.text, _replaceToController.text);
    }
    
    // 添加前缀
    if (_prefixController.text.isNotEmpty) {
      newName = _prefixController.text + newName;
    }
    
    // 添加后缀
    if (_suffixController.text.isNotEmpty) {
      newName = newName + _suffixController.text;
    }
    
    // 添加序号
    if (_addNumbering) {
      final number = (_startNumber + index).toString().padLeft(3, '0');
      newName = '$newName-$number';
    }
    
    return newName + extension;
  }

  // 执行重命名
  Future<void> _renameFiles() async {
    if (_filesToRename.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先添加文件')),
      );
      return;
    }

    // 确认对话框
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认重命名'),
        content: Text('确定要重命名 ${_filesToRename.length} 个文件吗？\n\n此操作不可撤销！'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      int successCount = 0;
      int failCount = 0;
      
      for (int i = 0; i < _filesToRename.length; i++) {
        try {
          final file = _filesToRename[i];
          final newFileName = _getNewFileName(file, i);
          final newPath = path.join(path.dirname(file.path), newFileName);
          
          await file.rename(newPath);
          successCount++;
        } catch (e) {
          failCount++;
        }
      }

      setState(() {
        _filesToRename.clear();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('重命名完成：成功 $successCount 个，失败 $failCount 个'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('重命名失败: $e')),
        );
      }
    }
  }

  // 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('批量重命名'),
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
                      '批量重命名工具\n\n'
                      '功能说明：\n\n'
                      '1. 添加前缀/后缀\n'
                      '   • 在文件名前/后添加固定文本\n'
                      '   • 支持中英文和特殊字符\n\n'
                      '2. 文本替换\n'
                      '   • 替换文件名中的指定文本\n'
                      '   • 支持批量查找替换\n\n'
                      '3. 自动编号\n'
                      '   • 添加三位数序号（001, 002...）\n'
                      '   • 可设置起始序号\n\n'
                      '4. 实时预览\n'
                      '   • 显示重命名前后对比\n'
                      '   • 绿色显示新文件名\n\n'
                      '注意事项：\n'
                      '• 重命名操作不可撤销\n'
                      '• 确保文件未被占用\n'
                      '• 避免重复文件名',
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
          // 重命名选项
          Container(
            padding: const EdgeInsets.all(16),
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
                    Icon(Icons.edit, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('重命名规则', style: TextStyle(fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prefixController,
                        decoration: const InputDecoration(
                          labelText: '前缀',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.arrow_forward),
                        ),
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _suffixController,
                        decoration: const InputDecoration(
                          labelText: '后缀',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.arrow_back),
                        ),
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replaceFromController,
                        decoration: const InputDecoration(
                          labelText: '替换文本（原）',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.find_replace),
                        ),
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _replaceToController,
                        decoration: const InputDecoration(
                          labelText: '替换文本（新）',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.swap_horiz),
                        ),
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Checkbox(
                      value: _addNumbering,
                      onChanged: (value) {
                        setState(() {
                          _addNumbering = value ?? false;
                        });
                      },
                    ),
                    const Text('添加序号'),
                    const SizedBox(width: 12),
                    if (_addNumbering) ...[
                      const Text('起始序号：'),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          keyboardType: TextInputType.number,
                          controller: TextEditingController(text: _startNumber.toString()),
                          onChanged: (value) {
                            setState(() {
                              _startNumber = int.tryParse(value) ?? 1;
                            });
                          },
                        ),
                      ),
                    ],
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _pickFiles,
                      icon: const Icon(Icons.add),
                      label: const Text('添加文件'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _filesToRename.isEmpty ? null : _renameFiles,
                      icon: const Icon(Icons.drive_file_rename_outline),
                      label: const Text('执行重命名'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // 文件列表
          Expanded(
            child: _filesToRename.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.folder_open_outlined,
                          size: 100,
                          color: theme.colorScheme.onSurface.withOpacity(0.3),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '请添加要重命名的文件',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '点击"添加文件"按钮选择文件',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filesToRename.length,
                    itemBuilder: (context, index) {
                      final file = _filesToRename[index];
                      final oldName = path.basename(file.path);
                      final newName = _getNewFileName(file, index);
                      final stat = file.statSync();
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.insert_drive_file),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                oldName,
                                style: const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                  color: Colors.grey,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                newName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            _formatFileSize(stat.size),
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () {
                              setState(() {
                                _filesToRename.removeAt(index);
                              });
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
