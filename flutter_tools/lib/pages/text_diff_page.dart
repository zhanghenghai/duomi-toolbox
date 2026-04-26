import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TextDiffPage extends StatefulWidget {
  const TextDiffPage({super.key});

  @override
  State<TextDiffPage> createState() => _TextDiffPageState();
}

class _TextDiffPageState extends State<TextDiffPage> {
  final TextEditingController _leftController = TextEditingController();
  final TextEditingController _rightController = TextEditingController();
  
  List<DiffLine> _diffLines = [];
  bool _ignoreWhitespace = false;
  bool _ignoreCase = false;
  String _viewMode = 'side-by-side'; // side-by-side or unified

  @override
  void initState() {
    super.initState();
    _leftController.text = 'Hello World\nThis is line 2\nLine 3\nLine 4';
    _rightController.text = 'Hello World!\nThis is line 2\nLine 3 modified\nLine 5';
    _compareDiff();
  }

  @override
  void dispose() {
    _leftController.dispose();
    _rightController.dispose();
    super.dispose();
  }

  void _compareDiff() {
    final leftLines = _leftController.text.split('\n');
    final rightLines = _rightController.text.split('\n');
    
    final processedLeft = _ignoreWhitespace 
      ? leftLines.map((l) => l.trim()).toList() 
      : leftLines;
    final processedRight = _ignoreWhitespace 
      ? rightLines.map((l) => l.trim()).toList() 
      : rightLines;

    final diff = _calculateDiff(processedLeft, processedRight);
    
    setState(() {
      _diffLines = diff;
    });
  }

  List<DiffLine> _calculateDiff(List<String> left, List<String> right) {
    final result = <DiffLine>[];
    int i = 0, j = 0;

    while (i < left.length || j < right.length) {
      if (i >= left.length) {
        // 右侧有额外的行
        result.add(DiffLine(
          leftLine: null,
          rightLine: right[j],
          leftLineNum: null,
          rightLineNum: j + 1,
          type: DiffType.added,
        ));
        j++;
      } else if (j >= right.length) {
        // 左侧有额外的行
        result.add(DiffLine(
          leftLine: left[i],
          rightLine: null,
          leftLineNum: i + 1,
          rightLineNum: null,
          type: DiffType.deleted,
        ));
        i++;
      } else if (_linesEqual(left[i], right[j])) {
        // 相同的行
        result.add(DiffLine(
          leftLine: left[i],
          rightLine: right[j],
          leftLineNum: i + 1,
          rightLineNum: j + 1,
          type: DiffType.unchanged,
        ));
        i++;
        j++;
      } else {
        // 不同的行 - 简单处理为修改
        result.add(DiffLine(
          leftLine: left[i],
          rightLine: right[j],
          leftLineNum: i + 1,
          rightLineNum: j + 1,
          type: DiffType.modified,
        ));
        i++;
        j++;
      }
    }

    return result;
  }

  bool _linesEqual(String left, String right) {
    if (_ignoreCase) {
      return left.toLowerCase() == right.toLowerCase();
    }
    return left == right;
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  void _swapTexts() {
    final temp = _leftController.text;
    setState(() {
      _leftController.text = _rightController.text;
      _rightController.text = temp;
      _compareDiff();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('文本差异对比'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: '交换文本',
            onPressed: _swapTexts,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.view_agenda),
            tooltip: '视图模式',
            onSelected: (value) {
              setState(() => _viewMode = value);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'side-by-side',
                child: Text('左右对比'),
              ),
              const PopupMenuItem(
                value: 'unified',
                child: Text('统一视图'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 选项栏
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('忽略空白'),
                  selected: _ignoreWhitespace,
                  onSelected: (value) {
                    setState(() {
                      _ignoreWhitespace = value;
                      _compareDiff();
                    });
                  },
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('忽略大小写'),
                  selected: _ignoreCase,
                  onSelected: (value) {
                    setState(() {
                      _ignoreCase = value;
                      _compareDiff();
                    });
                  },
                ),
                const Spacer(),
                _buildStatistics(theme),
              ],
            ),
          ),

          // 输入区域
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Expanded(
                  child: _buildInputPanel(
                    theme,
                    '原始文本',
                    _leftController,
                    Icons.description,
                  ),
                ),
                Container(
                  width: 1,
                  color: theme.colorScheme.outlineVariant,
                ),
                Expanded(
                  child: _buildInputPanel(
                    theme,
                    '对比文本',
                    _rightController,
                    Icons.description_outlined,
                  ),
                ),
              ],
            ),
          ),

          Container(
            height: 1,
            color: theme.colorScheme.outlineVariant,
          ),

          // 对比结果区域
          Expanded(
            flex: 3,
            child: _viewMode == 'side-by-side'
                ? _buildSideBySideView(theme)
                : _buildUnifiedView(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildInputPanel(
    ThemeData theme,
    String title,
    TextEditingController controller,
    IconData icon,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Text(title, style: theme.textTheme.titleSmall),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => _copyToClipboard(controller.text),
                tooltip: '复制',
              ),
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  controller.clear();
                  _compareDiff();
                },
                tooltip: '清空',
              ),
            ],
          ),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(12),
            ),
            maxLines: null,
            expands: true,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            onChanged: (value) => _compareDiff(),
          ),
        ),
      ],
    );
  }

  Widget _buildStatistics(ThemeData theme) {
    int added = 0, deleted = 0, modified = 0;
    
    for (var line in _diffLines) {
      switch (line.type) {
        case DiffType.added:
          added++;
          break;
        case DiffType.deleted:
          deleted++;
          break;
        case DiffType.modified:
          modified++;
          break;
        case DiffType.unchanged:
          break;
      }
    }

    return Row(
      children: [
        _buildStatChip(theme, '新增', added, Colors.green),
        const SizedBox(width: 8),
        _buildStatChip(theme, '删除', deleted, Colors.red),
        const SizedBox(width: 8),
        _buildStatChip(theme, '修改', modified, Colors.orange),
      ],
    );
  }

  Widget _buildStatChip(ThemeData theme, String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSideBySideView(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _buildDiffColumn(theme, true),
        ),
        Container(
          width: 1,
          color: theme.colorScheme.outlineVariant,
        ),
        Expanded(
          child: _buildDiffColumn(theme, false),
        ),
      ],
    );
  }

  Widget _buildDiffColumn(ThemeData theme, bool isLeft) {
    return ListView.builder(
      itemCount: _diffLines.length,
      itemBuilder: (context, index) {
        final line = _diffLines[index];
        final text = isLeft ? line.leftLine : line.rightLine;
        final lineNum = isLeft ? line.leftLineNum : line.rightLineNum;

        if (text == null) {
          return Container(
            height: 24,
            color: theme.colorScheme.surfaceContainerHighest,
          );
        }

        Color? bgColor;
        switch (line.type) {
          case DiffType.added:
            bgColor = isLeft ? null : Colors.green.withOpacity(0.2);
            break;
          case DiffType.deleted:
            bgColor = isLeft ? Colors.red.withOpacity(0.2) : null;
            break;
          case DiffType.modified:
            bgColor = Colors.orange.withOpacity(0.2);
            break;
          case DiffType.unchanged:
            bgColor = null;
            break;
        }

        return Container(
          color: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                child: Text(
                  lineNum?.toString() ?? '',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withOpacity(0.5),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUnifiedView(ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _diffLines.length,
      itemBuilder: (context, index) {
        final line = _diffLines[index];

        if (line.type == DiffType.unchanged) {
          return _buildUnifiedLine(
            theme,
            ' ',
            line.leftLineNum,
            line.rightLineNum,
            line.leftLine ?? '',
            null,
          );
        } else if (line.type == DiffType.added) {
          return _buildUnifiedLine(
            theme,
            '+',
            null,
            line.rightLineNum,
            line.rightLine ?? '',
            Colors.green.withOpacity(0.2),
          );
        } else if (line.type == DiffType.deleted) {
          return _buildUnifiedLine(
            theme,
            '-',
            line.leftLineNum,
            null,
            line.leftLine ?? '',
            Colors.red.withOpacity(0.2),
          );
        } else {
          // Modified - show both lines
          return Column(
            children: [
              _buildUnifiedLine(
                theme,
                '-',
                line.leftLineNum,
                null,
                line.leftLine ?? '',
                Colors.red.withOpacity(0.2),
              ),
              _buildUnifiedLine(
                theme,
                '+',
                null,
                line.rightLineNum,
                line.rightLine ?? '',
                Colors.green.withOpacity(0.2),
              ),
            ],
          );
        }
      },
    );
  }

  Widget _buildUnifiedLine(
    ThemeData theme,
    String prefix,
    int? leftNum,
    int? rightNum,
    String text,
    Color? bgColor,
  ) {
    return Container(
      color: bgColor,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: Text(
              leftNum?.toString() ?? '',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: theme.colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              rightNum?.toString() ?? '',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: theme.colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ),
          SizedBox(
            width: 20,
            child: Text(
              prefix,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: prefix == '+' 
                  ? Colors.green 
                  : prefix == '-' 
                    ? Colors.red 
                    : theme.colorScheme.onSurface.withOpacity(0.3),
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

enum DiffType {
  unchanged,
  added,
  deleted,
  modified,
}

class DiffLine {
  final String? leftLine;
  final String? rightLine;
  final int? leftLineNum;
  final int? rightLineNum;
  final DiffType type;

  DiffLine({
    this.leftLine,
    this.rightLine,
    this.leftLineNum,
    this.rightLineNum,
    required this.type,
  });
}
