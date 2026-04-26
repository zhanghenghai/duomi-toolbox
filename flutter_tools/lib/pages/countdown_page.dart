import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_tools/windows_notification_service.dart';

class CountdownPage extends StatefulWidget {
  const CountdownPage({super.key});

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _isRunning = false;
  
  // 时间选择器
  int _hours = 0;
  int _minutes = 5;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _initNotification();
  }

  Future<void> _initNotification() async {
    if (Platform.isWindows) {
      await WindowsNotificationService.instance.init();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    if (_isRunning) return;
    
    if (_remainingSeconds == 0) {
      _remainingSeconds = _hours * 3600 + _minutes * 60 + _seconds;
    }
    
    if (_remainingSeconds == 0) return;
    
    setState(() => _isRunning = true);
    
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          _onTimerComplete();
        }
      });
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _remainingSeconds = 0;
    });
  }

  void _onTimerComplete() async {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _remainingSeconds = 0;
    });

    // 发送系统通知
    if (Platform.isWindows) {
      await WindowsNotificationService.instance.showNotification(
        title: '倒计时结束！',
        body: '您设置的倒计时已完成',
      );
    }
  }

  String _formatTime(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
  }

  void _showTimePicker() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('设置倒计时'),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildTimePickerColumn(
                      label: '小时',
                      value: _hours,
                      onChanged: (value) {
                        setDialogState(() => _hours = value);
                      },
                    ),
                    const Text(':', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    _buildTimePickerColumn(
                      label: '分钟',
                      value: _minutes,
                      onChanged: (value) {
                        setDialogState(() => _minutes = value);
                      },
                    ),
                    const Text(':', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    _buildTimePickerColumn(
                      label: '秒',
                      value: _seconds,
                      onChanged: (value) {
                        setDialogState(() => _seconds = value);
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _remainingSeconds = _hours * 3600 + _minutes * 60 + _seconds;
              });
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Widget _buildTimePickerColumn({
    required String label,
    required int value,
    required Function(int) onChanged,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.keyboard_arrow_up),
          onPressed: () {
            int newValue = value + 1;
            if (label == '小时' && newValue > 23) newValue = 0;
            if (label == '分钟' && newValue > 59) newValue = 0;
            if (label == '秒' && newValue > 59) newValue = 0;
            onChanged(newValue);
          },
        ),
        Container(
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            value.toString().padLeft(2, '0'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.keyboard_arrow_down),
          onPressed: () {
            int newValue = value - 1;
            if (label == '小时' && newValue < 0) newValue = 23;
            if (label == '分钟' && newValue < 0) newValue = 59;
            if (label == '秒' && newValue < 0) newValue = 59;
            onChanged(newValue);
          },
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _remainingSeconds > 0
        ? 1 - (_remainingSeconds / (_hours * 3600 + _minutes * 60 + _seconds))
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('倒计时'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.timer_outlined),
            tooltip: '设置时间',
            onPressed: _isRunning ? null : _showTimePicker,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 32),
                
                // 圆形进度条和时间显示
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 240,
                      height: 240,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 12,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isRunning ? Colors.blue : Colors.grey,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _remainingSeconds > 0
                              ? _formatTime(_remainingSeconds)
                              : _formatTime(_hours * 3600 + _minutes * 60 + _seconds),
                          style: TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isRunning ? '倒计时进行中' : '准备开始',
                          style: TextStyle(
                            fontSize: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                
                // 控制按钮
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 开始/暂停按钮
                    FilledButton.icon(
                      onPressed: (_remainingSeconds > 0 || (_hours + _minutes + _seconds) > 0)
                          ? (_isRunning ? _pauseTimer : _startTimer)
                          : null,
                      icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow, size: 20),
                      label: Text(_isRunning ? '暂停' : '开始'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.blue,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 16),
                    
                    // 重置按钮
                    OutlinedButton.icon(
                      onPressed: _resetTimer,
                      icon: const Icon(Icons.refresh, size: 20),
                      label: const Text('重置'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                // 快捷时间按钮
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '快捷设置',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _buildQuickButton('1分钟', 0, 1, 0),
                            _buildQuickButton('5分钟', 0, 5, 0),
                            _buildQuickButton('10分钟', 0, 10, 0),
                            _buildQuickButton('15分钟', 0, 15, 0),
                            _buildQuickButton('30分钟', 0, 30, 0),
                            _buildQuickButton('1小时', 1, 0, 0),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickButton(String label, int hours, int minutes, int seconds) {
    return OutlinedButton(
      onPressed: _isRunning ? null : () {
        setState(() {
          _hours = hours;
          _minutes = minutes;
          _seconds = seconds;
          _remainingSeconds = _hours * 3600 + _minutes * 60 + _seconds;
        });
      },
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      child: Text(label),
    );
  }
}
