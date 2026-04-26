import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class TimestampConverterPage extends StatefulWidget {
  const TimestampConverterPage({super.key});

  @override
  State<TimestampConverterPage> createState() => _TimestampConverterPageState();
}

class _TimestampConverterPageState extends State<TimestampConverterPage> {
  final TextEditingController _timestampController = TextEditingController();
  DateTime _selectedDateTime = DateTime.now();
  String _timestampUnit = 'seconds'; // seconds or milliseconds
  
  final List<String> _timezones = [
    'Local',
    'UTC',
    'UTC+8 (Beijing)',
    'UTC+9 (Tokyo)',
    'UTC-5 (New York)',
    'UTC-8 (Los Angeles)',
    'UTC+0 (London)',
  ];

  @override
  void initState() {
    super.initState();
    _updateTimestamp();
  }

  @override
  void dispose() {
    _timestampController.dispose();
    super.dispose();
  }

  void _updateTimestamp() {
    final timestamp = _timestampUnit == 'seconds'
        ? _selectedDateTime.millisecondsSinceEpoch ~/ 1000
        : _selectedDateTime.millisecondsSinceEpoch;
    _timestampController.text = timestamp.toString();
  }

  void _parseTimestamp() {
    try {
      final input = _timestampController.text.trim();
      if (input.isEmpty) return;

      int timestamp = int.parse(input);
      
      // 自动判断单位（如果数字很大，可能是毫秒）
      if (timestamp > 10000000000) {
        setState(() {
          _timestampUnit = 'milliseconds';
          _selectedDateTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
        });
      } else {
        setState(() {
          _timestampUnit = 'seconds';
          _selectedDateTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无效的时间戳: $e')),
      );
    }
  }

  void _setCurrentTime() {
    setState(() {
      _selectedDateTime = DateTime.now();
      _updateTimestamp();
    });
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  String _formatDateTime(DateTime dt, String format) {
    try {
      return DateFormat(format).format(dt);
    } catch (e) {
      return dt.toString();
    }
  }

  DateTime _convertToTimezone(DateTime dt, String timezone) {
    if (timezone == 'Local') return dt.toLocal();
    if (timezone == 'UTC') return dt.toUtc();
    
    // 简单的时区转换
    final offset = _getTimezoneOffset(timezone);
    return dt.toUtc().add(Duration(hours: offset));
  }

  int _getTimezoneOffset(String timezone) {
    if (timezone.contains('+8')) return 8;
    if (timezone.contains('+9')) return 9;
    if (timezone.contains('-5')) return -5;
    if (timezone.contains('-8')) return -8;
    if (timezone.contains('+0')) return 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('时间戳转换器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.access_time),
            tooltip: '当前时间',
            onPressed: _setCurrentTime,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 时间戳输入
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Unix 时间戳', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _timestampController,
                            decoration: const InputDecoration(
                              hintText: '输入时间戳...',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.numbers),
                            ),
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: _parseTimestamp,
                          icon: const Icon(Icons.arrow_forward),
                          label: const Text('转换'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'seconds', label: Text('秒')),
                        ButtonSegment(value: 'milliseconds', label: Text('毫秒')),
                      ],
                      selected: {_timestampUnit},
                      onSelectionChanged: (Set<String> newSelection) {
                        setState(() {
                          _timestampUnit = newSelection.first;
                          _updateTimestamp();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 日期时间选择
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('日期时间', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: _selectedDateTime,
                                firstDate: DateTime(1970),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setState(() {
                                  _selectedDateTime = DateTime(
                                    date.year,
                                    date.month,
                                    date.day,
                                    _selectedDateTime.hour,
                                    _selectedDateTime.minute,
                                    _selectedDateTime.second,
                                  );
                                  _updateTimestamp();
                                });
                              }
                            },
                            icon: const Icon(Icons.calendar_today),
                            label: Text(_formatDateTime(_selectedDateTime, 'yyyy-MM-dd')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
                              );
                              if (time != null) {
                                setState(() {
                                  _selectedDateTime = DateTime(
                                    _selectedDateTime.year,
                                    _selectedDateTime.month,
                                    _selectedDateTime.day,
                                    time.hour,
                                    time.minute,
                                    _selectedDateTime.second,
                                  );
                                  _updateTimestamp();
                                });
                              }
                            },
                            icon: const Icon(Icons.access_time),
                            label: Text(_formatDateTime(_selectedDateTime, 'HH:mm:ss')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 格式化输出
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('格式化输出', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    _buildFormatItem(theme, 'ISO 8601', _selectedDateTime.toIso8601String()),
                    _buildFormatItem(theme, 'RFC 2822', _formatDateTime(_selectedDateTime, 'EEE, dd MMM yyyy HH:mm:ss')),
                    _buildFormatItem(theme, 'YYYY-MM-DD HH:mm:ss', _formatDateTime(_selectedDateTime, 'yyyy-MM-dd HH:mm:ss')),
                    _buildFormatItem(theme, 'YYYY/MM/DD', _formatDateTime(_selectedDateTime, 'yyyy/MM/dd')),
                    _buildFormatItem(theme, 'MM/DD/YYYY', _formatDateTime(_selectedDateTime, 'MM/dd/yyyy')),
                    _buildFormatItem(theme, 'DD.MM.YYYY', _formatDateTime(_selectedDateTime, 'dd.MM.yyyy')),
                    _buildFormatItem(theme, '中文格式', _formatDateTime(_selectedDateTime, 'yyyy年MM月dd日 HH:mm:ss')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 多时区显示
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('多时区显示', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ..._timezones.map((tz) {
                      final convertedTime = _convertToTimezone(_selectedDateTime, tz);
                      return _buildFormatItem(
                        theme,
                        tz,
                        _formatDateTime(convertedTime, 'yyyy-MM-dd HH:mm:ss'),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 相对时间
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('相对时间', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    _buildRelativeTime(theme),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatItem(ThemeData theme, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () => _copyToClipboard(value),
            tooltip: '复制',
          ),
        ],
      ),
    );
  }

  Widget _buildRelativeTime(ThemeData theme) {
    final now = DateTime.now();
    final difference = _selectedDateTime.difference(now);
    
    String relativeText;
    if (difference.isNegative) {
      final absDiff = difference.abs();
      if (absDiff.inDays > 365) {
        relativeText = '${absDiff.inDays ~/ 365} 年前';
      } else if (absDiff.inDays > 30) {
        relativeText = '${absDiff.inDays ~/ 30} 个月前';
      } else if (absDiff.inDays > 0) {
        relativeText = '${absDiff.inDays} 天前';
      } else if (absDiff.inHours > 0) {
        relativeText = '${absDiff.inHours} 小时前';
      } else if (absDiff.inMinutes > 0) {
        relativeText = '${absDiff.inMinutes} 分钟前';
      } else {
        relativeText = '${absDiff.inSeconds} 秒前';
      }
    } else {
      if (difference.inDays > 365) {
        relativeText = '${difference.inDays ~/ 365} 年后';
      } else if (difference.inDays > 30) {
        relativeText = '${difference.inDays ~/ 30} 个月后';
      } else if (difference.inDays > 0) {
        relativeText = '${difference.inDays} 天后';
      } else if (difference.inHours > 0) {
        relativeText = '${difference.inHours} 小时后';
      } else if (difference.inMinutes > 0) {
        relativeText = '${difference.inMinutes} 分钟后';
      } else {
        relativeText = '${difference.inSeconds} 秒后';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule, color: theme.colorScheme.onPrimaryContainer),
          const SizedBox(width: 12),
          Text(
            relativeText,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}
