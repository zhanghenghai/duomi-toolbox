import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';

class TimeScreenPage extends StatefulWidget {
  const TimeScreenPage({super.key});

  @override
  State<TimeScreenPage> createState() => _TimeScreenPageState();
}

class _TimeScreenPageState extends State<TimeScreenPage> {
  Timer? _timer;
  DateTime _currentTime = DateTime.now();
  bool _isFullScreen = false;
  
  // 颜色设置
  Color _backgroundColor = Colors.black;
  Color _textColor = Colors.white;

  @override
  void initState() {
    super.initState();
    // 每秒更新一次时间
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _currentTime = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    // 退出时恢复状态栏和窗口状态
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    if (_isFullScreen) {
      windowManager.setFullScreen(false);
    }
    super.dispose();
  }

  void _toggleFullScreen() async {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });
    
    if (_isFullScreen) {
      // 进入全屏模式 - 让窗口真正全屏
      await windowManager.setFullScreen(true);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    } else {
      // 退出全屏模式
      await windowManager.setFullScreen(false);
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  Future<bool> _onWillPop() async {
    if (_isFullScreen) {
      await windowManager.setFullScreen(false);
    }
    return true;
  }

  void _showColorSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('颜色设置'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('背景颜色', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildColorOption(Colors.black, '黑色', isBackground: true),
                  _buildColorOption(Colors.grey.shade900, '深灰', isBackground: true),
                  _buildColorOption(Colors.blue.shade900, '深蓝', isBackground: true),
                  _buildColorOption(Colors.purple.shade900, '深紫', isBackground: true),
                  _buildColorOption(Colors.green.shade900, '深绿', isBackground: true),
                  _buildColorOption(Colors.red.shade900, '深红', isBackground: true),
                  _buildColorOption(Colors.white, '白色', isBackground: true),
                  _buildColorOption(Colors.grey.shade200, '浅灰', isBackground: true),
                ],
              ),
              const SizedBox(height: 20),
              const Text('文字颜色', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildColorOption(Colors.white, '白色', isBackground: false),
                  _buildColorOption(Colors.black, '黑色', isBackground: false),
                  _buildColorOption(Colors.blue, '蓝色', isBackground: false),
                  _buildColorOption(Colors.purple, '紫色', isBackground: false),
                  _buildColorOption(Colors.green, '绿色', isBackground: false),
                  _buildColorOption(Colors.red, '红色', isBackground: false),
                  _buildColorOption(Colors.orange, '橙色', isBackground: false),
                  _buildColorOption(Colors.pink, '粉色', isBackground: false),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorOption(Color color, String label, {required bool isBackground}) {
    final isSelected = isBackground 
        ? _backgroundColor == color 
        : _textColor == color;
    
    return InkWell(
      onTap: () {
        setState(() {
          if (isBackground) {
            _backgroundColor = color;
          } else {
            _textColor = color;
          }
        });
        Navigator.of(context).pop();
      },
      child: Container(
        width: 80,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.grey.shade400,
            width: isSelected ? 3 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: color.computeLuminance() > 0.5 ? Colors.black : Colors.white,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeFormat = DateFormat('HH:mm:ss');
    final dateFormat = DateFormat('yyyy年MM月dd日');
    
    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) async {
        if (_isFullScreen) {
          await windowManager.setFullScreen(false);
        }
      },
      child: Scaffold(
      backgroundColor: _backgroundColor,
      body: GestureDetector(
        onDoubleTap: _toggleFullScreen,
        child: Container(
          decoration: BoxDecoration(
            color: _backgroundColor,
          ),
          child: Stack(
            children: [
              // 主时间显示
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 时间显示
                    TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 300),
                      tween: Tween(begin: 0.0, end: 1.0),
                      builder: (context, value, child) {
                        return Opacity(
                          opacity: value,
                          child: Text(
                            timeFormat.format(_currentTime),
                            style: TextStyle(
                              fontSize: 120,
                              fontWeight: FontWeight.w200,
                              color: _textColor,
                              letterSpacing: 8,
                              shadows: [
                                Shadow(
                                  blurRadius: 30,
                                  color: _textColor.withOpacity(0.3),
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 30),
                    // 日期显示
                    Text(
                      dateFormat.format(_currentTime),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w300,
                        color: _textColor.withOpacity(0.8),
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 秒数进度条
                    Container(
                      width: 300,
                      height: 4,
                      margin: const EdgeInsets.only(top: 20),
                      decoration: BoxDecoration(
                        color: _textColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _currentTime.second / 60,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _textColor,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: _textColor.withOpacity(0.5),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 顶部工具栏（非全屏模式下显示）
              if (!_isFullScreen)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    leading: IconButton(
                      icon: Icon(Icons.arrow_back, color: _textColor),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    title: Text(
                      '时间屏幕',
                      style: TextStyle(color: _textColor),
                    ),
                    actions: [
                      IconButton(
                        icon: Icon(Icons.palette, color: _textColor),
                        onPressed: _showColorSettings,
                        tooltip: '颜色设置',
                      ),
                      IconButton(
                        icon: Icon(
                          _isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                          color: _textColor,
                        ),
                        onPressed: _toggleFullScreen,
                        tooltip: _isFullScreen ? '退出全屏' : '进入全屏',
                      ),
                    ],
                  ),
                ),
              // 底部提示（全屏模式下显示）
              if (_isFullScreen)
                Positioned(
                  bottom: 40,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: _textColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _textColor.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '双击屏幕退出全屏',
                        style: TextStyle(
                          color: _textColor.withOpacity(0.7),
                          fontSize: 14,
                          letterSpacing: 1,
                        ),
                      ),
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
