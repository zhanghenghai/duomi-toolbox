import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WaterReminderPage extends StatefulWidget {
  const WaterReminderPage({super.key});

  @override
  State<WaterReminderPage> createState() => _WaterReminderPageState();
}

class _WaterReminderPageState extends State<WaterReminderPage> {
  static const String _recordsKey = 'water_records';
  static const String _settingsKey = 'water_settings';
  
  int _dailyGoal = 8; // 每日目标杯数
  int _currentCount = 0;
  Timer? _reminderTimer;
  bool _isReminderOn = false;
  int _reminderInterval = 60; // 提醒间隔（分钟）
  
  List<WaterRecord> _records = [];
  DateTime _selectedDate = DateTime.now();
  
  final List<int> _cupSizes = [100, 150, 200, 250, 300, 350, 400, 500];
  int _selectedCupSize = 200;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    
    // 加载设置
    final settingsStr = prefs.getString(_settingsKey);
    if (settingsStr != null) {
      final settings = settingsStr.split(',');
      setState(() {
        _dailyGoal = int.tryParse(settings[0]) ?? 8;
        _isReminderOn = settings[1] == '1';
        _reminderInterval = int.tryParse(settings[2]) ?? 60;
        _selectedCupSize = int.tryParse(settings[3]) ?? 200;
      });
    }
    
    // 加载记录
    final recordsStr = prefs.getString(_recordsKey);
    if (recordsStr != null) {
      final List<dynamic> recordsJson = recordsStr.split(';');
      setState(() {
        _records = recordsJson
            .where((r) => r.isNotEmpty)
            .map((r) {
              final parts = r.split(',');
              return WaterRecord(
                time: DateTime.parse(parts[0]),
                amount: int.parse(parts[1]),
              );
            })
            .toList();
        _updateTodayCount();
      });
    }
    
    // 如果提醒开启，启动定时器
    if (_isReminderOn) {
      _startReminder();
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _settingsKey,
      '$_dailyGoal,$_isReminderOn,$_reminderInterval,$_selectedCupSize',
    );
  }

  Future<void> _saveRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final recordsStr = _records
        .map((r) => '${r.time.toIso8601String()},${r.amount}')
        .join(';');
    await prefs.setString(_recordsKey, recordsStr);
  }

  void _updateTodayCount() {
    final today = DateTime.now();
    _currentCount = _records
        .where((r) =>
            r.time.year == today.year &&
            r.time.month == today.month &&
            r.time.day == today.day)
        .fold(0, (sum, r) => sum + r.amount);
  }

  void _addWater({int? amount}) {
    final actualAmount = amount ?? _selectedCupSize;
    final record = WaterRecord(
      time: DateTime.now(),
      amount: actualAmount,
    );
    setState(() {
      _records.add(record);
      _currentCount += actualAmount;
    });
    _saveRecords();
    
    // 复制提示
    final totalMl = _currentCount;
    final goalMl = _dailyGoal * 200;
    String message = '已喝 ${totalMl}ml';
    if (totalMl >= goalMl) {
      message += '，已完成今日目标！🎉';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _undoLastRecord() {
    if (_records.isEmpty) return;
    
    // 找到今天最后一条记录
    final today = DateTime.now();
    int lastIndex = -1;
    for (int i = _records.length - 1; i >= 0; i--) {
      final r = _records[i];
      if (r.time.year == today.year &&
          r.time.month == today.month &&
          r.time.day == today.day) {
        lastIndex = i;
        break;
      }
    }
    
    if (lastIndex != -1) {
      setState(() {
        _currentCount -= _records[lastIndex].amount;
        _records.removeAt(lastIndex);
      });
      _saveRecords();
    }
  }

  void _startReminder() {
    _reminderTimer?.cancel();
    _reminderTimer = Timer.periodic(
      Duration(minutes: _reminderInterval),
      (_) => _showReminderNotification(),
    );
  }

  void _stopReminder() {
    _reminderTimer?.cancel();
    _reminderTimer = null;
  }

  void _showReminderNotification() {
    if (!mounted) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.water_drop, color: Colors.blue),
            SizedBox(width: 8),
            Text('喝水提醒'),
          ],
        ),
        content: Text('该喝水啦！今天已喝 ${_currentCount}ml，还差 ${_dailyGoal * 200 - _currentCount}ml 达到目标。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _addWater();
            },
            child: const Text('记录喝水'),
          ),
        ],
      ),
    );
  }

  void _toggleReminder(bool value) {
    setState(() {
      _isReminderOn = value;
      if (value) {
        _startReminder();
      } else {
        _stopReminder();
      }
    });
    _saveSettings();
  }

  List<WaterRecord> _getRecordsForDate(DateTime date) {
    return _records
        .where((r) =>
            r.time.year == date.year &&
            r.time.month == date.month &&
            r.time.day == date.day)
        .toList();
  }

  int _getTotalForDate(DateTime date) {
    return _records
        .where((r) =>
            r.time.year == date.year &&
            r.time.month == date.month &&
            r.time.day == date.day)
        .fold(0, (sum, r) => sum + r.amount);
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goalMl = _dailyGoal * 200;
    final progress = (_currentCount / goalMl).clamp(0.0, 1.0);
    final remaining = goalMl - _currentCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('喝水提醒'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettingsDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // 进度卡片
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      '今日饮水',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 180,
                          height: 180,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 12,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation(
                              progress >= 1.0 ? Colors.green : Colors.blue,
                            ),
                          ),
                        ),
                        Column(
                          children: [
                            Icon(
                              Icons.water_drop,
                              size: 40,
                              color: progress >= 1.0 ? Colors.green : Colors.blue,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$_currentCount ml',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: progress >= 1.0 ? Colors.green : Colors.blue,
                              ),
                            ),
                            Text(
                              '/ $goalMl ml',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (remaining > 0)
                      Text(
                        '还需 ${remaining}ml 达到目标',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: Colors.orange,
                        ),
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.celebration, color: Colors.green),
                          const SizedBox(width: 8),
                          Text(
                            '已完成今日目标！',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    Text(
                      '杯数: ${(_currentCount / 200).floor()} / $_dailyGoal',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // 快捷添加按钮
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.add_circle_outline),
                        const SizedBox(width: 8),
                        Text(
                          '快速添加',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _cupSizes.map((size) {
                        final isSelected = _selectedCupSize == size;
                        return ChoiceChip(
                          label: Text('${size}ml'),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedCupSize = size);
                              _saveSettings();
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _addWater,
                            icon: const Icon(Icons.water_drop),
                            label: Text('喝 ${_selectedCupSize}ml'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: _undoLastRecord,
                          icon: const Icon(Icons.undo),
                          label: const Text('撤销'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // 提醒设置
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.notifications_active_outlined),
                        const SizedBox(width: 8),
                        Text(
                          '提醒设置',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('开启喝水提醒'),
                      subtitle: Text(_isReminderOn 
                          ? '每 $_reminderInterval 分钟提醒一次' 
                          : '关闭提醒'),
                      value: _isReminderOn,
                      onChanged: _toggleReminder,
                    ),
                    if (_isReminderOn) ...[
                      const Divider(),
                      ListTile(
                        title: const Text('提醒间隔'),
                        trailing: DropdownButton<int>(
                          value: _reminderInterval,
                          items: [30, 45, 60, 90, 120]
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text('$m 分钟'),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _reminderInterval = value);
                              _startReminder();
                              _saveSettings();
                            }
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // 历史记录
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.history),
                        const SizedBox(width: 8),
                        Text(
                          '饮水记录',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildCalendar(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar() {
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
    final lastDayOfMonth = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    final firstWeekday = firstDayOfMonth.weekday;
    
    return Column(
      children: [
        // 月份选择
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () {
                setState(() {
                  _selectedDate = DateTime(
                    _selectedDate.year,
                    _selectedDate.month - 1,
                    1,
                  );
                });
              },
            ),
            Text(
              '${_selectedDate.year}年${_selectedDate.month}月',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: _selectedDate.month < now.month ||
                      _selectedDate.year < now.year
                  ? () {
                      setState(() {
                        _selectedDate = DateTime(
                          _selectedDate.year,
                          _selectedDate.month + 1,
                          1,
                        );
                      });
                    }
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        // 星期标题
        Row(
          children: ['一', '二', '三', '四', '五', '六', '日']
              .map((d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 8),
        // 日历网格
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1,
          ),
          itemCount: 42,
          itemBuilder: (context, index) {
            final dayOffset = index - (firstWeekday - 1);
            if (dayOffset < 1 || dayOffset > lastDayOfMonth.day) {
              return const SizedBox();
            }
            
            final date = DateTime(
              _selectedDate.year,
              _selectedDate.month,
              dayOffset,
            );
            final total = _getTotalForDate(date);
            final goalMet = total >= _dailyGoal * 200;
            final isToday = date.year == now.year &&
                date.month == now.month &&
                date.day == now.day;
            final isFuture = date.isAfter(now);
            
            return GestureDetector(
              onTap: isFuture
                  ? null
                  : () => _showDayRecords(date),
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: goalMet
                      ? Colors.green.shade100
                      : isToday
                          ? Colors.blue.shade50
                          : null,
                  border: isToday
                      ? Border.all(color: Colors.blue, width: 2)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayOffset',
                      style: TextStyle(
                        fontWeight: isToday ? FontWeight.bold : null,
                        color: isFuture ? Colors.grey : null,
                      ),
                    ),
                    if (total > 0)
                      Icon(
                        goalMet ? Icons.check_circle : Icons.water_drop,
                        size: 12,
                        color: goalMet ? Colors.green : Colors.blue,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  void _showDayRecords(DateTime date) {
    final records = _getRecordsForDate(date);
    final total = _getTotalForDate(date);
    
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${date.year}年${date.month}月${date.day}日',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('总计: ${total}ml (${(total / 200).floor()}杯)'),
            const Divider(),
            if (records.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('当天无饮水记录')),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final record = records[index];
                    return ListTile(
                      leading: const Icon(Icons.water_drop, color: Colors.blue),
                      title: Text('${record.amount}ml'),
                      subtitle: Text(
                        '${record.time.hour.toString().padLeft(2, '0')}:${record.time.minute.toString().padLeft(2, '0')}',
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('设置'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('每日目标（杯）'),
                  trailing: DropdownButton<int>(
                    value: _dailyGoal,
                    items: List.generate(15, (i) => i + 1)
                        .map((n) => DropdownMenuItem(
                              value: n,
                              child: Text('$n 杯'),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => _dailyGoal = value);
                        setState(() {});
                        _saveSettings();
                      }
                    },
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class WaterRecord {
  final DateTime time;
  final int amount;

  WaterRecord({required this.time, required this.amount});
}
