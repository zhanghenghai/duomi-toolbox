import 'package:flutter/material.dart';

class DateCalculatorPage extends StatefulWidget {
  const DateCalculatorPage({super.key});

  @override
  State<DateCalculatorPage> createState() => _DateCalculatorPageState();
}

class _DateCalculatorPageState extends State<DateCalculatorPage> 
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  // 日期相差计算
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 30));
  bool _includeEndDate = false;
  
  // 日期加减计算
  DateTime _baseDate = DateTime.now();
  int _addDays = 0;
  int _addMonths = 0;
  int _addYears = 0;
  
  // 工作日计算
  DateTime _workStartDate = DateTime.now();
  int _workDays = 10;
  
  // 年龄计算
  DateTime _birthDate = DateTime.now().subtract(const Duration(days: 365 * 25));
  
  // 农历相关（预留）
  // ignore: unused_field
  final List<String> _lunarMonths = [
    '正月', '二月', '三月', '四月', '五月', '六月',
    '七月', '八月', '九月', '十月', '冬月', '腊月'
  ];
  final List<String> _lunarDays = [
    '初一', '初二', '初三', '初四', '初五', '初六', '初七', '初八', '初九', '初十',
    '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十',
    '廿一', '廿二', '廿三', '廿四', '廿五', '廿六', '廿七', '廿八', '廿九', '三十'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // 计算两个日期相差
  Map<String, int> _calculateDateDiff() {
    var start = _startDate;
    var end = _endDate;
    
    if (start.isAfter(end)) {
      final temp = start;
      start = end;
      end = temp;
    }
    
    int totalDays = end.difference(start).inDays;
    if (_includeEndDate) {
      totalDays += 1;
    }
    
    int years = end.year - start.year;
    int months = end.month - start.month;
    int days = end.day - start.day;
    
    if (days < 0) {
      months -= 1;
      days += 30; // 简化
    }
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    
    int workDays = _calculateWorkDays(start, end);
    
    return {
      'totalDays': totalDays,
      'years': years,
      'months': months,
      'days': days,
      'workDays': workDays,
    };
  }

  int _calculateWorkDays(DateTime start, DateTime end) {
    int count = 0;
    var current = start;
    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      if (current.weekday != 6 && current.weekday != 7) {
        count += 1;
      }
      current = current.add(const Duration(days: 1));
    }
    return count;
  }

  // 计算日期加减
  DateTime _calculateDateAdd() {
    var result = _baseDate.add(Duration(days: _addDays));
    result = DateTime(result.year + _addYears, result.month + _addMonths, result.day);
    return result;
  }

  // 计算年龄
  Map<String, dynamic> _calculateAge() {
    final now = DateTime.now();
    int years = now.year - _birthDate.year;
    int months = now.month - _birthDate.month;
    int days = now.day - _birthDate.day;
    
    if (days < 0) {
      months -= 1;
      days += 30;
    }
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    
    final totalDays = now.difference(_birthDate).inDays;
    
    // 下次生日
    var nextBirthday = DateTime(now.year, _birthDate.month, _birthDate.day);
    if (nextBirthday.isBefore(now) || nextBirthday.isAtSameMomentAs(now)) {
      nextBirthday = DateTime(now.year + 1, _birthDate.month, _birthDate.day);
    }
    final daysToBirthday = nextBirthday.difference(now).inDays;
    
    return {
      'years': years,
      'months': months,
      'days': days,
      'totalDays': totalDays,
      'daysToBirthday': daysToBirthday,
    };
  }

  // 获取星期几
  String _getWeekday(DateTime date) {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return weekdays[date.weekday - 1];
  }

  // 获取星座
  String _getZodiac(DateTime date) {
    final month = date.month;
    final day = date.day;
    
    if ((month == 3 && day >= 21) || (month == 4 && day <= 19)) return '白羊座';
    if ((month == 4 && day >= 20) || (month == 5 && day <= 20)) return '金牛座';
    if ((month == 5 && day >= 21) || (month == 6 && day <= 21)) return '双子座';
    if ((month == 6 && day >= 22) || (month == 7 && day <= 22)) return '巨蟹座';
    if ((month == 7 && day >= 23) || (month == 8 && day <= 22)) return '狮子座';
    if ((month == 8 && day >= 23) || (month == 9 && day <= 22)) return '处女座';
    if ((month == 9 && day >= 23) || (month == 10 && day <= 22)) return '天秤座';
    if ((month == 10 && day >= 23) || (month == 11 && day <= 21)) return '天蝎座';
    if ((month == 11 && day >= 22) || (month == 12 && day <= 21)) return '射手座';
    if ((month == 12 && day >= 22) || (month == 1 && day <= 19)) return '摩羯座';
    if ((month == 1 && day >= 20) || (month == 2 && day <= 18)) return '水瓶座';
    return '双鱼座';
  }

  // 简单的农历计算（简化版，预留）
  // ignore: unused_element
  Map<String, String> _getLunar(DateTime date) {
    // 这里使用简化版，真实农历计算需要更复杂的算法
    final dayOfYear = _getDayOfYear(date);
    final lunarDay = _lunarDays[(dayOfYear - 1) % 30];
    final lunarMonth = _lunarMonths[(dayOfYear ~/ 30) % 12];
    return {'month': lunarMonth, 'day': lunarDay, 'year': '2024'};
  }

  int _getDayOfYear(DateTime date) {
    return date.difference(DateTime(date.year, 1, 1)).inDays + 1;
  }

  // 显示日期选择器
  Future<void> _selectDate(BuildContext context, bool isStart) async {
    final initialDate = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('日期计算器'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: '日期相差'),
            Tab(text: '日期加减'),
            Tab(text: '工作日'),
            Tab(text: '年龄计算'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 日期相差
          _buildDateDiffTab(theme),
          // 日期加减
          _buildDateAddTab(theme),
          // 工作日计算
          _buildWorkDayTab(theme),
          // 年龄计算
          _buildAgeTab(theme),
        ],
      ),
    );
  }

  Widget _buildDateDiffTab(ThemeData theme) {
    final diff = _calculateDateDiff();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // 日期选择
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('开始日期'),
                    subtitle: Text('${_startDate.year}年${_startDate.month}月${_startDate.day}日 ${_getWeekday(_startDate)}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _selectDate(context, true),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.event),
                    title: const Text('结束日期'),
                    subtitle: Text('${_endDate.year}年${_endDate.month}月${_endDate.day}日 ${_getWeekday(_endDate)}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _selectDate(context, false),
                  ),
                  SwitchListTile(
                    title: const Text('包含结束日期'),
                    value: _includeEndDate,
                    onChanged: (value) => setState(() => _includeEndDate = value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // 结果显示
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    '相差结果',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ResultItem(
                        label: '总天数',
                        value: '${diff['totalDays']}',
                        unit: '天',
                      ),
                      _ResultItem(
                        label: '工作日',
                        value: '${diff['workDays']}',
                        unit: '天',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ResultItem(
                        label: '年',
                        value: '${diff['years']}',
                        unit: '年',
                      ),
                      _ResultItem(
                        label: '月',
                        value: '${diff['months']}',
                        unit: '月',
                      ),
                      _ResultItem(
                        label: '日',
                        value: '${diff['days']}',
                        unit: '日',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // 详细信息
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline),
                      const SizedBox(width: 8),
                      Text('详细信息', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    label: '开始日期详细信息',
                    value: '${_startDate.year}-${_startDate.month.toString().padLeft(2, '0')}-${_startDate.day.toString().padLeft(2, '0')} ${_getWeekday(_startDate)}',
                  ),
                  _DetailRow(
                    label: '结束日期详细信息',
                    value: '${_endDate.year}-${_endDate.month.toString().padLeft(2, '0')}-${_endDate.day.toString().padLeft(2, '0')} ${_getWeekday(_endDate)}',
                  ),
                  _DetailRow(
                    label: '开始日期星座',
                    value: _getZodiac(_startDate),
                  ),
                  _DetailRow(
                    label: '结束日期星座',
                    value: _getZodiac(_endDate),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateAddTab(ThemeData theme) {
    final result = _calculateDateAdd();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // 基准日期
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_today),
              title: const Text('基准日期'),
              subtitle: Text('${_baseDate.year}年${_baseDate.month}月${_baseDate.day}日 ${_getWeekday(_baseDate)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _baseDate,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() => _baseDate = picked);
                }
              },
            ),
          ),
          const SizedBox(height: 24),
          
          // 加减选择
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            const Text('增加'),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove),
                                  onPressed: () => setState(() {
                                    if (_addYears > 0) _addYears--;
                                  }),
                                ),
                                Text('$_addYears 年', style: const TextStyle(fontWeight: FontWeight.bold)),
                                IconButton(
                                  icon: const Icon(Icons.add),
                                  onPressed: () => setState(() => _addYears++),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Text('增加'),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove),
                                  onPressed: () => setState(() {
                                    if (_addMonths > 0) _addMonths--;
                                  }),
                                ),
                                Text('$_addMonths 月', style: const TextStyle(fontWeight: FontWeight.bold)),
                                IconButton(
                                  icon: const Icon(Icons.add),
                                  onPressed: () => setState(() => _addMonths++),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Text('增加'),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove),
                                  onPressed: () => setState(() {
                                    if (_addDays > 0) _addDays--;
                                  }),
                                ),
                                Text('$_addDays 天', style: const TextStyle(fontWeight: FontWeight.bold)),
                                IconButton(
                                  icon: const Icon(Icons.add),
                                  onPressed: () => setState(() => _addDays++),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() {
                            _addYears = 0;
                            _addMonths = 0;
                            _addDays = 0;
                          }),
                          child: const Text('重置'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            setState(() {});
                          },
                          child: const Text('计算'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // 结果
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.event_available, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    '计算结果',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${result.year}年${result.month}月${result.day}日',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    _getWeekday(result),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '星座: ${_getZodiac(result)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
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

  Widget _buildWorkDayTab(ThemeData theme) {
    var resultDate = _workStartDate;
    var remainingDays = _workDays;
    
    while (remainingDays > 0) {
      if (resultDate.weekday != 6 && resultDate.weekday != 7) {
        remainingDays--;
      }
      if (remainingDays > 0) {
        resultDate = resultDate.add(const Duration(days: 1));
      }
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('开始日期'),
                    subtitle: Text('${_workStartDate.year}年${_workStartDate.month}月${_workStartDate.day}日'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _workStartDate,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => _workStartDate = picked);
                      }
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.numbers),
                    title: const Text('需要工作天数'),
                    subtitle: Text('$_workDays 天'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: () => setState(() {
                            if (_workDays > 1) _workDays--;
                          }),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () => setState(() => _workDays++),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.work, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    '完成日期',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${resultDate.year}年${resultDate.month}月${resultDate.day}日',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    _getWeekday(resultDate),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '不含周末（周六、周日）',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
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

  Widget _buildAgeTab(ThemeData theme) {
    final age = _calculateAge();
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // 出生日期选择
          Card(
            child: ListTile(
              leading: const Icon(Icons.cake),
              title: const Text('出生日期'),
              subtitle: Text('${_birthDate.year}年${_birthDate.month}月${_birthDate.day}日'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _birthDate,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  setState(() => _birthDate = picked);
                }
              },
            ),
          ),
          const SizedBox(height: 24),
          
          // 年龄结果
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.person, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    '当前年龄',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ResultItem(
                        label: '岁',
                        value: '${age['years']}',
                        unit: '岁',
                      ),
                      _ResultItem(
                        label: '月',
                        value: '${age['months']}',
                        unit: '月',
                      ),
                      _ResultItem(
                        label: '天',
                        value: '${age['days']}',
                        unit: '天',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // 详细信息
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline),
                      const SizedBox(width: 8),
                      Text('详细信息', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailRow(
                    label: '出生日期',
                    value: '${_birthDate.year}年${_birthDate.month}月${_birthDate.day}日 ${_getWeekday(_birthDate)}',
                  ),
                  _DetailRow(
                    label: '出生星座',
                    value: _getZodiac(_birthDate),
                  ),
                  _DetailRow(
                    label: '存活天数',
                    value: '${age['totalDays']} 天',
                  ),
                  _DetailRow(
                    label: '距离下次生日',
                    value: '${age['daysToBirthday']} 天',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultItem extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _ResultItem({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
