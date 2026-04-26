import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class TimeCalculatorPage extends StatefulWidget {
  const TimeCalculatorPage({super.key});

  @override
  State<TimeCalculatorPage> createState() => _TimeCalculatorPageState();
}

class _TimeCalculatorPageState extends State<TimeCalculatorPage> {
  String _calculationType = '时间差'; // 时间差、时间加法、时间减法
  
  // 时间差计算
  DateTime _startDate = DateTime.now();
  TimeOfDay _startTime = TimeOfDay.now();
  DateTime _endDate = DateTime.now();
  TimeOfDay _endTime = TimeOfDay.now();
  
  // 时间加减法
  DateTime _baseDate = DateTime.now();
  TimeOfDay _baseTime = TimeOfDay.now();
  int _days = 0;
  int _hours = 0;
  int _minutes = 0;
  
  bool _hasCalculated = false;
  String _result = '';

  final DateFormat _dateFormat = DateFormat('yyyy年MM月dd日');
  final DateFormat _dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm');

  void _calculate() {
    if (_calculationType == '时间差') {
      _calculateTimeDifference();
    } else if (_calculationType == '时间加法') {
      _calculateTimeAddition();
    } else {
      _calculateTimeSubtraction();
    }
  }

  void _calculateTimeDifference() {
    final start = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
      _startTime.hour,
      _startTime.minute,
    );
    
    final end = DateTime(
      _endDate.year,
      _endDate.month,
      _endDate.day,
      _endTime.hour,
      _endTime.minute,
    );

    final difference = end.difference(start);
    
    final days = difference.inDays;
    final hours = difference.inHours % 24;
    final minutes = difference.inMinutes % 60;
    final seconds = difference.inSeconds % 60;
    
    final totalHours = difference.inHours;
    final totalMinutes = difference.inMinutes;
    final totalSeconds = difference.inSeconds;

    setState(() {
      _hasCalculated = true;
      _result = _buildTimeDifferenceResult(
        days, hours, minutes, seconds,
        totalHours, totalMinutes, totalSeconds,
      );
    });
  }

  String _buildTimeDifferenceResult(
    int days, int hours, int minutes, int seconds,
    int totalHours, int totalMinutes, int totalSeconds,
  ) {
    final buffer = StringBuffer();
    
    buffer.writeln('📊 详细时间差：');
    if (days > 0) buffer.write('$days 天 ');
    if (hours > 0 || days > 0) buffer.write('$hours 小时 ');
    if (minutes > 0 || hours > 0 || days > 0) buffer.write('$minutes 分钟 ');
    buffer.writeln('$seconds 秒');
    
    buffer.writeln('\n📈 总计：');
    buffer.writeln('• $totalHours 小时');
    buffer.writeln('• $totalMinutes 分钟');
    buffer.writeln('• $totalSeconds 秒');
    
    if (days > 0) {
      final weeks = days ~/ 7;
      final remainingDays = days % 7;
      if (weeks > 0) {
        buffer.writeln('• $weeks 周 $remainingDays 天');
      }
      
      final months = days ~/ 30;
      final years = days ~/ 365;
      if (months > 0) {
        buffer.writeln('• 约 $months 个月');
      }
      if (years > 0) {
        buffer.writeln('• 约 $years 年');
      }
    }
    
    return buffer.toString();
  }

  void _calculateTimeAddition() {
    final base = DateTime(
      _baseDate.year,
      _baseDate.month,
      _baseDate.day,
      _baseTime.hour,
      _baseTime.minute,
    );
    
    final result = base.add(Duration(
      days: _days,
      hours: _hours,
      minutes: _minutes,
    ));

    setState(() {
      _hasCalculated = true;
      _result = '📅 结果时间：\n${_dateTimeFormat.format(result)}';
    });
  }

  void _calculateTimeSubtraction() {
    final base = DateTime(
      _baseDate.year,
      _baseDate.month,
      _baseDate.day,
      _baseTime.hour,
      _baseTime.minute,
    );
    
    final result = base.subtract(Duration(
      days: _days,
      hours: _hours,
      minutes: _minutes,
    ));

    setState(() {
      _hasCalculated = true;
      _result = '📅 结果时间：\n${_dateTimeFormat.format(result)}';
    });
  }

  Future<void> _selectStartDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() => _startDate = date);
    }
  }

  Future<void> _selectStartTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (time != null) {
      setState(() => _startTime = time);
    }
  }

  Future<void> _selectEndDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() => _endDate = date);
    }
  }

  Future<void> _selectEndTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (time != null) {
      setState(() => _endTime = time);
    }
  }

  Future<void> _selectBaseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _baseDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() => _baseDate = date);
    }
  }

  Future<void> _selectBaseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _baseTime,
    );
    if (time != null) {
      setState(() => _baseTime = time);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('时间计算器'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 计算类型选择
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('计算类型', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: '时间差', label: Text('时间差')),
                      ButtonSegment(value: '时间加法', label: Text('加法')),
                      ButtonSegment(value: '时间减法', label: Text('减法')),
                    ],
                    selected: {_calculationType},
                    onSelectionChanged: (Set<String> newSelection) {
                      setState(() {
                        _calculationType = newSelection.first;
                        _hasCalculated = false;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 根据类型显示不同的输入界面
          if (_calculationType == '时间差') ..._buildTimeDifferenceInputs(theme),
          if (_calculationType == '时间加法' || _calculationType == '时间减法') 
            ..._buildTimeAddSubInputs(theme),
          
          const SizedBox(height: 16),
          
          // 计算按钮
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _calculate,
              icon: const Icon(Icons.calculate),
              label: const Text('开始计算'),
            ),
          ),
          const SizedBox(height: 16),
          
          // 结果显示
          if (_hasCalculated)
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '计算结果',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      _result,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildTimeDifferenceInputs(ThemeData theme) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.play_arrow, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text('开始时间', style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectStartDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(_dateFormat.format(_startDate)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectStartTime,
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(_startTime.format(context)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.stop, color: theme.colorScheme.error),
                  const SizedBox(width: 8),
                  Text('结束时间', style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectEndDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(_dateFormat.format(_endDate)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectEndTime,
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(_endTime.format(context)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildTimeAddSubInputs(ThemeData theme) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('基准时间', style: theme.textTheme.titleSmall),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectBaseDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(_dateFormat.format(_baseDate)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectBaseTime,
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(_baseTime.format(context)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _calculationType == '时间加法' ? '增加时间' : '减少时间',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '天',
                        border: OutlineInputBorder(),
                        suffixText: '天',
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _days = int.tryParse(value) ?? 0;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '小时',
                        border: OutlineInputBorder(),
                        suffixText: '时',
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _hours = int.tryParse(value) ?? 0;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '分钟',
                        border: OutlineInputBorder(),
                        suffixText: '分',
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _minutes = int.tryParse(value) ?? 0;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }
}
