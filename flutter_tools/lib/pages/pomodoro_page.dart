import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_tools/windows_notification_service.dart';

class PomodoroPage extends StatefulWidget {
  const PomodoroPage({super.key});

  @override
  State<PomodoroPage> createState() => _PomodoroPageState();
}

class _PomodoroPageState extends State<PomodoroPage> {
  Timer? _timer;
  int _remainingSeconds = 25 * 60; // 默认25分钟
  bool _isRunning = false;
  bool _isBreak = false;
  int _completedPomodoros = 0;

  // 番茄钟设置
  int _workDuration = 25; // 工作时长（分钟）
  int _shortBreakDuration = 5; // 短休息时长
  int _longBreakDuration = 15; // 长休息时长
  int _pomodorosBeforeLongBreak = 4; // 多少个番茄钟后长休息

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
      _remainingSeconds = _isBreak 
          ? (_getNextBreakDuration() * 60)
          : (_workDuration * 60);
    });
  }

  void _onTimerComplete() async {
    _timer?.cancel();
    setState(() => _isRunning = false);

    // 发送系统通知
    if (Platform.isWindows) {
      if (_isBreak) {
        await WindowsNotificationService.instance.showNotification(
          title: '休息结束！',
          body: '开始新的番茄钟吧！已完成 $_completedPomodoros 个番茄钟',
        );
      } else {
        setState(() => _completedPomodoros++);
        await WindowsNotificationService.instance.showNotification(
          title: '番茄钟完成！',
          body: '恭喜完成一个番茄钟！休息一下吧。',
        );
      }
    }

    // 切换工作/休息模式
    setState(() {
      if (_isBreak) {
        _isBreak = false;
        _remainingSeconds = _workDuration * 60;
      } else {
        _isBreak = true;
        _remainingSeconds = _getNextBreakDuration() * 60;
      }
    });
  }

  int _getNextBreakDuration() {
    if (_completedPomodoros % _pomodorosBeforeLongBreak == 0 && _completedPomodoros > 0) {
      return _longBreakDuration;
    }
    return _shortBreakDuration;
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void _showSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('番茄钟设置'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDurationSetting('工作时长', _workDuration, (value) {
                setState(() {
                  _workDuration = value;
                  if (!_isBreak && !_isRunning) {
                    _remainingSeconds = _workDuration * 60;
                  }
                });
              }),
              const SizedBox(height: 16),
              _buildDurationSetting('短休息时长', _shortBreakDuration, (value) {
                setState(() => _shortBreakDuration = value);
              }),
              const SizedBox(height: 16),
              _buildDurationSetting('长休息时长', _longBreakDuration, (value) {
                setState(() => _longBreakDuration = value);
              }),
              const SizedBox(height: 16),
              _buildDurationSetting('长休息间隔', _pomodorosBeforeLongBreak, (value) {
                setState(() => _pomodorosBeforeLongBreak = value);
              }),
            ],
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
  }

  Widget _buildDurationSetting(String label, int value, Function(int) onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.remove),
              onPressed: value > 1
                  ? () => onChanged(value - 1)
                  : null,
            ),
            SizedBox(
              width: 40,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: value < 60
                  ? () => onChanged(value + 1)
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = 1 - (_remainingSeconds / (_isBreak 
        ? (_getNextBreakDuration() * 60) 
        : (_workDuration * 60)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('番茄钟'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: '设置',
            onPressed: _showSettings,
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
                const SizedBox(height: 16),
                // 状态指示器
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _isBreak ? Colors.green.shade50 : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _isBreak ? Colors.green : Colors.red,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isBreak ? Icons.coffee_outlined : Icons.work_outline,
                        color: _isBreak ? Colors.green : Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isBreak ? '休息时间' : '工作时间',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _isBreak ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                
                // 圆形进度条和时间显示
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      height: 220,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isBreak ? Colors.green : Colors.red,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(_remainingSeconds),
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '已完成 $_completedPomodoros 个番茄钟',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                // 控制按钮
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 开始/暂停按钮
                    FilledButton.icon(
                      onPressed: _isRunning ? _pauseTimer : _startTimer,
                      icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow, size: 20),
                      label: Text(_isRunning ? '暂停' : '开始'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _isBreak ? Colors.green : Colors.red,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // 重置按钮
                    OutlinedButton.icon(
                      onPressed: _resetTimer,
                      icon: const Icon(Icons.refresh, size: 20),
                      label: const Text('重置'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // 统计信息卡片
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(
                          icon: Icons.timer_outlined,
                          label: '工作时长',
                          value: '$_workDuration 分钟',
                        ),
                        Container(
                          height: 36,
                          width: 1,
                          color: theme.dividerColor,
                        ),
                        _buildStatItem(
                          icon: Icons.coffee_outlined,
                          label: '休息时长',
                          value: '$_shortBreakDuration 分钟',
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

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 24),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
