import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/proxy_api_service.dart';
import 'package:flutter_tools/services/safe_state_mixin.dart';
import 'package:flutter_tools/services/system_command_runner.dart';
import 'package:flutter_tools/services/timer_manager.dart';
import 'package:flutter_tools/services/preferences_cache.dart';

/// 时钟样式枚举
enum ClockStyle {
  frostedGlass, // 毛玻璃
  analog,       // 模拟时钟
  flip,         // 翻页时钟
  minimal,      // 极简时钟
  world,        // 世界时钟
  artistic,     // 艺术时钟
  calendar,     // 日历+时钟组合
}

/// 时钟样式信息
const Map<ClockStyle, Map<String, dynamic>> clockStyleInfo = {
  ClockStyle.frostedGlass: {'name': '毛玻璃', 'icon': Icons.blur_on},
  ClockStyle.analog: {'name': '模拟时钟', 'icon': Icons.watch},
  ClockStyle.flip: {'name': '翻页时钟', 'icon': Icons.flip},
  ClockStyle.minimal: {'name': '极简时钟', 'icon': Icons.remove_circle_outline},
  ClockStyle.world: {'name': '世界时钟', 'icon': Icons.public},
  ClockStyle.artistic: {'name': '艺术时钟', 'icon': Icons.palette},
  ClockStyle.calendar: {'name': '日历时钟', 'icon': Icons.calendar_today},
};

/// 桌面时钟小部件 - 支持多种样式
class ClockWidget extends StatefulWidget {
  final double opacity;
  
  const ClockWidget({super.key, this.opacity = 0.9});

  @override
  State<ClockWidget> createState() => _ClockWidgetState();
}

class _ClockWidgetState extends State<ClockWidget> with TickerProviderStateMixin, SafeStateMixin {
  // 使用 TimerManager 管理定时器
  static const String _timerId = 'clock_widget_timer';
  DateTime _now = DateTime.now();
  ClockStyle _currentStyle = ClockStyle.frostedGlass;
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _loadStyle();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    // 使用 TimerManager.registerSafe 注册安全定时器
    TimerManager.instance.registerSafe(
      id: _timerId,
      duration: const Duration(seconds: 1),
      callback: () {
        safeSetState(() => _now = DateTime.now());
      },
      isActiveCheck: isActiveCheck,
      group: 'clock_widgets',
    );
  }

  Future<void> _loadStyle() async {
    // 使用 PreferencesCache 读取样式设置
    await PreferencesCache.instance.init();
    final styleIndex = PreferencesCache.instance.get<int>('clock_style', defaultValue: 0) ?? 0;
    safeSetState(() {
      _currentStyle = ClockStyle.values[styleIndex.clamp(0, ClockStyle.values.length - 1)];
    });
  }

  Future<void> _saveStyle(ClockStyle style) async {
    // 使用 PreferencesCache 保存样式设置
    await PreferencesCache.instance.set('clock_style', style.index);
  }

  @override
  void dispose() {
    // 使用 TimerManager 取消定时器
    TimerManager.instance.cancel(_timerId);
    // 先停止动画再 dispose
    _animController.stop();
    _animController.dispose();
    super.dispose();
  }

  void _showStyleSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择时钟样式'),
        content: SizedBox(
          width: 280,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ClockStyle.values.map((style) {
              final info = clockStyleInfo[style]!;
              final isSelected = _currentStyle == style;
              return InkWell(
                onTap: () {
                  setState(() => _currentStyle = style);
                  _saveStyle(style);
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 80,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.blue.withOpacity(0.2) : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? Colors.blue : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(info['icon'] as IconData, 
                           color: isSelected ? Colors.blue : Colors.grey),
                      const SizedBox(height: 4),
                      Text(
                        info['name'] as String,
                        style: TextStyle(
                          fontSize: 10,
                          color: isSelected ? Colors.blue : Colors.grey.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: _getGradient(),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: _buildClockContent(),
        ),
      ),
    );
  }

  LinearGradient _getGradient() {
    switch (_currentStyle) {
      case ClockStyle.frostedGlass:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF202020).withOpacity(widget.opacity * 0.69),
            const Color(0xFF303030).withOpacity(widget.opacity * 0.69),
          ],
        );
      case ClockStyle.analog:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF2C3E50).withOpacity(widget.opacity),
            const Color(0xFF1A252F).withOpacity(widget.opacity),
          ],
        );
      case ClockStyle.flip:
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF1A1A1A).withOpacity(widget.opacity),
            const Color(0xFF0D0D0D).withOpacity(widget.opacity),
          ],
        );
      case ClockStyle.minimal:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.grey.shade100.withOpacity(widget.opacity),
            Colors.grey.shade200.withOpacity(widget.opacity),
          ],
        );
      case ClockStyle.world:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.indigo.shade800.withOpacity(widget.opacity),
            Colors.blue.shade900.withOpacity(widget.opacity),
          ],
        );
      case ClockStyle.artistic:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.pink.shade400.withOpacity(widget.opacity),
            Colors.orange.shade400.withOpacity(widget.opacity),
          ],
        );
      case ClockStyle.calendar:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.teal.shade700.withOpacity(widget.opacity),
            Colors.cyan.shade800.withOpacity(widget.opacity),
          ],
        );
    }
  }

  Widget _buildClockContent() {
    switch (_currentStyle) {
      case ClockStyle.frostedGlass:
        return _buildFrostedGlassClock();
      case ClockStyle.analog:
        return _buildAnalogClock();
      case ClockStyle.flip:
        return _buildFlipClock();
      case ClockStyle.minimal:
        return _buildMinimalClock();
      case ClockStyle.world:
        return _buildWorldClock();
      case ClockStyle.artistic:
        return _buildArtisticClock();
      case ClockStyle.calendar:
        return _buildCalendarClock();
    }
  }

  /// 毛玻璃时钟 - 半透明深色背景
  Widget _buildFrostedGlassClock() {
    final timeFormat = DateFormat('HH:mm:ss');
    final dateFormat = DateFormat('yyyy年MM月dd日 EEEE', 'zh_CN');

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                timeFormat.format(_now),
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w200,
                  color: Colors.white,
                  letterSpacing: 4,
                  fontFamily: 'monospace',
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dateFormat.format(_now),
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withOpacity(0.8),
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 数字时钟 - 自适应布局
  Widget _buildDigitalClock() {
    final timeFormat = DateFormat('HH:mm:ss');
    final dateFormat = DateFormat('yyyy年MM月dd日 EEEE', 'zh_CN');

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                timeFormat.format(_now),
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w200,
                  color: Colors.white,
                  letterSpacing: 4,
                  fontFamily: 'monospace',
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dateFormat.format(_now),
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withOpacity(0.8),
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 模拟时钟 - 自适应布局
  Widget _buildAnalogClock() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = math.min(constraints.maxWidth, constraints.maxHeight) * 0.85;
            return SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _AnalogClockPainter(dateTime: _now),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 翻页时钟 - 自适应布局
  Widget _buildFlipClock() {
    final hour = _now.hour.toString().padLeft(2, '0');
    final minute = _now.minute.toString().padLeft(2, '0');
    final second = _now.second.toString().padLeft(2, '0');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FittedBox(
          fit: BoxFit.contain,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildFlipCard(hour),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(':', style: TextStyle(color: Colors.white, fontSize: 28, height: 1.0)),
              ),
              _buildFlipCard(minute),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(':', style: TextStyle(color: Colors.white, fontSize: 28, height: 1.0)),
              ),
              _buildFlipCard(second),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlipCard(String value) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
          height: 1.0,
        ),
      ),
    );
  }

  /// 极简时钟 - 自适应布局
  Widget _buildMinimalClock() {
    final timeFormat = DateFormat('HH:mm');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            timeFormat.format(_now),
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.w100,
              color: Colors.grey.shade800,
              letterSpacing: 8,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  /// 世界时钟 - 自适应布局
  Widget _buildWorldClock() {
    final cities = [
      ('北京', 8),
      ('东京', 9),
      ('纽约', -5),
      ('伦敦', 0),
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 280,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: cities.map((city) {
                final localTime = _now.toUtc().add(Duration(hours: city.$2));
                final timeStr = DateFormat('HH:mm').format(localTime);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        city.$1,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 13,
                          height: 1.0,
                        ),
                      ),
                      Text(
                        timeStr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  /// 艺术时钟 - 自适应布局
  Widget _buildArtisticClock() {
    // 如果已经 dispose，返回空容器避免渲染错误
    if (isDisposed) {
      return const SizedBox.shrink();
    }
    
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        // 在 builder 中再次检查 dispose 状态
        if (isDisposed || !mounted) {
          return const SizedBox.shrink();
        }
        
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = math.min(constraints.maxWidth, constraints.maxHeight) * 0.6;
                final fontSize = size * 0.24;
                final strokeWidth = math.max(size * 0.03, 2.0);
                
                return SizedBox(
                  width: size,
                  height: size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: _now.second / 60,
                        strokeWidth: strokeWidth,
                        backgroundColor: Colors.white.withOpacity(0.2),
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          DateFormat('HH:mm').format(_now),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: fontSize,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// 日历+时钟组合 - 自适应布局
  Widget _buildCalendarClock() {
    final dayOfWeek = DateFormat('EEEE', 'zh_CN').format(_now);
    final month = DateFormat('MM月', 'zh_CN').format(_now);
    final day = _now.day.toString();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FittedBox(
          fit: BoxFit.contain,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 日历部分
              Container(
                width: 90,
                height: 100,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      month,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 10,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      day,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dayOfWeek,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 9,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // 时钟部分
              SizedBox(
                width: 90,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('HH:mm').format(_now),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w300,
                        fontFamily: 'monospace',
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ':${_now.second.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 14,
                        fontFamily: 'monospace',
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 模拟时钟绘制器
class _AnalogClockPainter extends CustomPainter {
  final DateTime dateTime;

  _AnalogClockPainter({required this.dateTime});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // 绘制表盘刻度
    final tickPaint = Paint()..color = Colors.white.withOpacity(0.5)..strokeWidth = 1.5;
    for (int i = 0; i < 12; i++) {
      final angle = (i * 30 - 90) * math.pi / 180;
      final start = Offset(center.dx + radius * 0.8 * math.cos(angle), center.dy + radius * 0.8 * math.sin(angle));
      final end = Offset(center.dx + radius * 0.95 * math.cos(angle), center.dy + radius * 0.95 * math.sin(angle));
      canvas.drawLine(start, end, tickPaint);
    }

    // 绘制时针
    final hourAngle = ((dateTime.hour % 12) + dateTime.minute / 60) * 30 - 90;
    _drawHand(canvas, center, radius * 0.5, hourAngle.toDouble(), Colors.white, 4);

    // 绘制分针
    final minuteAngle = (dateTime.minute + dateTime.second / 60) * 6 - 90;
    _drawHand(canvas, center, radius * 0.7, minuteAngle.toDouble(), Colors.white, 3);

    // 绘制秒针
    final secondAngle = dateTime.second * 6.0 - 90;
    _drawHand(canvas, center, radius * 0.8, secondAngle, Colors.red, 1.5);

    // 绘制中心点
    canvas.drawCircle(center, 4, Paint()..color = Colors.red);
  }

  void _drawHand(Canvas canvas, Offset center, double length, double angle, Color color, double width) {
    final radians = angle * math.pi / 180;
    final end = Offset(center.dx + length * math.cos(radians), center.dy + length * math.sin(radians));
    canvas.drawLine(center, end, Paint()..color = color..strokeWidth = width..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _AnalogClockPainter oldDelegate) => oldDelegate.dateTime != dateTime;
}

/// 系统监控样式枚举
enum SystemMonitorStyle {
  frostedGlass,  // 毛玻璃（默认）
  tech,          // 科技风格
  gradient,      // 渐变卡片
}

/// 系统监控样式信息
const Map<SystemMonitorStyle, Map<String, dynamic>> systemMonitorStyleInfo = {
  SystemMonitorStyle.frostedGlass: {
    'name': '毛玻璃',
    'icon': Icons.blur_on,
    'description': '半透明模糊效果',
  },
  SystemMonitorStyle.tech: {
    'name': '科技风格',
    'icon': Icons.memory,
    'description': '未来感霓虹效果',
  },
  SystemMonitorStyle.gradient: {
    'name': '渐变卡片',
    'icon': Icons.gradient,
    'description': '柔和色彩过渡',
  },
};

/// 系统监控小部件
class SystemMonitorWidget extends StatefulWidget {
  final double opacity;
  
  const SystemMonitorWidget({super.key, this.opacity = 0.9});

  @override
  State<SystemMonitorWidget> createState() => _SystemMonitorWidgetState();
}

class _SystemMonitorWidgetState extends State<SystemMonitorWidget> with SafeStateMixin {
  // 使用 TimerManager 管理定时器
  static const String _timerId = 'system_monitor_timer';
  // 缓存键
  static const String _memoryCacheKey = 'wmic_memory';
  static const String _cpuCacheKey = 'wmic_cpu';
  static const String _styleKey = 'system_monitor_style';
  
  double _cpuUsage = 0;
  double _memoryUsage = 0;
  double _temperature = 0;
  double _downloadSpeed = 0;
  double _uploadSpeed = 0;
  double _diskReadSpeed = 0;
  double _diskWriteSpeed = 0;
  int _totalMemory = 0;
  int _usedMemory = 0;
  SystemMonitorStyle _currentStyle = SystemMonitorStyle.frostedGlass;

  @override
  void initState() {
    super.initState();
    _loadStyle();
    _updateStats();
    // 使用 TimerManager.registerSafe 注册安全定时器，间隔 5 秒（减少系统命令执行频率）
    TimerManager.instance.registerSafe(
      id: _timerId,
      duration: const Duration(seconds: 5),
      callback: _updateStats,
      isActiveCheck: isActiveCheck,
      group: 'system_monitor',
    );
  }

  /// 加载样式配置
  Future<void> _loadStyle() async {
    try {
      await PreferencesCache.instance.init();
      final styleIndex = PreferencesCache.instance.get<int>(_styleKey, defaultValue: 0) ?? 0;
      safeSetState(() {
        _currentStyle = SystemMonitorStyle.values[styleIndex.clamp(0, SystemMonitorStyle.values.length - 1)];
      });
    } catch (e, stack) {
      ErrorLogger.instance.error(
        e,
        context: 'SystemMonitorWidget._loadStyle',
        stack: stack,
      );
      safeSetState(() {
        _currentStyle = SystemMonitorStyle.frostedGlass;
      });
    }
  }

  /// 保存样式配置
  Future<void> _saveStyle(SystemMonitorStyle style) async {
    try {
      await PreferencesCache.instance.set(_styleKey, style.index);
    } catch (e, stack) {
      ErrorLogger.instance.error(
        e,
        context: 'SystemMonitorWidget._saveStyle',
        stack: stack,
      );
    }
  }

  /// 显示样式选择器对话框
  void _showStyleSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择监控样式'),
        content: SizedBox(
          width: 280,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SystemMonitorStyle.values.map((style) {
              final info = systemMonitorStyleInfo[style]!;
              final isSelected = _currentStyle == style;
              return InkWell(
                onTap: () {
                  setState(() => _currentStyle = style);
                  _saveStyle(style);
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 80,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.blue.withOpacity(0.2) : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? Colors.blue : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(info['icon'] as IconData, 
                           color: isSelected ? Colors.blue : Colors.grey),
                      const SizedBox(height: 4),
                      Text(
                        info['name'] as String,
                        style: TextStyle(
                          fontSize: 10,
                          color: isSelected ? Colors.blue : Colors.grey.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Future<void> _updateStats() async {
    // 检查组件是否仍然活跃
    if (!canUpdate) return;
    
    try {
      // 获取内存信息 (Windows) - 使用 SystemCommandRunner.runSafe
      if (Platform.isWindows) {
        final memResult = await SystemCommandRunner.instance.runSafe(
          command: 'wmic',
          args: ['OS', 'get', 'FreePhysicalMemory,TotalVisibleMemorySize', '/Value'],
          isActiveCheck: isActiveCheck,
          cacheKey: _memoryCacheKey,
          cacheTtl: const Duration(seconds: 5),
        );
        
        if (memResult.isSuccess && canUpdate) {
          final memOutput = memResult.stdout;
          
          final freeMatch = RegExp(r'FreePhysicalMemory=(\d+)').firstMatch(memOutput);
          final totalMatch = RegExp(r'TotalVisibleMemorySize=(\d+)').firstMatch(memOutput);
          
          if (freeMatch != null && totalMatch != null) {
            final freeKB = int.parse(freeMatch.group(1)!);
            final totalKB = int.parse(totalMatch.group(1)!);
            final usedKB = totalKB - freeKB;
            
            safeSetState(() {
              _totalMemory = totalKB ~/ 1024; // MB
              _usedMemory = usedKB ~/ 1024; // MB
              _memoryUsage = usedKB / totalKB;
            });
          }
        }

        // 获取 CPU 使用率 - 使用 SystemCommandRunner.runSafe
        final cpuResult = await SystemCommandRunner.instance.runSafe(
          command: 'wmic',
          args: ['cpu', 'get', 'loadpercentage', '/Value'],
          isActiveCheck: isActiveCheck,
          cacheKey: _cpuCacheKey,
          cacheTtl: const Duration(seconds: 5),
        );
        
        if (cpuResult.isSuccess && canUpdate) {
          final cpuOutput = cpuResult.stdout;
          final cpuMatch = RegExp(r'LoadPercentage=(\d+)').firstMatch(cpuOutput);
          
          if (cpuMatch != null) {
            safeSetState(() {
              _cpuUsage = int.parse(cpuMatch.group(1)!) / 100;
            });
          }
        }
      }
    } catch (e, stack) {
      // 记录错误日志
      ErrorLogger.instance.error(
        e,
        context: 'SystemMonitorWidget._updateStats',
        stack: stack,
      );
    }
  }

  @override
  void dispose() {
    // 使用 TimerManager 取消定时器
    TimerManager.instance.cancel(_timerId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: _getGradient(),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            // 主内容
            Material(
              color: Colors.transparent,
              child: _buildContent(),
            ),
            // 设置按钮
            Positioned(
              top: 4,
              right: 4,
              child: Material(
                color: Colors.transparent,
                child: IconButton(
                  icon: Icon(
                    Icons.settings,
                    color: Colors.white.withOpacity(0.6),
                    size: 18,
                  ),
                  onPressed: _showStyleSelector,
                  tooltip: '样式设置',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 根据当前样式获取背景渐变
  LinearGradient _getGradient() {
    switch (_currentStyle) {
      case SystemMonitorStyle.frostedGlass:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF202020).withOpacity(widget.opacity * 0.69),
            const Color(0xFF303030).withOpacity(widget.opacity * 0.69),
          ],
        );
      case SystemMonitorStyle.tech:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF0A1929).withOpacity(widget.opacity),
            const Color(0xFF1A237E).withOpacity(widget.opacity),
          ],
        );
      case SystemMonitorStyle.gradient:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.purple.shade700.withOpacity(widget.opacity),
            Colors.pink.shade600.withOpacity(widget.opacity),
          ],
        );
    }
  }

  /// 根据当前样式构建内容
  Widget _buildContent() {
    switch (_currentStyle) {
      case SystemMonitorStyle.frostedGlass:
        return _buildFrostedGlassStyle();
      case SystemMonitorStyle.tech:
        return _buildTechStyle();
      case SystemMonitorStyle.gradient:
        return _buildGradientStyle();
    }
  }

  /// 毛玻璃样式 - 半透明深色背景
  Widget _buildFrostedGlassStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 根据容器大小自适应
        final padding = _calculatePadding(constraints);
        final fontSize = _calculateFontSize(constraints);
        final barHeight = _calculateBarHeight(constraints);
        final spacing = constraints.maxHeight * 0.05;
        
        return Padding(
          padding: EdgeInsets.all(padding),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildUsageBar('CPU', _cpuUsage, Colors.cyan, fontSize, barHeight),
              SizedBox(height: spacing.clamp(4.0, 8.0)),
              _buildUsageBar('内存', _memoryUsage, Colors.green, fontSize, barHeight),
              SizedBox(height: spacing.clamp(4.0, 8.0)),
              
              // 网速行
              Row(
                children: [
                  Expanded(child: _buildUsageBar('下载', (_downloadSpeed / (1 * 1024 * 1024)).clamp(0.0, 1.0), Colors.blue, fontSize * 0.9, barHeight * 0.8, trailing: _formatSpeed(_downloadSpeed))),
                  const SizedBox(width: 8),
                  Expanded(child: _buildUsageBar('上传', (_uploadSpeed / (512 * 1024)).clamp(0.0, 1.0), Colors.purple, fontSize * 0.9, barHeight * 0.8, trailing: _formatSpeed(_uploadSpeed))),
                ],
              ),
              
              SizedBox(height: spacing.clamp(4.0, 8.0)),
              _buildUsageBar('磁盘读取', (_diskReadSpeed / (50 * 1024 * 1024)).clamp(0.0, 1.0), Colors.orange, fontSize, barHeight, trailing: _formatSpeed(_diskReadSpeed)),
              SizedBox(height: spacing.clamp(4.0, 8.0)),
              _buildUsageBar('磁盘写入', (_diskWriteSpeed / (50 * 1024 * 1024)).clamp(0.0, 1.0), Colors.red, fontSize, barHeight, trailing: _formatSpeed(_diskWriteSpeed)),
            ],
          ),
        );
      },
    );
  }

  String _formatSpeed(double bytesPerSec) {
    if (bytesPerSec < 1024) return '${bytesPerSec.toInt()} B/s';
    if (bytesPerSec < 1024 * 1024) return '${(bytesPerSec / 1024).toStringAsFixed(1)} K/s';
    return '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(1)} M/s';
  }

  /// 科技风格样式 - 深蓝色调，霓虹色进度条
  Widget _buildTechStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = _calculatePadding(constraints);
        final fontSize = _calculateFontSize(constraints);
        final barHeight = _calculateBarHeight(constraints);
        final spacing = constraints.maxHeight * 0.05;
        
        return Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.cyanAccent.withOpacity(0.3),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTechUsageBar('CPU', _cpuUsage, Colors.cyanAccent, fontSize, barHeight),
                SizedBox(height: spacing.clamp(6.0, 16.0)),
                _buildTechUsageBar('内存', _memoryUsage, Colors.pinkAccent, fontSize, barHeight),
                SizedBox(height: spacing * 0.5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${_usedMemory}MB / ${_totalMemory}MB',
                    style: TextStyle(
                      fontSize: fontSize * 0.85,
                      color: Colors.cyanAccent.withOpacity(0.6),
                      fontFamily: 'monospace',
                      height: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 科技风格的使用率进度条（带发光效果）
  Widget _buildTechUsageBar(String label, double value, Color color, double fontSize, double barHeight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontFamily: 'monospace',
              ),
            ),
            Text(
              '${(value * 100).toInt()}%',
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        SizedBox(height: barHeight * 0.4),
        Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.5),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              backgroundColor: Colors.grey.shade900,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: barHeight.clamp(6.0, 12.0),
            ),
          ),
        ),
      ],
    );
  }

  /// 渐变卡片样式 - 紫粉渐变背景
  Widget _buildGradientStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = _calculatePadding(constraints);
        final fontSize = _calculateFontSize(constraints);
        final barHeight = _calculateBarHeight(constraints);
        final spacing = constraints.maxHeight * 0.05;
        
        return Padding(
          padding: EdgeInsets.all(padding),
          child: Container(
            padding: EdgeInsets.all(padding * 0.8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildUsageBar('CPU', _cpuUsage, Colors.white, fontSize, barHeight),
                SizedBox(height: spacing.clamp(6.0, 16.0)),
                _buildUsageBar('内存', _memoryUsage, Colors.white70, fontSize, barHeight),
                SizedBox(height: spacing * 0.5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${_usedMemory}MB / ${_totalMemory}MB',
                    style: TextStyle(
                      fontSize: fontSize * 0.85,
                      color: Colors.white.withOpacity(0.7),
                      height: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 计算自适应字体大小
  double _calculateFontSize(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      return 14.0; // 默认值
    }
    return math.min(constraints.maxWidth * 0.04, 14.0);
  }

  /// 计算自适应内边距
  double _calculatePadding(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth) {
      return 16.0; // 默认值
    }
    return (constraints.maxWidth * 0.04).clamp(10.0, 20.0);
  }

  /// 计算自适应进度条高度
  double _calculateBarHeight(BoxConstraints constraints) {
    if (!constraints.hasBoundedHeight) {
      return 10.0; // 默认值
    }
    return math.min(constraints.maxHeight * 0.06, 10.0);
  }

  /// 构建使用率进度条
  Widget _buildUsageBar(String label, double value, Color color, double fontSize, double barHeight, {String? trailing}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(color: Colors.white, fontSize: fontSize),
            ),
            Text(
              trailing ?? '${(value * 100).toInt()}%',
              style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        SizedBox(height: barHeight * 0.3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value,
            backgroundColor: Colors.grey.shade800,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: barHeight.clamp(6.0, 12.0),
          ),
        ),
      ],
    );
  }
}

/// 桌面便签小部件
class StickyNoteWidget extends StatefulWidget {
  final double opacity;
  
  const StickyNoteWidget({super.key, this.opacity = 0.9});

  @override
  State<StickyNoteWidget> createState() => _StickyNoteWidgetState();
}

class _StickyNoteWidgetState extends State<StickyNoteWidget> {
  final _controller = TextEditingController();
  final List<Color> _colors = [
    Colors.amber,
    Colors.pink.shade200,
    Colors.lightBlue.shade200,
    Colors.lightGreen.shade200,
    Colors.purple.shade200,
  ];
  int _colorIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _colors[_colorIndex];
    
    // 使用 Material 包裹，解决 TextField 需要 Material 祖先的问题
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor.withOpacity(widget.opacity),
          borderRadius: BorderRadius.circular(8),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 根据容器大小自适应
            final iconSize = math.min(constraints.maxWidth * 0.06, 18.0);
            final titleFontSize = math.min(constraints.maxWidth * 0.045, 14.0);
            final textFontSize = math.min(constraints.maxWidth * 0.05, 16.0);
            final padding = constraints.maxWidth * 0.03;
            final toolbarPadding = constraints.maxHeight * 0.02;
            
            return Column(
              children: [
                // 顶部工具栏
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: padding.clamp(6.0, 12.0), 
                    vertical: toolbarPadding.clamp(3.0, 6.0),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.1),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.sticky_note_2, size: iconSize.clamp(14.0, 20.0)),
                      SizedBox(width: padding * 0.5),
                      Text('便签', style: TextStyle(fontSize: titleFontSize.clamp(11.0, 14.0))),
                      const Spacer(),
                      // 颜色切换按钮
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _colorIndex = (_colorIndex + 1) % _colors.length;
                          });
                        },
                        child: Container(
                          width: iconSize.clamp(14.0, 20.0),
                          height: iconSize.clamp(14.0, 20.0),
                          decoration: BoxDecoration(
                            color: _colors[(_colorIndex + 1) % _colors.length],
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black26),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // 文本输入区
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(padding.clamp(6.0, 12.0)),
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      expands: true,
                      decoration: const InputDecoration(
                        hintText: '写点什么...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(fontSize: textFontSize.clamp(12.0, 18.0)),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 倒计时项目数据模型
class CountdownItem {
  final String id;
  final String name;
  final DateTime targetDate;
  final Color color;

  CountdownItem({
    required this.id,
    required this.name,
    required this.targetDate,
    this.color = Colors.purple,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'targetDate': targetDate.toIso8601String(),
    'color': color.value,
  };

  factory CountdownItem.fromJson(Map<String, dynamic> json) => CountdownItem(
    id: json['id'] as String,
    name: json['name'] as String,
    targetDate: DateTime.parse(json['targetDate'] as String),
    color: Color(json['color'] as int? ?? Colors.indigo.value),
  );

  // 计算剩余时间
  Duration get remaining => targetDate.difference(DateTime.now());
  int get daysRemaining => remaining.inDays;
  int get hoursRemaining => remaining.inHours % 24;
  int get minutesRemaining => remaining.inMinutes % 60;
  bool get isExpired => remaining.isNegative;
}

/// 倒计时小部件
class CountdownWidget extends StatefulWidget {
  final double opacity;
  
  const CountdownWidget({super.key, this.opacity = 0.9});

  @override
  State<CountdownWidget> createState() => _CountdownWidgetState();
}

class _CountdownWidgetState extends State<CountdownWidget> with SafeStateMixin {
  // 使用 TimerManager 管理定时器
  static const String _timerId = 'countdown_widget_timer';
  static const String _reloadTimerId = 'countdown_widget_reload_timer';
  List<CountdownItem> _countdowns = [];
  bool _isLoading = true;
  String? _lastJsonStr;

  @override
  void initState() {
    super.initState();
    _loadCountdowns();
    // 使用 TimerManager.registerSafe 注册安全定时器（每秒更新倒计时显示）
    TimerManager.instance.registerSafe(
      id: _timerId,
      duration: const Duration(seconds: 1),
      callback: () {
        safeSetState(() {});
      },
      isActiveCheck: isActiveCheck,
      group: 'countdown_widgets',
    );
  }

  @override
  void dispose() {
    // 使用 TimerManager 取消定时器
    TimerManager.instance.cancel(_timerId);
    super.dispose();
  }

  // 加载倒计时数据
  Future<void> _loadCountdowns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('countdown_items');
      _lastJsonStr = jsonStr;
      
      if (jsonStr != null) {
        final List<dynamic> jsonList = jsonDecode(jsonStr);
        final newCountdowns = jsonList.map((e) => CountdownItem.fromJson(e)).toList();
        // 按日期排序，最近的在前
        newCountdowns.sort((a, b) => a.targetDate.compareTo(b.targetDate));
        
        if (canUpdate) {
          safeSetState(() {
            _countdowns = newCountdowns;
            _isLoading = false;
          });
        }
      } else {
        // 如果没有数据，清空列表
        if (canUpdate) {
          safeSetState(() {
            _countdowns = [];
            _isLoading = false;
          });
        }
      }
    } catch (e, stack) {
      // 记录错误日志
      ErrorLogger.instance.error(
        e,
        context: 'CountdownWidget._loadCountdowns',
        stack: stack,
      );
      if (canUpdate) {
        safeSetState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF202020).withOpacity(widget.opacity * 0.69),
            const Color(0xFF303030).withOpacity(widget.opacity * 0.69),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : _countdowns.isEmpty
                  ? _buildEmptyState()
                  : _buildCountdownList(),
        ),
      ),
    );
  }

  // 空状态提示
  Widget _buildEmptyState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = math.min(constraints.maxWidth * 0.045, 14.0);
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_note_outlined,
                  color: Colors.white.withOpacity(0.6),
                  size: math.min(constraints.maxWidth * 0.15, 48.0),
                ),
                SizedBox(height: constraints.maxHeight * 0.05),
                Text(
                  '暂无倒计时',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: fontSize.clamp(12.0, 16.0),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: constraints.maxHeight * 0.02),
                Text(
                  '请在设置中添加倒计时',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: (fontSize * 0.85).clamp(10.0, 13.0),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 倒计时列表
  Widget _buildCountdownList() {
    // 过滤掉已过期的，只显示最多5条
    final activeCountdowns = _countdowns
        .where((c) => !c.isExpired)
        .take(5)
        .toList();

    if (activeCountdowns.isEmpty) {
      return _buildEmptyState();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemHeight = constraints.maxHeight / math.min(activeCountdowns.length, 3);
        final titleFontSize = math.min(constraints.maxWidth * 0.045, 14.0);
        final valueFontSize = math.min(constraints.maxWidth * 0.055, 18.0);
        final labelFontSize = math.min(constraints.maxWidth * 0.03, 10.0);
        
        return ListView.builder(
          padding: EdgeInsets.symmetric(
            horizontal: constraints.maxWidth * 0.04,
            vertical: constraints.maxHeight * 0.03,
          ),
          itemCount: activeCountdowns.length,
          itemBuilder: (context, index) {
            final item = activeCountdowns[index];
            return _buildCountdownItem(
              item, 
              titleFontSize, 
              valueFontSize, 
              labelFontSize,
              constraints,
            );
          },
        );
      },
    );
  }

  Widget _buildCountdownItem(
    CountdownItem item, 
    double titleFontSize, 
    double valueFontSize, 
    double labelFontSize,
    BoxConstraints constraints,
  ) {
    final days = item.daysRemaining;
    final hours = item.hoursRemaining;
    final minutes = item.minutesRemaining;

    return Container(
      margin: EdgeInsets.only(bottom: constraints.maxHeight * 0.03),
      padding: EdgeInsets.symmetric(
        horizontal: constraints.maxWidth * 0.03,
        vertical: constraints.maxHeight * 0.025,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 事件名称
          Text(
            item.name,
            style: TextStyle(
              color: Colors.white,
              fontSize: titleFontSize.clamp(11.0, 16.0),
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: constraints.maxHeight * 0.015),
          // 倒计时数字
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildTimeUnit('$days', '天', valueFontSize, labelFontSize),
              _buildTimeSeparator(valueFontSize),
              _buildTimeUnit(hours.toString().padLeft(2, '0'), '时', valueFontSize, labelFontSize),
              _buildTimeSeparator(valueFontSize),
              _buildTimeUnit(minutes.toString().padLeft(2, '0'), '分', valueFontSize, labelFontSize),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeUnit(String value, String label, double valueFontSize, double labelFontSize) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: valueFontSize.clamp(14.0, 22.0),
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            fontSize: labelFontSize.clamp(8.0, 12.0),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeSeparator(double fontSize) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        ':',
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
          fontSize: fontSize.clamp(12.0, 18.0),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 快捷启动小部件 - 支持尺寸自适应
class QuickLauncherWidget extends StatelessWidget {
  final double opacity;
  
  const QuickLauncherWidget({super.key, this.opacity = 0.9});

  // 启动应用程序
  Future<void> _launchApp(String appName) async {
    if (!Platform.isWindows) return;
    
    try {
      switch (appName) {
        case '文件':
          // 打开文件资源管理器
          await Process.start('explorer', ['.']);
          break;
        case '终端':
          // 打开 Windows Terminal 或 CMD
          try {
            await Process.start('wt', []);
          } catch (_) {
            await Process.start('cmd', ['/c', 'start', 'cmd']);
          }
          break;
        case '计算器':
          await Process.start('calc', []);
          break;
        case '设置':
          await Process.start('ms-settings:', []);
          break;
        case '浏览器':
          // 打开默认浏览器
          await Process.start('cmd', ['/c', 'start', 'https://www.baidu.com']);
          break;
        case '记事本':
          await Process.start('notepad', []);
          break;
      }
    } catch (e) {
      // 忽略启动错误
    }
  }

  /// 计算自适应图标大小
  double _calculateIconSize(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      return 20.0; // 默认值
    }
    final minDimension = math.min(constraints.maxWidth, constraints.maxHeight);
    return (minDimension * 0.12).clamp(16.0, 32.0);
  }

  /// 计算自适应字体大小
  double _calculateFontSize(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      return 11.0; // 默认值
    }
    final minDimension = math.min(constraints.maxWidth, constraints.maxHeight);
    return (minDimension * 0.06).clamp(9.0, 14.0);
  }

  /// 计算自适应内边距
  double _calculatePadding(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      return 16.0; // 默认值
    }
    final minDimension = math.min(constraints.maxWidth, constraints.maxHeight);
    return (minDimension * 0.05).clamp(8.0, 20.0);
  }

  /// 计算自适应按钮宽度
  double _calculateButtonWidth(BoxConstraints constraints, double padding) {
    if (!constraints.hasBoundedWidth) {
      return 120.0; // 默认值
    }
    // 2列布局，考虑间距
    return (constraints.maxWidth - padding * 2) / 2 - 8;
  }

  /// 计算自适应图标容器内边距
  double _calculateIconPadding(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      return 10.0; // 默认值
    }
    final minDimension = math.min(constraints.maxWidth, constraints.maxHeight);
    return (minDimension * 0.04).clamp(6.0, 14.0);
  }

  /// 计算自适应按钮间距
  double _calculateButtonSpacing(BoxConstraints constraints) {
    if (!constraints.hasBoundedHeight) {
      return 6.0; // 默认值
    }
    return (constraints.maxHeight * 0.03).clamp(4.0, 10.0);
  }

  @override
  Widget build(BuildContext context) {
    // 使用 LayoutBuilder 实现自适应布局
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF2D2D2D).withOpacity(opacity),
            const Color(0xFF1A1A1A).withOpacity(opacity),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 根据约束计算自适应参数
            final padding = _calculatePadding(constraints);
            final iconSize = _calculateIconSize(constraints);
            final fontSize = _calculateFontSize(constraints);
            final buttonWidth = _calculateButtonWidth(constraints, padding);
            final iconPadding = _calculateIconPadding(constraints);
            final buttonSpacing = _calculateButtonSpacing(constraints);
            
            return Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // 第一行：文件、终端
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildLaunchButtonAdaptive(
                          Icons.folder_outlined, '文件', Colors.amber,
                          iconSize, fontSize, buttonWidth, iconPadding, buttonSpacing,
                        ),
                        _buildLaunchButtonAdaptive(
                          Icons.terminal, '终端', Colors.green,
                          iconSize, fontSize, buttonWidth, iconPadding, buttonSpacing,
                        ),
                      ],
                    ),
                  ),
                  // 第二行：计算器、设置
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildLaunchButtonAdaptive(
                          Icons.calculate_outlined, '计算器', Colors.blue,
                          iconSize, fontSize, buttonWidth, iconPadding, buttonSpacing,
                        ),
                        _buildLaunchButtonAdaptive(
                          Icons.settings_outlined, '设置', Colors.grey.shade400,
                          iconSize, fontSize, buttonWidth, iconPadding, buttonSpacing,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 自适应启动按钮
  Widget _buildLaunchButtonAdaptive(
    IconData icon, 
    String label, 
    Color color,
    double iconSize,
    double fontSize,
    double buttonWidth,
    double iconPadding,
    double buttonSpacing,
  ) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _launchApp(label),
          child: Container(
            width: buttonWidth,
            padding: EdgeInsets.symmetric(
              horizontal: iconPadding * 0.8, 
              vertical: iconPadding * 0.6,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(iconPadding),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: color.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: color, size: iconSize),
                  ),
                  SizedBox(height: buttonSpacing),
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: fontSize,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 天气样式枚举
enum WeatherStyle {
  minimal,    // 极简卡片样式
  dashboard,  // 仿拟真仪表盘样式
  dynamic,    // 大图背景样式
}

/// 天气样式信息
const Map<WeatherStyle, Map<String, dynamic>> weatherStyleInfo = {
  WeatherStyle.minimal: {'name': '极简卡片', 'icon': Icons.crop_square},
  WeatherStyle.dashboard: {'name': '仪表盘', 'icon': Icons.speed},
  WeatherStyle.dynamic: {'name': '动态背景', 'icon': Icons.image},
};

/// 天气小部件 - 支持多种样式
class WeatherWidget extends StatefulWidget {
  final double opacity;
  
  const WeatherWidget({super.key, this.opacity = 0.9});

  @override
  State<WeatherWidget> createState() => _WeatherWidgetState();
}

class _WeatherWidgetState extends State<WeatherWidget> with SafeStateMixin {
  WeatherStyle _currentStyle = WeatherStyle.minimal;
  
  // 天气数据
  String _temperature = '--';
  String _weather = '加载中...';
  String _city = '北京';
  String _humidity = '--%';
  String _wind = '--级';
  
  bool _isLoading = false;
  Timer? _refreshTimer;

  static const String _defaultCityName = '北京';
  static const String _defaultLocation = '101010100'; // Default city id
  @override
  void initState() {
    super.initState();
    _loadStyle();
    _refreshWeather();
    
    // 每 30 分钟刷新一次
    _refreshTimer = Timer.periodic(const Duration(minutes: 30), (timer) {
      _refreshWeather();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshWeather() async {
    if (_isLoading) return;

    safeSetState(() {
      _isLoading = true;
    });

    try {
      final response = await ProxyApiService.instance.fetchWeather(
        cityId: _defaultLocation,
        cityName: _defaultCityName,
      );

      if (response.daily.isNotEmpty) {
        final today = response.daily.first;
        safeSetState(() {
          _city = response.cityName.isEmpty ? _defaultCityName : response.cityName;
          _temperature = '${today['tempMax']} / ${today['tempMin']}';
          _weather = (today['textDay'] ?? '').toString();
          _humidity = '${today['humidity'] ?? '--'}%';
          _wind = '${today['windScaleDay'] ?? '--'}级';
        });
      }
    } catch (e) {
      debugPrint('[WeatherWidget] 获取代理天气失败: $e');
    } finally {
      if (mounted) {
        safeSetState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final styleIndex = prefs.getInt('weather_style') ?? 0;
    safeSetState(() {
      _currentStyle = WeatherStyle.values[styleIndex.clamp(0, WeatherStyle.values.length - 1)];
    });
  }
  
  // 获取天气图标
  IconData _getWeatherIcon() {
    switch (_weather) {
      case '晴天':
        return Icons.wb_sunny;
      case '多云':
        return Icons.cloud;
      case '阴天':
        return Icons.cloud_queue;
      case '小雨':
      case '中雨':
      case '大雨':
        return Icons.grain;
      case '雷阵雨':
        return Icons.flash_on;
      case '雪':
        return Icons.ac_unit;
      default:
        return Icons.wb_sunny;
    }
  }
  
  // 根据样式获取背景渐变
  LinearGradient _getGradient() {
    switch (_currentStyle) {
      case WeatherStyle.minimal:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.lightBlue.shade300.withOpacity(widget.opacity),
            Colors.lightBlue.shade500.withOpacity(widget.opacity),
          ],
        );
      case WeatherStyle.dashboard:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1A1A2E).withOpacity(widget.opacity),
            const Color(0xFF16213E).withOpacity(widget.opacity),
          ],
        );
      case WeatherStyle.dynamic:
        return _getDynamicGradient();
    }
  }
  
  // 根据天气获取动态渐变
  LinearGradient _getDynamicGradient() {
    switch (_weather) {
      case '晴天':
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.orange.shade300.withOpacity(widget.opacity),
            Colors.blue.shade400.withOpacity(widget.opacity),
          ],
        );
      case '多云':
      case '阴天':
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.grey.shade400.withOpacity(widget.opacity),
            Colors.grey.shade600.withOpacity(widget.opacity),
          ],
        );
      case '小雨':
      case '中雨':
      case '大雨':
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.blueGrey.shade400.withOpacity(widget.opacity),
            Colors.blueGrey.shade700.withOpacity(widget.opacity),
          ],
        );
      default:
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.lightBlue.shade400.withOpacity(widget.opacity),
            Colors.lightBlue.shade700.withOpacity(widget.opacity),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: _getGradient(),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: _buildWeatherContent(),
      ),
    );
  }
  
  Widget _buildWeatherContent() {
    switch (_currentStyle) {
      case WeatherStyle.minimal:
        return _buildMinimalStyle();
      case WeatherStyle.dashboard:
        return _buildDashboardStyle();
      case WeatherStyle.dynamic:
        return _buildDynamicStyle();
    }
  }
  
  /// 极简卡片样式 - 完全自适应布局
  Widget _buildMinimalStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        
        // 根据宽高比决定布局方向
        final isWide = w / h > 1.5;
        
        // 自适应字体和图标大小
        final tempSize = isWide 
            ? (h * 0.45).clamp(24.0, 72.0)
            : (w * 0.2).clamp(24.0, 72.0);
        final iconSize = isWide
            ? (h * 0.25).clamp(16.0, 48.0)
            : (w * 0.12).clamp(16.0, 48.0);
        final labelSize = isWide
            ? (h * 0.12).clamp(10.0, 18.0)
            : (w * 0.05).clamp(10.0, 18.0);
        final padding = math.min(w, h) * 0.06;
        
        return Padding(
          padding: EdgeInsets.all(padding.clamp(8.0, 20.0)),
          child: isWide
              // 横向布局：左温度 + 右信息
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$_temperature°',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: tempSize,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: w * 0.04),
                    Flexible(
                      flex: 2,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_getWeatherIcon(), color: Colors.yellow, size: iconSize),
                          SizedBox(height: h * 0.02),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(_weather, style: TextStyle(color: Colors.white, fontSize: labelSize)),
                          ),
                          SizedBox(height: h * 0.01),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(_city, style: TextStyle(color: Colors.white70, fontSize: labelSize * 0.85)),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              // 纵向布局：上温度 + 下信息
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              '$_temperature°',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: tempSize,
                                fontWeight: FontWeight.bold,
                                height: 1.0,
                              ),
                            ),
                            SizedBox(width: w * 0.03),
                            Icon(_getWeatherIcon(), color: Colors.yellow, size: iconSize),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: h * 0.02),
                    Flexible(
                      flex: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_weather, style: TextStyle(color: Colors.white, fontSize: labelSize)),
                            SizedBox(height: h * 0.01),
                            Text(_city, style: TextStyle(color: Colors.white70, fontSize: labelSize * 0.85)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
  
  /// 仪表盘样式 - 完全自适应布局
  Widget _buildDashboardStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final size = math.min(w, h) * 0.9;
        
        // 自适应字体大小
        final tempSize = (size * 0.14).clamp(14.0, 40.0);
        final labelSize = (size * 0.06).clamp(8.0, 16.0);
        final iconSize = (size * 0.12).clamp(16.0, 40.0);
        
        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 外圈刻度盘
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TemperatureGaugePainter(
                      temperature: double.parse(_temperature),
                    ),
                  ),
                ),
                // 中心信息
                Positioned.fill(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: EdgeInsets.all(size * 0.15),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_getWeatherIcon(), color: Colors.yellow, size: iconSize),
                            SizedBox(height: size * 0.02),
                            Text(
                              '$_temperature°C',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: tempSize,
                                fontWeight: FontWeight.bold,
                                height: 1.0,
                              ),
                            ),
                            SizedBox(height: size * 0.01),
                            Text(
                              _weather,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: labelSize,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // 底部信息
                Positioned(
                  bottom: size * 0.05,
                  left: 0,
                  right: 0,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildInfoChip(Icons.water_drop, _humidity, labelSize),
                        SizedBox(width: size * 0.08),
                        _buildInfoChip(Icons.air, _wind, labelSize),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  // 信息小标签
  Widget _buildInfoChip(IconData icon, String value, double fontSize) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white54, size: fontSize.clamp(10.0, 18.0)),
        const SizedBox(width: 3),
        Text(
          value,
          style: TextStyle(
            color: Colors.white70,
            fontSize: fontSize.clamp(8.0, 14.0),
            height: 1.0,
          ),
        ),
      ],
    );
  }
  
  /// 动态背景样式 - 完全自适应布局
  Widget _buildDynamicStyle() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        
        // 自适应字体大小
        final tempSize = (math.min(w, h) * 0.25).clamp(24.0, 72.0);
        final labelSize = (math.min(w, h) * 0.06).clamp(10.0, 18.0);
        final iconSize = (math.min(w, h) * 0.15).clamp(20.0, 56.0);
        final padding = math.min(w, h) * 0.05;
        
        // 判断是否显示预测条（高度足够时显示）
        final showForecast = h > 150;
        
        return Padding(
          padding: EdgeInsets.all(padding.clamp(8.0, 16.0)),
          child: Column(
            children: [
              // 顶部：城市和时间
              Flexible(
                flex: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: w * 0.9,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _city,
                          style: TextStyle(color: Colors.white, fontSize: labelSize),
                        ),
                        Text(
                          '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                          style: TextStyle(color: Colors.white70, fontSize: labelSize),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 中央：温度和图标
              Flexible(
                flex: showForecast ? 4 : 5,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_getWeatherIcon(), color: Colors.yellow, size: iconSize),
                        SizedBox(height: h * 0.02),
                        Text(
                          '$_temperature°',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: tempSize,
                            fontWeight: FontWeight.w300,
                            height: 1.0,
                          ),
                        ),
                        SizedBox(height: h * 0.01),
                        Text(
                          _weather,
                          style: TextStyle(color: Colors.white, fontSize: labelSize),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 底部：预测趋势（仅在高度足够时显示）
              if (showForecast)
                Flexible(
                  flex: 2,
                  child: _buildForecastBar(constraints, labelSize),
                ),
            ],
          ),
        );
      },
    );
  }
  
  // 预测趋势条 - 自适应
  Widget _buildForecastBar(BoxConstraints constraints, double fontSize) {
    final items = ['今天', '明天', '后天'];
    final temps = ['25°', '23°', '26°'];
    
    return Container(
      margin: EdgeInsets.only(top: constraints.maxHeight * 0.02),
      padding: EdgeInsets.symmetric(
        vertical: constraints.maxHeight * 0.015,
        horizontal: constraints.maxWidth * 0.03,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (i) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: constraints.maxWidth * 0.04),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    items[i],
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: (fontSize * 0.8).clamp(8.0, 14.0),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    temps[i],
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: fontSize.clamp(10.0, 16.0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// 温度刻度盘绘制器
class _TemperatureGaugePainter extends CustomPainter {
  final double temperature;
  
  _TemperatureGaugePainter({required this.temperature});
  
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 * 0.9;
    
    // 绘制外圈
    final outerPaint = Paint()
      ..color = Colors.white.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(center, radius, outerPaint);
    
    // 绘制刻度
    final tickPaint = Paint()
      ..color = Colors.white.withOpacity(0.4)
      ..strokeWidth = 2;
    
    for (int i = 0; i < 12; i++) {
      final angle = (i * 30 - 90) * math.pi / 180;
      final start = Offset(
        center.dx + radius * 0.85 * math.cos(angle),
        center.dy + radius * 0.85 * math.sin(angle),
      );
      final end = Offset(
        center.dx + radius * 0.95 * math.cos(angle),
        center.dy + radius * 0.95 * math.sin(angle),
      );
      canvas.drawLine(start, end, tickPaint);
    }
    
    // 绘制温度指示弧
    final tempAngle = ((temperature - 10) / 40 * 270 - 135) * math.pi / 180;
    final arcPaint = Paint()
      ..color = _getTemperatureColor()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.75),
      -135 * math.pi / 180,
      (tempAngle + 135 * math.pi / 180),
      false,
      arcPaint,
    );
  }
  
  Color _getTemperatureColor() {
    if (temperature < 10) return Colors.blue;
    if (temperature < 20) return Colors.cyan;
    if (temperature < 30) return Colors.orange;
    return Colors.red;
  }
  
  @override
  bool shouldRepaint(covariant _TemperatureGaugePainter oldDelegate) {
    return oldDelegate.temperature != temperature;
  }
}

/// 音效可视化皮肤枚举
enum AudioVisualizerSkin {
  neon,      // 霓虹风格（默认）
  pinkPurple, // 粉紫简约风格
  ocean,     // 海洋蓝绿风格
  fire,      // 火焰红橙风格
  mono,      // 单色极简风格
  blueBar,   // 蓝色柱状风格
  redBar,    // 红色柱状风格
}

/// 音效可视化小部件 - 纯净版，无卡片框，只显示音效跳动
/// 宽屏设计，适合放置在桌面底部
/// 支持捕获 Windows 系统音频
/// 支持多种皮肤风格
class AudioVisualizerWidget extends StatefulWidget {
  final double opacity;
  final AudioVisualizerSkin skin;
  
  const AudioVisualizerWidget({
    super.key, 
    this.opacity = 0.9,
    this.skin = AudioVisualizerSkin.pinkPurple, // 默认使用粉紫风格
  });

  @override
  State<AudioVisualizerWidget> createState() => _AudioVisualizerWidgetState();
}

class _AudioVisualizerWidgetState extends State<AudioVisualizerWidget> with TickerProviderStateMixin, SafeStateMixin {
  late AnimationController _glowController;
  // 增加音频条数量，适配更宽的显示区域
  static const int _barCount = 64;
  final List<double> _audioLevels = List.generate(_barCount, (index) => 0.0);
  
  // 音频捕获相关
  Timer? _audioTimer;      // 音频捕获定时器（较慢，200ms）
  Timer? _visualTimer;     // UI更新定时器（较快，50ms）
  Process? _audioProcess;
  double _currentAudioLevel = 0.0;
  bool _isCapturing = false;
  
  // 新增：初始化状态跟踪（修复持久化恢复时崩溃问题）
  bool _isInitializing = false;
  bool _isInitialized = false;
  bool _initializationFailed = false;
  bool _fallbackMode = true;  // 默认使用模拟模式，避免创建进程
  bool _useRealAudio = false; // 是否启用真实音频捕获（默认关闭）
  
  // 随机种子，让每个条有独特的运动模式
  late List<double> _randomSeeds;
  
  @override
  void initState() {
    super.initState();
    
    // 为每个条生成随机种子
    _randomSeeds = List.generate(_barCount, (i) => math.Random(i * 42).nextDouble());
    
    // 发光动画控制器
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    
    // 延迟启动音频捕获（等待窗口完全可见，避免持久化恢复时崩溃）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _delayedAudioCaptureStart();
    });
  }
  
  /// 延迟启动音频捕获
  /// 支持真实音频捕获和模拟模式
  Future<void> _delayedAudioCaptureStart() async {
    try {
      // 等待窗口完全初始化
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (isDisposed || !mounted) return;
      if (_isInitializing) return;
      
      _isInitializing = true;
      
      // 查找音频峰值检测工具
      _findAudioMeterPath();
      
      if (_audioMeterPath != null) {
        // 找到工具，启用真实音频捕获
        _fallbackMode = false;
        _useRealAudio = true;
        debugPrint('[AudioVisualizer] 启用真实音频捕获');
        
        // 音频捕获定时器（200ms，避免过多进程创建）
        _audioTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
          if (isDisposed || !mounted) return;
          _captureAudioLevelSafe();
        });
      } else {
        // 未找到工具，使用模拟模式
        _fallbackMode = true;
        debugPrint('[AudioVisualizer] 未找到AudioPeakMeter.exe，使用模拟模式');
      }
      
      // UI更新定时器（50ms 保持流畅动画）
      _visualTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (isDisposed || !mounted) return;
        if (_fallbackMode) _simulateAudioLevel();
        _updateVisualization();
      });
      
      _isInitialized = true;
    } catch (e) {
      _fallbackMode = true;
      _initializationFailed = true;
      // 即使失败也启动模拟模式
      _visualTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (isDisposed || !mounted) return;
        _simulateAudioLevel();
        _updateVisualization();
      });
    } finally {
      _isInitializing = false;
    }
  }
  
  /// 安全捕获音频电平（不阻塞，静默失败）
  void _captureAudioLevelSafe() {
    if (_isCapturingAudio) return; // 防止并发
    _isCapturingAudio = true;
    
    Future(() async {
      try {
        if (isDisposed || !mounted) return;
        await _captureAudioLevel();
      } catch (e) {
        // 静默失败，切换到模拟模式
        _fallbackMode = true;
      } finally {
        _isCapturingAudio = false;
      }
    });
  }
  
  /// 启动音频捕获（增强错误处理和状态跟踪）
  Future<void> _startAudioCapture() async {
    // 检查是否已 dispose 或未挂载
    if (isDisposed || !mounted) {
      debugPrint('[AudioVisualizer] 已 dispose 或未挂载，跳过音频捕获');
      return;
    }
    
    if (!Platform.isWindows) {
      debugPrint('[AudioVisualizer] 非Windows平台，跳过音频捕获');
      return;
    }
    
    // 设置初始化状态
    _isInitializing = true;
    _isCapturing = true;
    
    try {
      debugPrint('[AudioVisualizer] 开始初始化（模拟模式）...');
      
      // 默认使用模拟模式，不创建任何进程
      // 如果需要真实音频，可以通过设置 _useRealAudio = true 启用
      if (_useRealAudio) {
        // 查找音频峰值检测工具路径
        _findAudioMeterPath();
        
        if (_audioMeterPath == null) {
          debugPrint('[AudioVisualizer] 未找到AudioPeakMeter.exe，切换到模拟模式');
          _fallbackMode = true;
        } else {
          debugPrint('[AudioVisualizer] 找到AudioPeakMeter.exe: $_audioMeterPath');
          _fallbackMode = false;
        }
      } else {
        debugPrint('[AudioVisualizer] 使用模拟模式（不创建进程）');
        _fallbackMode = true;
      }
      
      // 定时获取音频电平（降低频率到 200ms，避免过多进程创建）
      _audioTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        // 检查是否已 dispose 或未挂载
        if (isDisposed || !mounted) return;
        
        if (_fallbackMode) {
          _simulateAudioLevel();
        } else {
          // 异步操作在内部处理，不阻塞定时器
          _captureAndUpdateAsync();
        }
      });
      
      // UI更新定时器（保持 50ms 的流畅动画）
      _visualTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (isDisposed || !mounted) return;
        _updateVisualization();
      });
      
      _isInitialized = true;
      _initializationFailed = false;
      debugPrint('[AudioVisualizer] 初始化成功（模式: ${_fallbackMode ? "模拟" : "真实音频"}）');
    } catch (e, stack) {
      debugPrint('[AudioVisualizer] 音频捕获初始化失败: $e');
      
      // 记录错误日志
      ErrorLogger.instance.error(
        e,
        context: 'AudioVisualizerWidget._startAudioCapture',
        stack: stack,
      );
      
      _initializationFailed = true;
      _fallbackMode = true;
      
      // 即使失败也启动定时器，使用模拟数据（不崩溃）
      _audioTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        // 检查是否已 dispose 或未挂载
        if (isDisposed || !mounted) return;
        _simulateAudioLevel();
      });
      _visualTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (isDisposed || !mounted) return;
        _updateVisualization();
      });
    } finally {
      _isInitializing = false;
    }
  }
  
  // 音频峰值检测工具路径
  String? _audioMeterPath;
  
  /// 查找音频峰值检测工具（增强日志记录）
  void _findAudioMeterPath() {
    // 尝试多个可能的路径
    final possiblePaths = [
      'tools/AudioPeakMeter.exe',
      'tools\\AudioPeakMeter.exe',
      '../tools/AudioPeakMeter.exe',
      'AudioPeakMeter.exe',
    ];
    
    // 获取当前可执行文件目录
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    possiblePaths.add('$exeDir/tools/AudioPeakMeter.exe');
    possiblePaths.add('$exeDir\\tools\\AudioPeakMeter.exe');
    possiblePaths.add('$exeDir/AudioPeakMeter.exe');
    possiblePaths.add('$exeDir\\AudioPeakMeter.exe');
    
    debugPrint('[AudioVisualizer] 尝试查找AudioPeakMeter.exe，路径列表:');
    for (final path in possiblePaths) {
      debugPrint('[AudioVisualizer]   - $path');
      if (File(path).existsSync()) {
        _audioMeterPath = path;
        debugPrint('[AudioVisualizer] 找到AudioPeakMeter.exe: $path');
        return;
      }
    }
    debugPrint('[AudioVisualizer] 未找到AudioPeakMeter.exe');
  }
  
  /// 捕获系统音频电平（增强错误处理）
  Future<void> _captureAudioLevel() async {
    // 检查是否已 dispose 或未挂载
    if (isDisposed || !mounted) return;
    
    try {
      if (_audioMeterPath != null) {
        // 使用独立的音频峰值检测工具
        final result = await Process.run(_audioMeterPath!, []);
        
        // 再次检查状态（异步操作后）
        if (isDisposed || !mounted) return;
        
        if (result.exitCode == 0) {
          final output = result.stdout.toString().trim();
          final level = double.tryParse(output) ?? 0.0;
          _currentAudioLevel = level.clamp(0.0, 1.0);
          return;
        } else {
          debugPrint('[AudioVisualizer] AudioPeakMeter.exe 返回错误码: ${result.exitCode}');
          // 切换到回退模式
          _fallbackMode = true;
        }
      }
      
      // 回退方案：使用 PowerShell 直接调用 COM
      final result = await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Command', _getPeakLevelScript()],
        runInShell: true,
      );
      
      // 再次检查状态（异步操作后）
      if (isDisposed || !mounted) return;
      
      if (result.exitCode == 0) {
        final output = result.stdout.toString().trim();
        final level = double.tryParse(output) ?? 0.0;
        _currentAudioLevel = level.clamp(0.0, 1.0);
      } else {
        debugPrint('[AudioVisualizer] PowerShell脚本失败，切换到模拟模式');
        _fallbackMode = true;
      }
    } catch (e) {
      // 捕获失败时切换到回退模式
      debugPrint('[AudioVisualizer] 音频捕获异常: $e');
      _fallbackMode = true;
    }
  }
  
  // 防止并发执行的标志
  bool _isCapturingAudio = false;
  
  /// 安全地执行异步音频捕获和更新
  /// 防止并发执行导致的问题
  void _captureAndUpdateAsync() {
    // 如果已经在捕获中，跳过本次
    if (_isCapturingAudio) return;
    
    _isCapturingAudio = true;
    
    // 使用 Future 包装异步操作，不阻塞定时器
    Future(() async {
      try {
        if (isDisposed || !mounted) return;
        
        await _captureAudioLevel();
        
        if (isDisposed || !mounted) return;
        
        _updateVisualization();
      } catch (e) {
        debugPrint('[AudioVisualizer] 异步捕获异常: $e');
        _fallbackMode = true;
      } finally {
        _isCapturingAudio = false;
      }
    });
  }
  
  /// 模拟音频电平（回退模式）
  /// 当音频捕获失败时使用，生成平滑的模拟波形
  void _simulateAudioLevel() {
    // 检查是否已 dispose
    if (isDisposed) return;
    
    final now = DateTime.now().millisecondsSinceEpoch;
    // 生成平滑的模拟音频波形
    final wave1 = math.sin(now / 500.0) * 0.3;
    final wave2 = math.sin(now / 800.0) * 0.2;
    _currentAudioLevel = (0.2 + wave1 + wave2).clamp(0.0, 0.6);
  }
  
  /// PowerShell 脚本 - 获取系统音频峰值
  String _getPeakLevelScript() {
    return r'''
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class AudioMeter {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    class MMDeviceEnumerator { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator { int NotImpl(); int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice { int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioMeterInformation { int GetPeakValue(out float peak); }
    public static float GetPeak() {
        try {
            var e = (IMMDeviceEnumerator)(new MMDeviceEnumerator());
            IMMDevice d; e.GetDefaultAudioEndpoint(0, 1, out d);
            Guid g = typeof(IAudioMeterInformation).GUID; object o;
            d.Activate(ref g, 1, IntPtr.Zero, out o);
            float p; ((IAudioMeterInformation)o).GetPeakValue(out p);
            return p;
        } catch { return 0; }
    }
}
"@ -ErrorAction SilentlyContinue
[AudioMeter]::GetPeak()
''';
  }
  
  /// 更新可视化效果
  void _updateVisualization() {
    // 增强检查：如果已 dispose 或未挂载，直接返回
    if (isDisposed || !mounted) return;
    
    safeSetState(() {
      final now = DateTime.now().millisecondsSinceEpoch;
      final hasAudio = _currentAudioLevel > 0.01;
      
      for (int i = 0; i < _audioLevels.length; i++) {
        final normalizedPos = i / (_audioLevels.length - 1);
        final centerDist = (normalizedPos - 0.5).abs() * 2;
        
        double targetLevel;
        
        if (hasAudio) {
          // 有音频时：基于真实音频电平
          double baseAmplitude = _currentAudioLevel;
          
          // 不同频段的响应特性
          if (centerDist > 0.7) {
            // 低频（边缘）- 响应更强
            baseAmplitude *= 1.3;
          } else if (centerDist < 0.3) {
            // 高频（中心）- 快速变化
            baseAmplitude *= 0.9;
          }
          
          // 添加随机变化模拟频谱
          final variation = math.sin(now / (100 + _randomSeeds[i] * 80) + i * 0.4).abs() * 0.25;
          final randomPulse = ((now ~/ 80 + i * 17) % 100) / 100;
          final pulse = randomPulse > 0.9 ? (randomPulse - 0.9) * 3 * _currentAudioLevel : 0.0;
          
          targetLevel = (baseAmplitude + variation * _currentAudioLevel + pulse).clamp(0.05, 1.0);
        } else {
          // 无音频时：显示微弱的待机动画
          final idleWave = math.sin(now / 800.0 + i * 0.2).abs() * 0.08;
          targetLevel = 0.03 + idleWave;
        }
        
        // 平滑过渡：上升快，下降慢
        final diff = targetLevel - _audioLevels[i];
        final smoothFactor = diff > 0 ? 0.5 : 0.15;
        _audioLevels[i] = (_audioLevels[i] + diff * smoothFactor).clamp(0.0, 1.0);
      }
    });
  }

  @override
  void dispose() {
    debugPrint('[AudioVisualizer] 开始清理资源');
    
    // 1. 取消定时器
    _audioTimer?.cancel();
    _audioTimer = null;
    _visualTimer?.cancel();
    _visualTimer = null;
    debugPrint('[AudioVisualizer] 定时器已取消');
    
    // 2. 先停止动画控制器
    _glowController.stop();
    debugPrint('[AudioVisualizer] 动画控制器已停止');
    
    // 3. 终止音频进程（带超时）
    _terminateAudioProcess();
    
    // 4. 清理动画控制器
    _glowController.dispose();
    
    // 5. 重置状态
    _isCapturing = false;
    
    debugPrint('[AudioVisualizer] 资源清理完成');
    super.dispose();
  }
  
  /// 终止音频进程（带超时和强制终止）
  void _terminateAudioProcess() {
    if (_audioProcess == null) {
      debugPrint('[AudioVisualizer] 无音频进程需要终止');
      return;
    }
    
    try {
      // 尝试正常终止
      _audioProcess!.kill();
      debugPrint('[AudioVisualizer] 已发送终止信号到音频进程');
    } catch (e) {
      debugPrint('[AudioVisualizer] 终止音频进程时发生错误: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 如果已经 dispose，返回空容器避免渲染错误
    if (isDisposed) {
      return const SizedBox.shrink();
    }
    
    // 纯透明背景，无卡片框，底部对齐显示
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 根据容器尺寸自适应计算音频条参数
          final availableWidth = constraints.maxWidth - 16; // 减去左右padding
          final availableHeight = constraints.maxHeight - 16; // 减去上下padding
          final barWidth = (availableWidth / _audioLevels.length - 2).clamp(4.0, 12.0); // 每个条的宽度
          final maxBarHeight = availableHeight * 0.9; // 最大高度为容器高度的90%
          
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly, // 均匀分布
              crossAxisAlignment: CrossAxisAlignment.end, // 底部对齐
              children: List.generate(_audioLevels.length, (index) {
                return Flexible(
                  child: _buildAudioBar(_audioLevels[index], index, barWidth, maxBarHeight),
                );
              }),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAudioBar(double level, int index, double barWidth, double maxBarHeight) {
    // 如果已经 dispose，返回空容器避免渲染错误
    if (isDisposed) {
      return const SizedBox.shrink();
    }
    
    // 根据皮肤获取颜色
    final colors = _getBarColors(level, index);
    final baseColor = colors.$1;
    final brightColor = colors.$2;
    
    // 根据皮肤决定是否显示发光效果
    final showGlow = widget.skin == AudioVisualizerSkin.neon || 
                     widget.skin == AudioVisualizerSkin.fire ||
                     widget.skin == AudioVisualizerSkin.ocean;
    
    // 根据皮肤类型设置间距
    final barMargin = widget.skin == AudioVisualizerSkin.blueBar || 
                      widget.skin == AudioVisualizerSkin.redBar
        ? const EdgeInsets.symmetric(horizontal: 3) // 蓝色/红色柱状：增大间距
        : const EdgeInsets.symmetric(horizontal: 1); // 其他皮肤：默认间距
    
    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, child) {
        // 在 builder 中再次检查 dispose 状态，防止动画回调时出错
        if (isDisposed || !mounted) {
          return const SizedBox.shrink();
        }
        
        final glowIntensity = _glowController.value * 0.4 + 0.6;
        // 自适应高度：最小高度为maxBarHeight的5%，最大为maxBarHeight
        final minHeight = maxBarHeight * 0.05;
        final barHeight = level * (maxBarHeight - minHeight) + minHeight;
        
        return Container(
          margin: barMargin,
          width: barWidth,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 50),
            curve: Curves.easeOut,
            height: barHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: widget.skin == AudioVisualizerSkin.pinkPurple || 
                        widget.skin == AudioVisualizerSkin.blueBar ||
                        widget.skin == AudioVisualizerSkin.redBar
                    ? [baseColor, baseColor] // 粉紫风格、蓝色柱状和红色柱状：纯色，无渐变
                    : [baseColor, brightColor, brightColor.withOpacity(0.9)],
                stops: widget.skin == AudioVisualizerSkin.pinkPurple || 
                       widget.skin == AudioVisualizerSkin.blueBar ||
                       widget.skin == AudioVisualizerSkin.redBar
                    ? null
                    : const [0.0, 0.5, 1.0],
              ),
              borderRadius: BorderRadius.circular(barWidth / 2), // 圆润的边角，根据宽度自适应
              boxShadow: showGlow && level > 0.25
                  ? [
                      BoxShadow(
                        color: baseColor.withOpacity(0.5 * glowIntensity * level),
                        blurRadius: 10 * level,
                        spreadRadius: 2 * level,
                      ),
                      BoxShadow(
                        color: brightColor.withOpacity(0.3 * glowIntensity),
                        blurRadius: 6,
                        spreadRadius: 0,
                        offset: const Offset(0, -2),
                      ),
                    ]
                  : null, // 粉紫风格无发光
            ),
          ),
        );
      },
    );
  }
  
  /// 根据皮肤获取音频条颜色
  (Color, Color) _getBarColors(double level, int index) {
    final normalizedPos = index / _audioLevels.length;
    
    switch (widget.skin) {
      case AudioVisualizerSkin.pinkPurple:
        // 粉紫简约风格：深紫 -> 浅粉 -> 玫红，随机分布
        final colors = [
          const Color(0xFF8B4789), // 深紫红
          const Color(0xFFD4A5C9), // 浅粉紫
          const Color(0xFFE91E8C), // 玫红
          const Color(0xFFB76BA3), // 中紫粉
          const Color(0xFFC97BB8), // 淡紫
        ];
        // 使用随机种子选择颜色，让分布更自然
        final colorIndex = ((_randomSeeds[index] * 5).floor()) % colors.length;
        final color = colors[colorIndex];
        return (color, color);
        
      case AudioVisualizerSkin.blueBar:
        // 蓝色柱状风格：纯蓝色，无渐变
        const color = Color(0xFF2196F3); // Material Blue 500
        return (color, color);
        
      case AudioVisualizerSkin.redBar:
        // 红色柱状风格：纯红色，无渐变
        const color = Color(0xFFF44336); // Material Red 500
        return (color, color);
        
      case AudioVisualizerSkin.ocean:
        // 海洋风格：青色 -> 蓝色
        final hue = 180 + normalizedPos * 60; // 180-240
        final baseColor = HSLColor.fromAHSL(1.0, hue, 0.7, 0.5 + level * 0.2).toColor();
        final brightColor = HSLColor.fromAHSL(1.0, hue, 0.8, 0.65).toColor();
        return (baseColor, brightColor);
        
      case AudioVisualizerSkin.fire:
        // 火焰风格：红色 -> 橙色 -> 黄色
        final hue = normalizedPos * 60; // 0-60
        final baseColor = HSLColor.fromAHSL(1.0, hue, 0.9, 0.5 + level * 0.15).toColor();
        final brightColor = HSLColor.fromAHSL(1.0, hue, 0.95, 0.6).toColor();
        return (baseColor, brightColor);
        
      case AudioVisualizerSkin.mono:
        // 单色极简风格：白色/灰色
        final lightness = 0.5 + level * 0.4;
        final color = HSLColor.fromAHSL(1.0, 0, 0, lightness).toColor();
        return (color, color);
        
      case AudioVisualizerSkin.neon:
      default:
        // 霓虹风格：彩虹渐变
        final hue = (normalizedPos * 270 + 180) % 360;
        final saturation = 0.75 + level * 0.25;
        final lightness = 0.5 + level * 0.15;
        final baseColor = HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
        final brightColor = HSLColor.fromAHSL(1.0, hue, 0.9, 0.7).toColor();
        return (baseColor, brightColor);
    }
  }
}

// 扩展方法：为 double 添加 sin 方法
extension DoubleExtension on double {
  double sin() => math.sin(this);
}

/// 护眼模式控制面板小部件
/// 显示护眼模式状态和快捷控制（实际覆盖由 C# 程序 EyeCareOverlay.exe 处理）
class EyeCareWidget extends StatefulWidget {
  final double opacity;
  
  const EyeCareWidget({super.key, this.opacity = 0.9});

  @override
  State<EyeCareWidget> createState() => _EyeCareWidgetState();
}

class _EyeCareWidgetState extends State<EyeCareWidget> {
  @override
  Widget build(BuildContext context) {
    // 护眼模式现在由 C# 程序处理，这里只显示提示信息
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.remove_red_eye,
                color: Colors.green.shade300,
                size: 32,
              ),
              const SizedBox(height: 12),
              Text(
                '护眼模式',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '系统级护眼覆盖',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.green.withOpacity(0.5),
                    width: 1,
                  ),
                ),
                child: Text(
                  '请在首页小部件卡片中\n开启或关闭护眼模式',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 护眼模式数据类（保留用于兼容）
class EyeCareMode {
  final String name;
  final Color color;
  final String description;
  
  EyeCareMode({
    required this.name,
    required this.color,
    required this.description,
  });
}
