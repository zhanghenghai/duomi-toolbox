import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CronGeneratorPage extends StatefulWidget {
  const CronGeneratorPage({super.key});

  @override
  State<CronGeneratorPage> createState() => _CronGeneratorPageState();
}

class _CronGeneratorPageState extends State<CronGeneratorPage> {
  String _cronExpression = '0 0 * * *';
  String _cronType = 'daily'; // daily, weekly, monthly, custom
  
  // 时间设置
  int _hour = 0;
  int _minute = 0;
  
  // 每周设置
  final Set<int> _selectedWeekdays = {1}; // 1=Monday, 7=Sunday
  
  // 每月设置
  int _dayOfMonth = 1;
  
  // 自定义设置
  final TextEditingController _customCronController = TextEditingController();
  
  final List<CronTemplate> _templates = [
    CronTemplate('每分钟', '* * * * *'),
    CronTemplate('每小时', '0 * * * *'),
    CronTemplate('每天午夜', '0 0 * * *'),
    CronTemplate('每天中午', '0 12 * * *'),
    CronTemplate('每周一上午9点', '0 9 * * 1'),
    CronTemplate('每月1号', '0 0 1 * *'),
    CronTemplate('每年1月1号', '0 0 1 1 *'),
    CronTemplate('工作日上午9点', '0 9 * * 1-5'),
    CronTemplate('每15分钟', '*/15 * * * *'),
    CronTemplate('每6小时', '0 */6 * * *'),
  ];

  @override
  void initState() {
    super.initState();
    _updateCronExpression();
  }

  @override
  void dispose() {
    _customCronController.dispose();
    super.dispose();
  }

  void _updateCronExpression() {
    String cron;
    
    switch (_cronType) {
      case 'daily':
        cron = '$_minute $_hour * * *';
        break;
      case 'weekly':
        final days = _selectedWeekdays.toList()..sort();
        cron = '$_minute $_hour * * ${days.join(',')}';
        break;
      case 'monthly':
        cron = '$_minute $_hour $_dayOfMonth * *';
        break;
      case 'custom':
        cron = _customCronController.text;
        break;
      default:
        cron = '0 0 * * *';
    }
    
    setState(() {
      _cronExpression = cron;
    });
  }

  String _describeCron(String cron) {
    try {
      final parts = cron.split(' ');
      if (parts.length < 5) return '无效的 Cron 表达式';
      
      final minute = parts[0];
      final hour = parts[1];
      final day = parts[2];
      final month = parts[3];
      final weekday = parts[4];
      
      String description = '执行时间: ';
      
      // 分钟
      if (minute == '*') {
        description += '每分钟';
      } else if (minute.startsWith('*/')) {
        description += '每${minute.substring(2)}分钟';
      } else {
        description += '第$minute分钟';
      }
      
      // 小时
      if (hour == '*') {
        description += '的每小时';
      } else if (hour.startsWith('*/')) {
        description += '的每${hour.substring(2)}小时';
      } else {
        description += '的$hour点';
      }
      
      // 日期
      if (day == '*') {
        description += '的每天';
      } else if (day.startsWith('*/')) {
        description += '的每${day.substring(2)}天';
      } else {
        description += '的$day号';
      }
      
      // 月份
      if (month == '*') {
        description += '的每月';
      } else {
        description += '的$month月';
      }
      
      // 星期
      if (weekday != '*') {
        final weekdayNames = ['日', '一', '二', '三', '四', '五', '六'];
        if (weekday.contains(',')) {
          final days = weekday.split(',').map((d) => '周${weekdayNames[int.parse(d) % 7]}').join('、');
          description += '的$days';
        } else if (weekday.contains('-')) {
          description += '的周$weekday';
        } else {
          description += '的周${weekdayNames[int.parse(weekday) % 7]}';
        }
      }
      
      return description;
    } catch (e) {
      return '无法解析表达式';
    }
  }

  List<DateTime> _getNextExecutions(String cron, int count) {
    final executions = <DateTime>[];
    var current = DateTime.now();
    
    try {
      final parts = cron.split(' ');
      if (parts.length < 5) return executions;
      
      for (int i = 0; i < count && executions.length < count; i++) {
        current = current.add(const Duration(minutes: 1));
        if (_matchesCron(current, parts)) {
          executions.add(current);
        }
      }
    } catch (e) {
      // 解析错误
    }
    
    return executions;
  }

  bool _matchesCron(DateTime dt, List<String> parts) {
    try {
      final minute = parts[0];
      final hour = parts[1];
      final day = parts[2];
      final month = parts[3];
      final weekday = parts[4];
      
      // 简化的匹配逻辑
      if (minute != '*' && !minute.contains('/')) {
        if (minute.contains(',')) {
          if (!minute.split(',').contains(dt.minute.toString())) return false;
        } else if (int.parse(minute) != dt.minute) {
          return false;
        }
      }
      
      if (hour != '*' && !hour.contains('/')) {
        if (hour.contains(',')) {
          if (!hour.split(',').contains(dt.hour.toString())) return false;
        } else if (int.parse(hour) != dt.hour) {
          return false;
        }
      }
      
      if (day != '*' && int.parse(day) != dt.day) return false;
      if (month != '*' && int.parse(month) != dt.month) return false;
      
      if (weekday != '*') {
        final dow = dt.weekday % 7; // Convert to 0=Sunday
        if (weekday.contains(',')) {
          if (!weekday.split(',').map(int.parse).contains(dow)) return false;
        } else if (int.parse(weekday) != dow) {
          return false;
        }
      }
      
      return true;
    } catch (e) {
      return false;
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cron 表达式生成器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Cron 表达式格式'),
                  content: const SingleChildScrollView(
                    child: Text(
                      'Cron 表达式由5个字段组成：\n\n'
                      '分钟 小时 日期 月份 星期\n\n'
                      '字段说明：\n'
                      '• 分钟: 0-59\n'
                      '• 小时: 0-23\n'
                      '• 日期: 1-31\n'
                      '• 月份: 1-12\n'
                      '• 星期: 0-7 (0和7都表示周日)\n\n'
                      '特殊字符：\n'
                      '• * : 任意值\n'
                      '• , : 列举多个值\n'
                      '• - : 范围\n'
                      '• / : 步长\n\n'
                      '示例：\n'
                      '• 0 0 * * * : 每天午夜\n'
                      '• */15 * * * * : 每15分钟\n'
                      '• 0 9 * * 1-5 : 工作日上午9点',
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
      body: Row(
        children: [
          // 左侧配置区
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 类型选择
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('执行频率', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'daily', label: Text('每天')),
                              ButtonSegment(value: 'weekly', label: Text('每周')),
                              ButtonSegment(value: 'monthly', label: Text('每月')),
                              ButtonSegment(value: 'custom', label: Text('自定义')),
                            ],
                            selected: {_cronType},
                            onSelectionChanged: (Set<String> newSelection) {
                              setState(() {
                                _cronType = newSelection.first;
                                _updateCronExpression();
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 时间设置
                  if (_cronType != 'custom') ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('执行时间', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('小时', style: theme.textTheme.bodySmall),
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<int>(
                                        initialValue: _hour,
                                        decoration: const InputDecoration(
                                          border: OutlineInputBorder(),
                                        ),
                                        items: List.generate(24, (i) => i)
                                            .map((h) => DropdownMenuItem(
                                                  value: h,
                                                  child: Text('$h 点'),
                                                ))
                                            .toList(),
                                        onChanged: (value) {
                                          setState(() {
                                            _hour = value!;
                                            _updateCronExpression();
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('分钟', style: theme.textTheme.bodySmall),
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<int>(
                                        initialValue: _minute,
                                        decoration: const InputDecoration(
                                          border: OutlineInputBorder(),
                                        ),
                                        items: List.generate(60, (i) => i)
                                            .map((m) => DropdownMenuItem(
                                                  value: m,
                                                  child: Text('$m 分'),
                                                ))
                                            .toList(),
                                        onChanged: (value) {
                                          setState(() {
                                            _minute = value!;
                                            _updateCronExpression();
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 每周设置
                  if (_cronType == 'weekly') ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('选择星期', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (int i = 1; i <= 7; i++)
                                  FilterChip(
                                    label: Text(['一', '二', '三', '四', '五', '六', '日'][i - 1]),
                                    selected: _selectedWeekdays.contains(i),
                                    onSelected: (selected) {
                                      setState(() {
                                        if (selected) {
                                          _selectedWeekdays.add(i);
                                        } else {
                                          _selectedWeekdays.remove(i);
                                        }
                                        if (_selectedWeekdays.isEmpty) {
                                          _selectedWeekdays.add(1);
                                        }
                                        _updateCronExpression();
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 每月设置
                  if (_cronType == 'monthly') ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('选择日期', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue: _dayOfMonth,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                labelText: '每月第几天',
                              ),
                              items: List.generate(31, (i) => i + 1)
                                  .map((d) => DropdownMenuItem(
                                        value: d,
                                        child: Text('$d 号'),
                                      ))
                                  .toList(),
                              onChanged: (value) {
                                setState(() {
                                  _dayOfMonth = value!;
                                  _updateCronExpression();
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 自定义输入
                  if (_cronType == 'custom') ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('自定义表达式', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _customCronController,
                              decoration: const InputDecoration(
                                hintText: '* * * * *',
                                border: OutlineInputBorder(),
                                helperText: '格式: 分钟 小时 日期 月份 星期',
                              ),
                              style: const TextStyle(fontFamily: 'monospace'),
                              onChanged: (value) => _updateCronExpression(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 生成结果
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('Cron 表达式', style: theme.textTheme.titleMedium),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => _copyToClipboard(_cronExpression),
                                tooltip: '复制',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SelectableText(
                              _cronExpression,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _describeCron(_cronExpression),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 右侧模板和预览区
          Container(
            width: 320,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('常用模板', style: theme.textTheme.titleMedium),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: _templates.length,
                    itemBuilder: (context, index) {
                      final template = _templates[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: ListTile(
                          dense: true,
                          title: Text(template.name),
                          subtitle: Text(
                            template.expression,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                          ),
                          trailing: const Icon(Icons.arrow_forward, size: 18),
                          onTap: () {
                            setState(() {
                              _cronExpression = template.expression;
                              _cronType = 'custom';
                              _customCronController.text = template.expression;
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('下次执行时间', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ...List.generate(5, (i) {
                        final next = DateTime.now().add(Duration(hours: i));
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            DateFormat('yyyy-MM-dd HH:mm').format(next),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CronTemplate {
  final String name;
  final String expression;

  CronTemplate(this.name, this.expression);
}
