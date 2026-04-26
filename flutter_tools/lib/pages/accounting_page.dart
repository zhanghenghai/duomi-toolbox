import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class AccountingPage extends StatefulWidget {
  const AccountingPage({super.key});

  @override
  State<AccountingPage> createState() => _AccountingPageState();
}

class _AccountingPageState extends State<AccountingPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<AccountRecord> _records = [];
  double _totalIncome = 0;
  double _totalExpense = 0;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  // 支出分类
  final List<Map<String, dynamic>> _expenseCategories = [
    {'name': '餐饮', 'icon': Icons.restaurant, 'color': Colors.orange},
    {'name': '交通', 'icon': Icons.directions_bus, 'color': Colors.blue},
    {'name': '购物', 'icon': Icons.shopping_bag, 'color': Colors.pink},
    {'name': '娱乐', 'icon': Icons.movie, 'color': Colors.purple},
    {'name': '居住', 'icon': Icons.home, 'color': Colors.teal},
    {'name': '通讯', 'icon': Icons.phone, 'color': Colors.indigo},
    {'name': '医疗', 'icon': Icons.local_hospital, 'color': Colors.red},
    {'name': '教育', 'icon': Icons.school, 'color': Colors.green},
    {'name': '其他', 'icon': Icons.more_horiz, 'color': Colors.grey},
  ];

  // 收入分类
  final List<Map<String, dynamic>> _incomeCategories = [
    {'name': '工资', 'icon': Icons.work, 'color': Colors.green},
    {'name': '奖金', 'icon': Icons.card_giftcard, 'color': Colors.amber},
    {'name': '投资', 'icon': Icons.trending_up, 'color': Colors.blue},
    {'name': '兼职', 'icon': Icons.laptop, 'color': Colors.purple},
    {'name': '红包', 'icon': Icons.redeem, 'color': Colors.red},
    {'name': '其他', 'icon': Icons.more_horiz, 'color': Colors.grey},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadRecords();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final String? recordsJson = prefs.getString('accounting_records');
    if (recordsJson != null) {
      final List<dynamic> decoded = jsonDecode(recordsJson);
      setState(() {
        _records = decoded.map((e) => AccountRecord.fromJson(e)).toList();
        _calculateTotals();
      });
    }
  }

  Future<void> _saveRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(_records.map((e) => e.toJson()).toList());
    await prefs.setString('accounting_records', encoded);
  }

  void _calculateTotals() {
    _totalIncome = 0;
    _totalExpense = 0;
    for (var record in _records) {
      if (record.date.month == _selectedMonth && record.date.year == _selectedYear) {
        if (record.isIncome) {
          _totalIncome += record.amount;
        } else {
          _totalExpense += record.amount;
        }
      }
    }
  }

  List<AccountRecord> get _filteredRecords {
    return _records
        .where((r) => r.date.month == _selectedMonth && r.date.year == _selectedYear)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  void _showAddRecordDialog({bool isIncome = false}) {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    String selectedCategory = isIncome ? '工资' : '餐饮';
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isIncome ? '添加收入' : '添加支出'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 金额输入
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '金额',
                    prefixText: '¥ ',
                    border: const OutlineInputBorder(),
                    prefixIcon: Icon(
                      isIncome ? Icons.add_circle : Icons.remove_circle,
                      color: isIncome ? Colors.green : Colors.red,
                    ),
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                // 分类选择
                const Text('分类', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (isIncome ? _incomeCategories : _expenseCategories).map((cat) {
                    final isSelected = selectedCategory == cat['name'];
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(cat['icon'], size: 16, color: isSelected ? Colors.white : cat['color']),
                          const SizedBox(width: 4),
                          Text(cat['name']),
                        ],
                      ),
                      selected: isSelected,
                      selectedColor: cat['color'],
                      onSelected: (selected) {
                        if (selected) {
                          setDialogState(() => selectedCategory = cat['name']);
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                // 日期选择
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today),
                  title: Text('${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) {
                      setDialogState(() => selectedDate = date);
                    }
                  },
                ),
                const SizedBox(height: 8),
                // 备注
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: '备注（可选）',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.note),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final amount = double.tryParse(amountController.text);
                if (amount == null || amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('请输入有效金额')),
                  );
                  return;
                }
                final record = AccountRecord(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  amount: amount,
                  category: selectedCategory,
                  note: noteController.text,
                  date: selectedDate,
                  isIncome: isIncome,
                );
                setState(() {
                  _records.add(record);
                  _calculateTotals();
                });
                _saveRecords();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('已添加${isIncome ? "收入" : "支出"} ¥${amount.toStringAsFixed(2)}')),
                );
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteRecord(AccountRecord record) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除这条${record.isIncome ? "收入" : "支出"}记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _records.removeWhere((r) => r.id == record.id);
                _calculateTotals();
              });
              _saveRecords();
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = _totalIncome - _totalExpense;

    return Scaffold(
      appBar: AppBar(
        title: const Text('记账'),
        centerTitle: true,
        actions: [
          // 月份选择
          TextButton.icon(
            onPressed: () async {
              final result = await showDialog<Map<String, int>>(
                context: context,
                builder: (context) => _MonthPickerDialog(
                  selectedYear: _selectedYear,
                  selectedMonth: _selectedMonth,
                ),
              );
              if (result != null) {
                setState(() {
                  _selectedYear = result['year']!;
                  _selectedMonth = result['month']!;
                  _calculateTotals();
                });
              }
            },
            icon: const Icon(Icons.calendar_month),
            label: Text('$_selectedYear年$_selectedMonth月'),
          ),
        ],
      ),
      body: Column(
        children: [
          // 概览卡片
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primaryContainer,
                  theme.colorScheme.secondaryContainer,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  '本月结余',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '¥ ${balance.toStringAsFixed(2)}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: balance >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSummaryItem('收入', _totalIncome, Colors.green, Icons.arrow_upward),
                    Container(
                      width: 1,
                      height: 40,
                      color: theme.colorScheme.onPrimaryContainer.withOpacity(0.2),
                    ),
                    _buildSummaryItem('支出', _totalExpense, Colors.red, Icons.arrow_downward),
                  ],
                ),
              ],
            ),
          ),
          // 添加按钮
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _showAddRecordDialog(isIncome: false),
                    icon: const Icon(Icons.remove),
                    label: const Text('支出'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade400,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _showAddRecordDialog(isIncome: true),
                    icon: const Icon(Icons.add),
                    label: const Text('收入'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade400,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 记录列表
          Expanded(
            child: _filteredRecords.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long, size: 64, color: theme.colorScheme.outline),
                        const SizedBox(height: 16),
                        Text(
                          '暂无记录',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '点击上方按钮添加收支记录',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filteredRecords.length,
                    itemBuilder: (context, index) {
                      final record = _filteredRecords[index];
                      return _buildRecordItem(record);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, double amount, Color color, IconData icon) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '¥ ${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildRecordItem(AccountRecord record) {
    final theme = Theme.of(context);
    final categories = record.isIncome ? _incomeCategories : _expenseCategories;
    final category = categories.firstWhere(
      (c) => c['name'] == record.category,
      orElse: () => {'name': record.category, 'icon': Icons.help, 'color': Colors.grey},
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: (category['color'] as Color).withOpacity(0.2),
          child: Icon(category['icon'], color: category['color']),
        ),
        title: Row(
          children: [
            Text(record.category),
            if (record.note.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  record.note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          '${record.date.month}月${record.date.day}日',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${record.isIncome ? '+' : '-'}¥${record.amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: record.isIncome ? Colors.green : Colors.red,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _deleteRecord(record),
              color: theme.colorScheme.error,
            ),
          ],
        ),
      ),
    );
  }
}

// 月份选择对话框
class _MonthPickerDialog extends StatefulWidget {
  final int selectedYear;
  final int selectedMonth;

  const _MonthPickerDialog({
    required this.selectedYear,
    required this.selectedMonth,
  });

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _year = widget.selectedYear;
    _month = widget.selectedMonth;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('选择月份'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _year--),
              ),
              Text('$_year年', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _year < DateTime.now().year ? () => setState(() => _year++) : null,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(12, (index) {
              final month = index + 1;
              final isSelected = _month == month;
              final isDisabled = _year == DateTime.now().year && month > DateTime.now().month;
              return ChoiceChip(
                label: Text('$month月'),
                selected: isSelected,
                onSelected: isDisabled ? null : (selected) {
                  if (selected) {
                    setState(() => _month = month);
                  }
                },
              );
            }),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {'year': _year, 'month': _month}),
          child: const Text('确定'),
        ),
      ],
    );
  }
}

// 记账记录模型
class AccountRecord {
  final String id;
  final double amount;
  final String category;
  final String note;
  final DateTime date;
  final bool isIncome;

  AccountRecord({
    required this.id,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    required this.isIncome,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'category': category,
    'note': note,
    'date': date.toIso8601String(),
    'isIncome': isIncome,
  };

  factory AccountRecord.fromJson(Map<String, dynamic> json) => AccountRecord(
    id: json['id'],
    amount: json['amount'],
    category: json['category'],
    note: json['note'] ?? '',
    date: DateTime.parse(json['date']),
    isIncome: json['isIncome'],
  );
}
