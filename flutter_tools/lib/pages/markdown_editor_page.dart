import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:io';

class MarkdownEditorPage extends StatefulWidget {
  const MarkdownEditorPage({super.key});

  @override
  State<MarkdownEditorPage> createState() => _MarkdownEditorPageState();
}

class _MarkdownEditorPageState extends State<MarkdownEditorPage> {
  final TextEditingController _controller = TextEditingController();
  bool _isPreviewMode = false;
  String _currentFileName = '未命名.md';

  @override
  void initState() {
    super.initState();
    _controller.text = _getDefaultMarkdown();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _getDefaultMarkdown() {
    return '''# Markdown 编辑器

## 功能特性

- **实时预览**：边写边看效果
- **语法高亮**：支持代码块
- **导出功能**：支持 HTML 和 PDF

## 基本语法

### 标题
使用 `#` 创建标题，`#` 的数量表示标题级别

### 列表
- 无序列表使用 `-` 或 `*`
- 有序列表使用数字

### 代码块
```dart
void main() {
  print('Hello, Markdown!');
}
```

### 表格
| 列1 | 列2 | 列3 |
|-----|-----|-----|
| 数据1 | 数据2 | 数据3 |

### 强调
**粗体** 使用 `**文本**`  
*斜体* 使用 `*文本*`

### 链接
[Flutter](https://flutter.dev)

---

开始编辑你的 Markdown 文档吧！
''';
  }

  // 插入 Markdown 语法
  void _insertMarkdown(String syntax) {
    final text = _controller.text;
    final selection = _controller.selection;
    final newText = text.replaceRange(
      selection.start,
      selection.end,
      syntax,
    );
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(
      offset: selection.start + syntax.length,
    );
  }

  // 保存为 Markdown 文件
  Future<void> _saveAsMarkdown() async {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: '保存 Markdown 文件',
        fileName: _currentFileName,
        type: FileType.custom,
        allowedExtensions: ['md'],
      );

      if (path != null) {
        final file = File(path);
        await file.writeAsString(_controller.text);
        setState(() {
          _currentFileName = path.split(Platform.pathSeparator).last;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('保存成功')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    }
  }

  // 打开 Markdown 文件
  Future<void> _openMarkdown() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown', 'txt'],
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final content = await file.readAsString();
        
        setState(() {
          _controller.text = content;
          _currentFileName = result.files.single.name;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已打开: ${result.files.single.name}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('打开失败: $e')),
        );
      }
    }
  }

  // 导出为 HTML
  Future<void> _exportAsHtml() async {
    try {
      final html = md.markdownToHtml(_controller.text);
      final fullHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$_currentFileName</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
      line-height: 1.6;
      max-width: 800px;
      margin: 0 auto;
      padding: 20px;
      color: #333;
    }
    code {
      background-color: #f4f4f4;
      padding: 2px 6px;
      border-radius: 3px;
      font-family: 'Courier New', monospace;
    }
    pre {
      background-color: #f4f4f4;
      padding: 15px;
      border-radius: 5px;
      overflow-x: auto;
    }
    table {
      border-collapse: collapse;
      width: 100%;
      margin: 15px 0;
    }
    th, td {
      border: 1px solid #ddd;
      padding: 8px;
      text-align: left;
    }
    th {
      background-color: #f4f4f4;
    }
    blockquote {
      border-left: 4px solid #ddd;
      margin: 0;
      padding-left: 15px;
      color: #666;
    }
  </style>
</head>
<body>
$html
</body>
</html>
''';

      final path = await FilePicker.platform.saveFile(
        dialogTitle: '导出为 HTML',
        fileName: _currentFileName.replaceAll('.md', '.html'),
        type: FileType.custom,
        allowedExtensions: ['html'],
      );

      if (path != null) {
        final file = File(path);
        await file.writeAsString(fullHtml);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('导出 HTML 成功')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败: $e')),
        );
      }
    }
  }

  // 导出为 PDF
  Future<void> _exportAsPdf() async {
    try {
      final pdf = pw.Document();
      
      // 简单的文本转 PDF（不解析 Markdown）
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                _currentFileName,
                style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.Paragraph(text: _controller.text),
          ],
        ),
      );

      final path = await FilePicker.platform.saveFile(
        dialogTitle: '导出为 PDF',
        fileName: _currentFileName.replaceAll('.md', '.pdf'),
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (path != null) {
        final file = File(path);
        await file.writeAsBytes(await pdf.save());
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('导出 PDF 成功')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败: $e')),
        );
      }
    }
  }

  // 复制 HTML
  Future<void> _copyHtml() async {
    final html = md.markdownToHtml(_controller.text);
    await Clipboard.setData(ClipboardData(text: html));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('HTML 已复制到剪贴板')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentFileName),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_isPreviewMode ? Icons.edit : Icons.visibility),
            tooltip: _isPreviewMode ? '编辑模式' : '预览模式',
            onPressed: () {
              setState(() {
                _isPreviewMode = !_isPreviewMode;
              });
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'open':
                  _openMarkdown();
                  break;
                case 'save':
                  _saveAsMarkdown();
                  break;
                case 'export_html':
                  _exportAsHtml();
                  break;
                case 'export_pdf':
                  _exportAsPdf();
                  break;
                case 'copy_html':
                  _copyHtml();
                  break;
                case 'new':
                  setState(() {
                    _controller.text = _getDefaultMarkdown();
                    _currentFileName = '未命名.md';
                  });
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'new', child: Text('新建')),
              const PopupMenuItem(value: 'open', child: Text('打开')),
              const PopupMenuItem(value: 'save', child: Text('保存')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'export_html', child: Text('导出为 HTML')),
              const PopupMenuItem(value: 'export_pdf', child: Text('导出为 PDF')),
              const PopupMenuItem(value: 'copy_html', child: Text('复制 HTML')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 工具栏
          if (!_isPreviewMode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                border: Border(
                  bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildToolButton(Icons.title, '标题', () => _insertMarkdown('# ')),
                    _buildToolButton(Icons.format_bold, '粗体', () => _insertMarkdown('****')),
                    _buildToolButton(Icons.format_italic, '斜体', () => _insertMarkdown('**')),
                    _buildToolButton(Icons.code, '代码', () => _insertMarkdown('`code`')),
                    _buildToolButton(Icons.link, '链接', () => _insertMarkdown('[文本](url)')),
                    _buildToolButton(Icons.image, '图片', () => _insertMarkdown('![alt](url)')),
                    _buildToolButton(Icons.format_list_bulleted, '列表', () => _insertMarkdown('- ')),
                    _buildToolButton(Icons.format_list_numbered, '有序列表', () => _insertMarkdown('1. ')),
                    _buildToolButton(Icons.format_quote, '引用', () => _insertMarkdown('> ')),
                    _buildToolButton(Icons.table_chart, '表格', () => _insertMarkdown('| 列1 | 列2 |\n|-----|-----|\n| 数据1 | 数据2 |')),
                    _buildToolButton(Icons.horizontal_rule, '分割线', () => _insertMarkdown('\n---\n')),
                  ],
                ),
              ),
            ),
          
          // 编辑器/预览区域
          Expanded(
            child: _isPreviewMode
                ? _buildPreview(theme)
                : _buildEditor(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildToolButton(IconData icon, String tooltip, VoidCallback onPressed) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: const EdgeInsets.all(8),
    );
  }

  Widget _buildEditor(ThemeData theme) {
    return TextField(
      controller: _controller,
      maxLines: null,
      expands: true,
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 14,
      ),
      decoration: const InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.all(16),
        hintText: '在此输入 Markdown 文本...',
      ),
    );
  }

  Widget _buildPreview(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surface,
      child: Markdown(
        data: _controller.text,
        selectable: true,
        styleSheet: MarkdownStyleSheet(
          h1: theme.textTheme.headlineLarge,
          h2: theme.textTheme.headlineMedium,
          h3: theme.textTheme.headlineSmall,
          p: theme.textTheme.bodyLarge,
          code: TextStyle(
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            fontFamily: 'monospace',
          ),
          codeblockDecoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}
