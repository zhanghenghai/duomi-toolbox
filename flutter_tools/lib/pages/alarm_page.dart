import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tools/tray_service.dart';
import 'package:flutter_tools/windows_notification_service.dart';

enum AlarmRepeat {
  once,
  daily,
  weekdays,
}

class AlarmItem {
  AlarmItem({
    required this.id,
    required this.time,
    required this.repeat,
    this.enabled = true,
    this.nextDateTime,
  });

  final int id;
  TimeOfDay time;
  AlarmRepeat repeat;
  bool enabled;
  DateTime? nextDateTime;
}

class AlarmPage extends StatefulWidget {
  const AlarmPage({super.key});

  @override
  State<AlarmPage> createState() => _AlarmPageState();
}

class _AlarmPageState extends State<AlarmPage> {
  final List<AlarmItem> _alarms = [];
  final Map<int, Timer> _timers = {};
  int _nextId = 0;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  @override
  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    // 仅在移动端（Android/iOS）初始化本地通知，避免在 Windows 等平台抛异常。
    if (!Platform.isAndroid && !Platform.isIOS) {
      return;
    }
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initializationSettings = InitializationSettings(android: android);
      await _notifications.initialize(initializationSettings);
    } catch (_) {}
  }

  DateTime _buildNextDateTime(TimeOfDay time, AlarmRepeat repeat) {
    final now = DateTime.now();
    DateTime candidate =
        DateTime(now.year, now.month, now.day, time.hour, time.minute);

    bool isWeekday(DateTime d) => d.weekday >= DateTime.monday && d.weekday <= DateTime.friday;

    if (repeat == AlarmRepeat.once || repeat == AlarmRepeat.daily) {
      if (candidate.isBefore(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    if (!isWeekday(candidate) || candidate.isBefore(now)) {
      do {
        candidate = candidate.add(const Duration(days: 1));
      } while (!isWeekday(candidate));
    }
    return candidate;
  }

  void _scheduleAlarm(AlarmItem alarm) {
    _timers[alarm.id]?.cancel();

    if (!alarm.enabled) {
      _timers.remove(alarm.id);
      return;
    }

    alarm.nextDateTime = _buildNextDateTime(alarm.time, alarm.repeat);
    final diff = alarm.nextDateTime!.difference(DateTime.now());
    if (diff.isNegative) {
      return;
    }
    _timers[alarm.id] = Timer(diff, () => _onAlarmTriggered(alarm.id));
    setState(() {});
  }

  Future<void> _showNotification(AlarmItem alarm) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'alarm_channel',
        '闹钟提醒',
        importance: Importance.max,
        priority: Priority.high,
      );
      const notificationDetails = NotificationDetails(android: androidDetails);

      await _notifications.show(
        alarm.id,
        '闹钟',
        '时间到了：${_formatTime(alarm.time)}',
        notificationDetails,
      );
    } catch (_) {
    }
  }

  Future<void> _onAlarmTriggered(int id) async {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index == -1) {
      return;
    }
    final alarm = _alarms[index];

    if (!mounted) {
      return;
    }

    _timers.remove(id);

    await _showNotification(alarm);

    if (Platform.isWindows) {
      await WindowsNotificationService.instance.showAlarmNotification(
        '闹钟',
        '时间到了：${_formatTime(alarm.time)}',
      );
      await TrayService.instance
          .showBalloon('闹钟', '时间到了：${_formatTime(alarm.time)}');
    }

    if (!mounted) {
      return;
    }

    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('时间到了'),
          content: Text('当前时间：${_formatTime(alarm.time)}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (alarm.repeat == AlarmRepeat.once) {
      setState(() {
        alarm.enabled = false;
        alarm.nextDateTime = null;
      });
    } else {
      _scheduleAlarm(alarm);
    }
  }

  String _formatTime(TimeOfDay time) {
    return time.format(context);
  }

  String _repeatLabel(AlarmRepeat repeat) {
    switch (repeat) {
      case AlarmRepeat.once:
        return '仅一次';
      case AlarmRepeat.daily:
        return '每天';
      case AlarmRepeat.weekdays:
        return '工作日';
    }
  }

  String? _remainingText(AlarmItem alarm) {
    final target = alarm.nextDateTime;
    if (target == null) return null;
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) return null;
    final hours = diff.inHours;
    final minutes = diff.inMinutes.remainder(60);
    final seconds = diff.inSeconds.remainder(60);
    if (hours > 0) {
      return '剩余 $hours小时$minutes分$seconds秒';
    } else if (minutes > 0) {
      return '剩余 $minutes分$seconds秒';
    } else {
      return '剩余 $seconds秒';
    }
  }

  Future<void> _editAlarm({AlarmItem? alarm}) async {
    TimeOfDay selectedTime = alarm?.time ?? TimeOfDay.now();
    AlarmRepeat repeat = alarm?.repeat ?? AlarmRepeat.once;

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
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        alarm == null ? '新建闹钟' : '编辑闹钟',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('时间'),
                          const SizedBox(height: 8),
                          Text(
                            _formatTime(selectedTime),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ],
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setSheetState(() {
                              selectedTime = picked;
                            });
                          }
                        },
                        icon: const Icon(Icons.schedule),
                        label: const Text('选择时间'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Text('重复'),
                      const SizedBox(width: 16),
                      DropdownButton<AlarmRepeat>(
                        value: repeat,
                        items: AlarmRepeat.values
                            .map(
                              (e) => DropdownMenuItem(
                                value: e,
                                child: Text(_repeatLabel(e)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setSheetState(() {
                            repeat = value;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('保存'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );

    if (result != true) {
      return;
    }

    setState(() {
      if (alarm == null) {
        final newAlarm = AlarmItem(
          id: _nextId++,
          time: selectedTime,
          repeat: repeat,
          enabled: true,
        );
        _alarms.add(newAlarm);
        _scheduleAlarm(newAlarm);
      } else {
        alarm.time = selectedTime;
        alarm.repeat = repeat;
        alarm.enabled = true;
        _scheduleAlarm(alarm);
      }
    });
  }

  void _deleteAlarm(AlarmItem alarm) {
    _timers[alarm.id]?.cancel();
    _timers.remove(alarm.id);
    setState(() {
      _alarms.removeWhere((a) => a.id == alarm.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('闹钟'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '闹钟列表',
                      style: theme.textTheme.titleLarge,
                    ),
                    FilledButton.icon(
                      onPressed: () => _editAlarm(),
                      icon: const Icon(Icons.add_alarm),
                      label: const Text('新建闹钟'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _alarms.isEmpty
                      ? Center(
                          child: Text(
                            '暂无闹钟，点击右上角“新建闹钟”添加。',
                            style: theme.textTheme.bodyMedium,
                          ),
                        )
                      : ListView.separated(
                          itemCount: _alarms.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final alarm = _alarms[index];
                            final remaining = _remainingText(alarm);
                            return Card(
                              child: ListTile(
                                leading: Icon(
                                  Icons.alarm,
                                  color: alarm.enabled
                                      ? theme.colorScheme.primary
                                      : theme.disabledColor,
                                ),
                                title: Text(
                                  _formatTime(alarm.time),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: alarm.enabled
                                        ? theme.colorScheme.primary
                                        : theme.disabledColor,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_repeatLabel(alarm.repeat)),
                                    if (remaining != null)
                                      Text(
                                        remaining,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(
                                      value: alarm.enabled,
                                      onChanged: (value) {
                                        setState(() {
                                          alarm.enabled = value;
                                        });
                                        _scheduleAlarm(alarm);
                                      },
                                    ),
                                    IconButton(
                                      onPressed: () => _editAlarm(alarm: alarm),
                                      icon: const Icon(Icons.edit),
                                    ),
                                    IconButton(
                                      onPressed: () => _deleteAlarm(alarm),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '提示：闹钟仅在应用运行期间有效，到点时会在界面内弹窗并通过系统通知提醒。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.8),
                    ),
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
