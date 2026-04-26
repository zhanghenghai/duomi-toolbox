import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'dart:async';

class EyeCarePage extends StatefulWidget {
  const EyeCarePage({super.key});

  @override
  State<EyeCarePage> createState() => _EyeCarePageState();
}

class _EyeCarePageState extends State<EyeCarePage> {
  bool _isFullScreen = false;
  double _warmth = 30; // 色温 0-100
  double _opacity = 30; // 透明度 0-100
  bool _autoMode = false;
  TimeOfDay _startTime = const TimeOfDay(hour: 20, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 7, minute: 0);
  
  Timer? _autoTimer;
  Timer? _hintTimer;
  bool _showHint = false; // 控制全屏提示显示
  
  // 保存原窗口状态
  Rect? _originalBounds;
  bool _wasMaximized = false;
  
  // 预设模式
  final List<Map<String, dynamic>> _presets = [
    {'name': '轻度护眼', 'warmth': 20.0, 'opacity': 15.0, 'icon': Icons.wb_sunny_outlined},
    {'name': '中度护眼', 'warmth': 40.0, 'opacity': 25.0, 'icon': Icons.wb_twilight},
    {'name': '夜间模式', 'warmth': 60.0, 'opacity': 35.0, 'icon': Icons.nights_stay_outlined},
    {'name': '深度护眼', 'warmth': 80.0, 'opacity': 45.0, 'icon': Icons.bedtime_outlined},
    {'name': '阅读模式', 'warmth': 35.0, 'opacity': 20.0, 'icon': Icons.menu_book_outlined},
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _hintTimer?.cancel();
    // 确保退出时恢复窗口
    if (_isFullScreen) {
      _exitFullScreenMode();
    }
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _warmth = prefs.getDouble('eye_care_warmth') ?? 30;
      _opacity = prefs.getDouble('eye_care_opacity') ?? 30;
      _autoMode = prefs.getBool('eye_care_auto') ?? false;
      _startTime = TimeOfDay(
        hour: prefs.getInt('eye_care_start_hour') ?? 20,
        minute: prefs.getInt('eye_care_start_minute') ?? 0,
      );
      _endTime = TimeOfDay(
        hour: prefs.getInt('eye_care_end_hour') ?? 7,
        minute: prefs.getInt('eye_care_end_minute') ?? 0,
      );
    });
    
    if (_autoMode) {
      _startAutoTimer();
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('eye_care_warmth', _warmth);
    await prefs.setDouble('eye_care_opacity', _opacity);
    await prefs.setBool('eye_care_auto', _autoMode);
    await prefs.setInt('eye_care_start_hour', _startTime.hour);
    await prefs.setInt('eye_care_start_minute', _startTime.minute);
    await prefs.setInt('eye_care_end_hour', _endTime.hour);
    await prefs.setInt('eye_care_end_minute', _endTime.minute);
  }

  void _startAutoTimer() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkAutoMode();
    });
    _checkAutoMode();
  }

  void _checkAutoMode() {
    if (!_autoMode) return;
    
    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;
    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    final endMinutes = _endTime.hour * 60 + _endTime.minute;
    
    bool shouldEnable;
    if (startMinutes < endMinutes) {
      shouldEnable = nowMinutes >= startMinutes && nowMinutes < endMinutes;
    } else {
      shouldEnable = nowMinutes >= startMinutes || nowMinutes < endMinutes;
    }
    
    if (shouldEnable && !_isFullScreen) {
      _enterFullScreenMode();
    } else if (!shouldEnable && _isFullScreen) {
      _exitFullScreenMode();
    }
  }

  Color _getOverlayColor() {
    // 根据色温计算颜色，从暖黄到暖橙
    final warmthValue = _warmth / 100;
    return Color.lerp(
      const Color(0xFFFFE4B5), // 浅暖色
      const Color(0xFFFF8C00), // 深暖橙色
      warmthValue,
    )!.withAlpha((_opacity / 100 * 200).round());
  }

  Future<void> _enterFullScreenMode() async {
    try {
      // 保存当前窗口状态
      _wasMaximized = await windowManager.isMaximized();
      _originalBounds = await windowManager.getBounds();
      
      // 获取屏幕尺寸
      final primaryDisplay = await screenRetriever.getPrimaryDisplay();
      final screenSize = primaryDisplay.size;
      
      // 设置窗口属性
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setIgnoreMouseEvents(true);
      await windowManager.setTitleBarStyle(TitleBarStyle.hidden);
      await windowManager.setBackgroundColor(Colors.transparent);
      await windowManager.setAsFrameless();
      
      // 全屏覆盖
      await windowManager.setBounds(Rect.fromLTWH(
        0, 0,
        screenSize.width,
        screenSize.height,
      ));
      
      setState(() {
        _isFullScreen = true;
        _showHint = true;
      });
      
      // 3秒后自动隐藏提示
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _showHint = false);
        }
      });
      
      _showMessage('全屏护眼已开启，按 ESC 或双击退出');
    } catch (e) {
      _showError('启动全屏模式失败: $e');
    }
  }

  Future<void> _exitFullScreenMode() async {
    try {
      _hintTimer?.cancel();
      
      // 先更新UI状态
      setState(() => _isFullScreen = false);
      
      // 恢复窗口属性
      await windowManager.setIgnoreMouseEvents(false);
      await windowManager.setAlwaysOnTop(false);
      await windowManager.setTitleBarStyle(TitleBarStyle.normal);
      
      // 恢复窗口位置和大小
      if (_originalBounds != null) {
        await windowManager.setBounds(_originalBounds!);
      }
      if (_wasMaximized) {
        await windowManager.maximize();
      }
    } catch (e) {
      _showError('退出全屏模式失败: $e');
    }
  }

  void _applyPreset(Map<String, dynamic> preset) {
    setState(() {
      _warmth = preset['warmth'];
      _opacity = preset['opacity'];
    });
    _saveSettings();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已应用 ${preset['name']}'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _selectTime(bool isStart) async {
    final time = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    
    if (time != null) {
      setState(() {
        if (isStart) {
          _startTime = time;
        } else {
          _endTime = time;
        }
      });
      _saveSettings();
      if (_autoMode) {
        _checkAutoMode();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // 全屏模式下显示护眼滤镜
    if (_isFullScreen) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          onDoubleTap: _exitFullScreenMode,
          child: KeyboardListener(
            focusNode: FocusNode()..requestFocus(),
            onKeyEvent: (event) {
              if (event.logicalKey.keyLabel == 'Escape') {
                _exitFullScreenMode();
              }
            },
            child: Container(
              color: _getOverlayColor(),
              child: AnimatedOpacity(
                opacity: _showHint ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 500),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.remove_red_eye, color: Colors.white, size: 48),
                        const SizedBox(height: 12),
                        const Text(
                          '全屏护眼模式',
                          style: TextStyle(color: Colors.white, fontSize: 20),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '色温: ${_warmth.round()}%  强度: ${_opacity.round()}%',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '按 ESC 或双击退出',
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 正常设置界面
    return Scaffold(
      appBar: AppBar(
        title: const Text('护眼模式'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 全屏护眼按钮
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.fullscreen,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '全屏护眼',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '将护眼滤镜覆盖整个屏幕',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _enterFullScreenMode,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('开启全屏护眼'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 预览区域
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('效果预览', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                    Container(
                      height: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Stack(
                        children: [
                          // 模拟屏幕内容
                          ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    theme.colorScheme.primary.withAlpha(77),
                                    theme.colorScheme.secondary.withAlpha(77),
                                  ],
                                ),
                              ),
                              child: Center(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.laptop_mac, size: 32, color: theme.colorScheme.onSurface),
                                    const SizedBox(width: 12),
                                    Text('屏幕效果预览', style: theme.textTheme.bodyMedium),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // 护眼滤镜层
                          ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Container(color: _getOverlayColor()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 快捷预设
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('快捷预设', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _presets.map((preset) {
                        final isSelected = _warmth == preset['warmth'] && _opacity == preset['opacity'];
                        return ActionChip(
                          avatar: Icon(
                            preset['icon'],
                            size: 18,
                            color: isSelected ? theme.colorScheme.onPrimary : null,
                          ),
                          label: Text(preset['name']),
                          backgroundColor: isSelected ? theme.colorScheme.primary : null,
                          labelStyle: TextStyle(
                            color: isSelected ? theme.colorScheme.onPrimary : null,
                          ),
                          onPressed: () => _applyPreset(preset),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 自定义调节
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('自定义调节', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                    
                    // 色温调节
                    Row(
                      children: [
                        const Icon(Icons.thermostat, size: 20),
                        const SizedBox(width: 8),
                        const Text('色温'),
                        const Spacer(),
                        Text(
                          '${_warmth.round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.wb_sunny, size: 16, color: Colors.amber),
                        Expanded(
                          child: Slider(
                            value: _warmth,
                            min: 0,
                            max: 100,
                            onChanged: (v) => setState(() => _warmth = v),
                            onChangeEnd: (_) => _saveSettings(),
                          ),
                        ),
                        const Icon(Icons.local_fire_department, size: 16, color: Colors.deepOrange),
                      ],
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // 强度调节
                    Row(
                      children: [
                        const Icon(Icons.opacity, size: 20),
                        const SizedBox(width: 8),
                        const Text('强度'),
                        const Spacer(),
                        Text(
                          '${_opacity.round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.visibility, size: 16, color: Colors.grey),
                        Expanded(
                          child: Slider(
                            value: _opacity,
                            min: 0,
                            max: 100,
                            onChanged: (v) => setState(() => _opacity = v),
                            onChangeEnd: (_) => _saveSettings(),
                          ),
                        ),
                        const Icon(Icons.visibility_off, size: 16, color: Colors.grey),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 定时设置
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('定时开启', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        Switch(
                          value: _autoMode,
                          onChanged: (v) {
                            setState(() => _autoMode = v);
                            if (v) {
                              _startAutoTimer();
                            } else {
                              _autoTimer?.cancel();
                            }
                            _saveSettings();
                          },
                        ),
                      ],
                    ),
                    if (_autoMode) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _selectTime(true),
                              icon: const Icon(Icons.play_arrow),
                              label: Text('开始: ${_startTime.format(context)}'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _selectTime(false),
                              icon: const Icon(Icons.stop),
                              label: Text('结束: ${_endTime.format(context)}'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '护眼模式将在 ${_startTime.format(context)} 自动开启，${_endTime.format(context)} 自动关闭',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withAlpha(153),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 护眼提示
            Card(
              color: theme.colorScheme.primaryContainer.withAlpha(77),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lightbulb_outline, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('护眼小贴士', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildTip('• 每使用电脑 20 分钟，远眺 20 秒以上'),
                    _buildTip('• 保持屏幕与眼睛距离 50-70 厘米'),
                    _buildTip('• 屏幕亮度与环境光线协调'),
                    _buildTip('• 夜间使用暖色调减少蓝光'),
                    _buildTip('• 多眨眼，保持眼睛湿润'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
  
  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }
}
