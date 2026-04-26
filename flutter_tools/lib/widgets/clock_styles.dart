import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
class ClockStyleInfo {
  final ClockStyle style;
  final String name;
  final IconData icon;
  final String description;

  const ClockStyleInfo({
    required this.style,
    required this.name,
    required this.icon,
    required this.description,
  });
}

/// 预设时钟样式列表
const List<ClockStyleInfo> clockStyles = [
  ClockStyleInfo(
    style: ClockStyle.frostedGlass,
    name: '毛玻璃',
    icon: Icons.blur_on,
    description: '半透明毛玻璃效果',
  ),
  ClockStyleInfo(
    style: ClockStyle.analog,
    name: '模拟时钟',
    icon: Icons.watch,
    description: '传统表盘样式',
  ),
  ClockStyleInfo(
    style: ClockStyle.flip,
    name: '翻页时钟',
    icon: Icons.flip,
    description: '复古翻页效果',
  ),
  ClockStyleInfo(
    style: ClockStyle.minimal,
    name: '极简时钟',
    icon: Icons.remove_circle_outline,
    description: '简约纯净风格',
  ),
  ClockStyleInfo(
    style: ClockStyle.world,
    name: '世界时钟',
    icon: Icons.public,
    description: '多时区显示',
  ),
  ClockStyleInfo(
    style: ClockStyle.artistic,
    name: '艺术时钟',
    icon: Icons.palette,
    description: '动态艺术效果',
  ),
  ClockStyleInfo(
    style: ClockStyle.calendar,
    name: '日历时钟',
    icon: Icons.calendar_today,
    description: '日历+时钟组合',
  ),
];

/// 多样式时钟小部件
class MultiStyleClockWidget extends StatefulWidget {
  final double opacity;
  final ClockStyle style;
  final VoidCallback? onSettingsTap;

  const MultiStyleClockWidget({
    super.key,
    this.opacity = 0.9,
    this.style = ClockStyle.frostedGlass,
    this.onSettingsTap,
  });

  @override
  State<MultiStyleClockWidget> createState() => _MultiStyleClockWidgetState();
}

class _MultiStyleClockWidgetState extends State<MultiStyleClockWidget>
    with TickerProviderStateMixin {
  late Timer _timer;
  DateTime _now = DateTime.now();
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _animController.dispose();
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
        child: _buildClockContent(),
      ),
    );
  }

  LinearGradient _getGradient() {
    switch (widget.style) {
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
    switch (widget.style) {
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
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
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              dateFormat.format(_now),
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 数字时钟
  Widget _buildDigitalClock() {
    final timeFormat = DateFormat('HH:mm:ss');
    final dateFormat = DateFormat('yyyy年MM月dd日 EEEE', 'zh_CN');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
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
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              dateFormat.format(_now),
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 模拟时钟 - 自适应布局
  Widget _buildAnalogClock() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 根据容器大小计算时钟尺寸，取宽高较小值的70%
        final size = math.min(constraints.maxWidth, constraints.maxHeight) * 0.7;
        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: AnalogClockPainter(
                dateTime: _now,
                hourHandColor: Colors.white,
                minuteHandColor: Colors.white,
                secondHandColor: Colors.red,
                tickColor: Colors.white.withOpacity(0.5),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 翻页时钟 - 自适应布局
  Widget _buildFlipClock() {
    final hour = _now.hour.toString().padLeft(2, '0');
    final minute = _now.minute.toString().padLeft(2, '0');
    final second = _now.second.toString().padLeft(2, '0');

    return LayoutBuilder(
      builder: (context, constraints) {
        // 根据容器宽度计算字体大小
        final fontSize = constraints.maxWidth * 0.1;
        final colonSize = fontSize * 1.1;
        final padding = constraints.maxWidth * 0.02;
        
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildFlipCardAdaptive(hour, fontSize, padding),
                Text(':', style: TextStyle(color: Colors.white, fontSize: colonSize)),
                _buildFlipCardAdaptive(minute, fontSize, padding),
                Text(':', style: TextStyle(color: Colors.white, fontSize: colonSize)),
                _buildFlipCardAdaptive(second, fontSize, padding),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFlipCardAdaptive(String value, double fontSize, double padding) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: padding),
      padding: EdgeInsets.symmetric(horizontal: padding * 2, vertical: padding),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(8),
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
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
    );
  }

  /// 极简时钟 - 自适应布局
  Widget _buildMinimalClock() {
    final timeFormat = DateFormat('HH:mm');

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            timeFormat.format(_now),
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.w100,
              color: Colors.grey.shade800,
              letterSpacing: 8,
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = math.min(constraints.maxWidth * 0.05, 16.0);
        final cityFontSize = fontSize * 0.8;
        
        return Padding(
          padding: EdgeInsets.all(constraints.maxWidth * 0.04),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: cities.map((city) {
              final localTime = _now.toUtc().add(Duration(hours: city.$2));
              final timeStr = DateFormat('HH:mm').format(localTime);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      city.$1,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: cityFontSize,
                      ),
                    ),
                  ),
                  Text(
                    timeStr,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: fontSize,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        );
      },
    );
  }

  /// 艺术时钟 - 自适应布局
  Widget _buildArtisticClock() {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = math.min(constraints.maxWidth, constraints.maxHeight) * 0.6;
            final fontSize = size * 0.24;
            final strokeWidth = size * 0.03;
            
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 动态圆环
                  SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // 秒环
                        CircularProgressIndicator(
                          value: _now.second / 60,
                          strokeWidth: strokeWidth,
                          backgroundColor: Colors.white.withOpacity(0.2),
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                        // 时间文字
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            DateFormat('HH:mm').format(_now),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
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
        padding: const EdgeInsets.all(16),
        child: FittedBox(
          fit: BoxFit.contain,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 日历部分
              Container(
                width: 100,
                height: 100,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      month,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      day,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      dayOfWeek,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // 时钟部分
              SizedBox(
                width: 100,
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
                      ),
                    ),
                    Text(
                      ':${_now.second.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 14,
                        fontFamily: 'monospace',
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
class AnalogClockPainter extends CustomPainter {
  final DateTime dateTime;
  final Color hourHandColor;
  final Color minuteHandColor;
  final Color secondHandColor;
  final Color tickColor;

  AnalogClockPainter({
    required this.dateTime,
    required this.hourHandColor,
    required this.minuteHandColor,
    required this.secondHandColor,
    required this.tickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // 绘制表盘刻度
    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.5;

    for (int i = 0; i < 12; i++) {
      final angle = (i * 30 - 90) * math.pi / 180;
      final innerRadius = radius * 0.8;
      final outerRadius = radius * 0.95;
      final start = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      final end = Offset(
        center.dx + outerRadius * math.cos(angle),
        center.dy + outerRadius * math.sin(angle),
      );
      canvas.drawLine(start, end, tickPaint);
    }

    // 绘制时针
    final hourAngle = ((dateTime.hour % 12) + dateTime.minute / 60) * 30 - 90;
    _drawHand(canvas, center, radius * 0.5, hourAngle, hourHandColor, 4);

    // 绘制分针
    final minuteAngle = (dateTime.minute + dateTime.second / 60) * 6 - 90;
    _drawHand(canvas, center, radius * 0.7, minuteAngle, minuteHandColor, 3);

    // 绘制秒针
    final secondAngle = dateTime.second * 6 - 90;
    _drawHand(canvas, center, radius * 0.8, secondAngle, secondHandColor, 1.5);

    // 绘制中心点
    final centerPaint = Paint()..color = secondHandColor;
    canvas.drawCircle(center, 4, centerPaint);
  }

  void _drawHand(Canvas canvas, Offset center, double length, double angle,
      Color color, double width) {
    final radians = angle * math.pi / 180;
    final end = Offset(
      center.dx + length * math.cos(radians),
      center.dy + length * math.sin(radians),
    );
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, end, paint);
  }

  @override
  bool shouldRepaint(covariant AnalogClockPainter oldDelegate) {
    return oldDelegate.dateTime != dateTime;
  }
}
