import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AnniversaryItem {
  AnniversaryItem({
    required this.id,
    required this.title,
    required this.date,
    required this.color,
    this.description = '',
    this.repeat = false,
  });

  final int id;
  String title;
  DateTime date;
  Color color;
  String description;
  bool repeat; // 是否每年重复
}

class AnniversaryPage extends StatefulWidget {
  const AnniversaryPage({super.key});

  @override
  State<AnniversaryPage> createState() => _AnniversaryPageState();
}

class _AnniversaryPageState extends State<AnniversaryPage> {
  final List<AnniversaryItem> _anniversaries = [];
  int _nextId = 0;

  final List<Color> _colorOptions = [
    Colors.red,
    Colors.pink,
    Colors.purple,
    Colors.deepPurple,
    Colors.indigo,
    Colors.blue,
    Colors.lightBlue,
    Colors.cyan,
    Colors.teal,
    Colors.green,
    Colors.lightGreen,
    Colors.orange,
    Colors.deepOrange,
    Colors.brown,
  ];

  @override
  void initState() {
    super.initState();
    _loadSampleData();
  }

  void _loadSampleData() {
    // 添加一些示例数据
    final now = DateTime.now();
    _anniversaries.addAll([
      AnniversaryItem(
        id: _nextId++,
        title: '生日',
        date: DateTime(now.year, now.month + 1, 15),
        color: Colors.pink,
        description: '我的生日',
        repeat: true,
      ),
      AnniversaryItem(
        id: _nextId++,
        title: '纪念日',
        date: DateTime(now.year - 2, 5, 20),
        color: Colors.red,
        description: '重要的日子',
        repeat: true,
      ),
    ]);
  }

  String _calculateDays(AnniversaryItem item) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    DateTime targetDate;
    if (item.repeat) {
      // 每年重复，计算今年的纪念日
      targetDate = DateTime(now.year, item.date.month, item.date.day);
      if (targetDate.isBefore(today)) {
        // 今年的已经过了，显示明年的
        targetDate = DateTime(now.year + 1, item.date.month, item.date.day);
      }
      
      final diff = targetDate.difference(today).inDays;
      if (diff == 0) {
        return '今天';
      } else if (diff > 0) {
        return '还有 $diff 天';
      } else {
        return '已过 ${-diff} 天';
      }
    } else {
      // 不重复，计算从那个日期到现在过了多少天
      final eventDate = DateTime(item.date.year, item.date.month, item.date.day);
      final diff = today.difference(eventDate).inDays;
      
      if (diff == 0) {
        return '今天';
      } else if (diff > 0) {
        return '已过 $diff 天';
      } else {
        return '还有 ${-diff} 天';
      }
    }
  }

  String _formatDate(DateTime date) {
    return DateFormat('yyyy年MM月dd日').format(date);
  }

  Future<void> _editAnniversary({AnniversaryItem? item}) async {
    String title = item?.title ?? '';
    String description = item?.description ?? '';
    DateTime selectedDate = item?.date ?? DateTime.now();
    bool repeat = item?.repeat ?? false;
    Color selectedColor = item?.color ?? _colorOptions[0];

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
          ),
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item == null ? '新建纪念日' : '编辑纪念日',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: '标题',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.title),
                      ),
                      controller: TextEditingController(text: title),
                      onChanged: (value) => title = value,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: '描述（可选）',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.description),
                      ),
                      controller: TextEditingController(text: description),
                      onChanged: (value) => description = value,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('日期'),
                            const SizedBox(height: 8),
                            Text(
                              _formatDate(selectedDate),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime(1900),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setSheetState(() {
                                selectedDate = picked;
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today),
                          label: const Text('选择日期'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('每年重复'),
                      subtitle: const Text('在每年的这一天提醒'),
                      value: repeat,
                      onChanged: (value) {
                        setSheetState(() {
                          repeat = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text('选择颜色'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _colorOptions.map((color) {
                        final isSelected = color == selectedColor;
                        return GestureDetector(
                          onTap: () {
                            setSheetState(() {
                              selectedColor = color;
                            });
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(color: Colors.black, width: 3)
                                  : null,
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: color.withOpacity(0.5),
                                        blurRadius: 8,
                                        spreadRadius: 2,
                                      )
                                    ]
                                  : null,
                            ),
                            child: isSelected
                                ? const Icon(Icons.check, color: Colors.white)
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('保存'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );

    if (result != true) {
      return;
    }

    if (title.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请输入标题')),
        );
      }
      return;
    }

    setState(() {
      if (item == null) {
        _anniversaries.add(AnniversaryItem(
          id: _nextId++,
          title: title,
          date: selectedDate,
          color: selectedColor,
          description: description,
          repeat: repeat,
        ));
      } else {
        item.title = title;
        item.date = selectedDate;
        item.color = selectedColor;
        item.description = description;
        item.repeat = repeat;
      }
    });
  }

  void _deleteAnniversary(AnniversaryItem item) {
    setState(() {
      _anniversaries.removeWhere((a) => a.id == item.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // 排序：最近的纪念日排在前面
    final sortedAnniversaries = List<AnniversaryItem>.from(_anniversaries);
    sortedAnniversaries.sort((a, b) {
      final now = DateTime.now();
      DateTime aDate = a.date;
      DateTime bDate = b.date;

      if (a.repeat) {
        aDate = DateTime(now.year, a.date.month, a.date.day);
        if (aDate.isBefore(now)) {
          aDate = DateTime(now.year + 1, a.date.month, a.date.day);
        }
      }

      if (b.repeat) {
        bDate = DateTime(now.year, b.date.month, b.date.day);
        if (bDate.isBefore(now)) {
          bDate = DateTime(now.year + 1, b.date.month, b.date.day);
        }
      }

      return aDate.compareTo(bDate);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('纪念日'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '我的纪念日',
                      style: theme.textTheme.titleLarge,
                    ),
                    FilledButton.icon(
                      onPressed: () => _editAnniversary(),
                      icon: const Icon(Icons.add),
                      label: const Text('新建纪念日'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: sortedAnniversaries.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.event_available,
                                size: 64,
                                color: theme.disabledColor,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                '暂无纪念日',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.disabledColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '点击右上角"新建纪念日"添加',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.disabledColor,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: sortedAnniversaries.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final item = sortedAnniversaries[index];
                            final daysText = _calculateDays(item);

                            return Card(
                              elevation: 3,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      item.color.withOpacity(0.1),
                                      item.color.withOpacity(0.05),
                                    ],
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          color: item.color,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Icon(
                                          Icons.event,
                                          color: Colors.white,
                                          size: 32,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.title,
                                                    style: theme.textTheme.titleLarge?.copyWith(
                                                      color: item.color,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                if (item.repeat)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: item.color.withOpacity(0.2),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                    child: Text(
                                                      '每年',
                                                      style: theme.textTheme.bodySmall?.copyWith(
                                                        color: item.color,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _formatDate(item.date),
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                            if (item.description.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                item.description,
                                                style: theme.textTheme.bodySmall?.copyWith(
                                                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                            const SizedBox(height: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: item.color.withOpacity(0.15),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                daysText,
                                                style: theme.textTheme.titleMedium?.copyWith(
                                                  color: item.color,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        children: [
                                          IconButton(
                                            onPressed: () => _editAnniversary(item: item),
                                            icon: Icon(
                                              Icons.edit,
                                              color: item.color,
                                            ),
                                            tooltip: '编辑',
                                          ),
                                          IconButton(
                                            onPressed: () {
                                              showDialog(
                                                context: context,
                                                builder: (context) => AlertDialog(
                                                  title: const Text('确认删除'),
                                                  content: Text('确定要删除纪念日"${item.title}"吗？'),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.of(context).pop(),
                                                      child: const Text('取消'),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () {
                                                        Navigator.of(context).pop();
                                                        _deleteAnniversary(item);
                                                      },
                                                      child: const Text('删除'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                            icon: Icon(
                                              Icons.delete_outline,
                                              color: Colors.red.shade300,
                                            ),
                                            tooltip: '删除',
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
