import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'launch_button.dart';

/// 快捷启动小部件窗口
/// 
/// 作为独立的桌面窗口显示，提供常用功能的快速启动按钮
class QuickLauncherWindow extends StatefulWidget {
  const QuickLauncherWindow({Key? key}) : super(key: key);

  @override
  State<QuickLauncherWindow> createState() => _QuickLauncherWindowState();
}

class _QuickLauncherWindowState extends State<QuickLauncherWindow> {
  late List<LaunchButton> _buttons;

  @override
  void initState() {
    super.initState();
    _initButtons();
  }

  /// 初始化启动按钮列表
  void _initButtons() {
    _buttons = [
      const LaunchButton(
        id: 'settings',
        label: '设置',
        icon: Icons.settings,
        color: Colors.blue,
        type: LaunchType.uri,
        command: 'ms-settings:',
      ),
      const LaunchButton(
        id: 'calculator',
        label: '计算器',
        icon: Icons.calculate,
        color: Colors.green,
        type: LaunchType.process,
        command: 'calc.exe',
      ),
      const LaunchButton(
        id: 'terminal',
        label: '终端',
        icon: Icons.terminal,
        color: Colors.orange,
        type: LaunchType.process,
        command: 'wt.exe',
        fallback: 'cmd.exe',
      ),
      const LaunchButton(
        id: 'task_manager',
        label: '任务管理器',
        icon: Icons.assessment,
        color: Colors.purple,
        type: LaunchType.process,
        command: 'taskmgr.exe',
      ),
      const LaunchButton(
        id: 'control_panel',
        label: '控制面板',
        icon: Icons.dashboard,
        color: Colors.red,
        type: LaunchType.process,
        command: 'control.exe',
      ),
      const LaunchButton(
        id: 'explorer',
        label: '资源管理器',
        icon: Icons.folder,
        color: Colors.teal,
        type: LaunchType.process,
        command: 'explorer.exe',
      ),
    ];
  }

  /// 处理按钮点击事件 - 启动系统工具
  Future<void> _onButtonTap(LaunchButton button) async {
    try {
      switch (button.type) {
        case LaunchType.process:
          // 使用Process.start启动exe程序（不等待完成）
          await _launchProcess(button.command, button.fallback);
          break;
        case LaunchType.uri:
          // 使用Windows的start命令打开URI协议
          await Process.start('cmd', ['/c', 'start', '', button.command], mode: ProcessStartMode.detached);
          break;
        case LaunchType.url:
          // 使用url_launcher打开URL
          final uri = Uri.parse(button.command);
          final launched = await launchUrl(uri);
          if (!launched) {
            debugPrint('无法打开: ${button.command}');
          }
          break;
      }
    } catch (e) {
      debugPrint('启动失败: ${button.label} - $e');
    }
  }

  /// 启动进程，支持回退命令
  Future<void> _launchProcess(String command, String? fallback) async {
    try {
      // 使用Process.start启动进程，不等待完成
      await Process.start(command, [], mode: ProcessStartMode.detached);
    } catch (e) {
      debugPrint('启动 $command 失败: $e');
      // 如果有备用命令，尝试启动备用
      if (fallback != null) {
        try {
          await Process.start(fallback, [], mode: ProcessStartMode.detached);
        } catch (e2) {
          debugPrint('启动备用命令 $fallback 也失败: $e2');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 使用灵活布局，2行3列，共6个按钮
    return Scaffold(
      backgroundColor: Colors.transparent,  // 透明背景
      body: LayoutBuilder(
        builder: (context, constraints) {
          // 根据容器尺寸自适应调整间距
          final minDimension = constraints.maxWidth < constraints.maxHeight 
              ? constraints.maxWidth 
              : constraints.maxHeight;
          final padding = (minDimension * 0.04).clamp(8.0, 20.0);
          final gap = (minDimension * 0.03).clamp(6.0, 16.0);
          
          return Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              children: [
                // 第一行：3个按钮
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[0],
                          onTap: () => _onButtonTap(_buttons[0]),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[1],
                          onTap: () => _onButtonTap(_buttons[1]),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[2],
                          onTap: () => _onButtonTap(_buttons[2]),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: gap),
                // 第二行：3个按钮
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[3],
                          onTap: () => _onButtonTap(_buttons[3]),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[4],
                          onTap: () => _onButtonTap(_buttons[4]),
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        child: _LaunchButtonWidget(
                          button: _buttons[5],
                          onTap: () => _onButtonTap(_buttons[5]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 启动按钮UI组件
class _LaunchButtonWidget extends StatefulWidget {
  final LaunchButton button;
  final VoidCallback onTap;

  const _LaunchButtonWidget({
    required this.button,
    required this.onTap,
  });

  @override
  State<_LaunchButtonWidget> createState() => _LaunchButtonWidgetState();
}

class _LaunchButtonWidgetState extends State<_LaunchButtonWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 根据可用空间动态调整图标和文字大小
            final minDimension = constraints.maxWidth < constraints.maxHeight 
                ? constraints.maxWidth 
                : constraints.maxHeight;
            // 扩大自适应范围，支持更大的尺寸
            final iconSize = (minDimension * 0.4).clamp(20.0, 56.0);
            final fontSize = (minDimension * 0.14).clamp(9.0, 18.0);
            final spacing = (minDimension * 0.08).clamp(4.0, 12.0);
            
            // 纯图标样式，无卡片包裹
            return AnimatedScale(
              scale: _isHovered ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 150),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.all(minDimension * 0.08),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 图标带发光效果
                      Container(
                        decoration: _isHovered ? BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: widget.button.color.withOpacity(0.5),
                              blurRadius: 16,
                              spreadRadius: 4,
                            ),
                          ],
                        ) : null,
                        child: Icon(
                          widget.button.icon,
                          size: iconSize,
                          color: widget.button.color,
                        ),
                      ),
                      SizedBox(height: spacing),
                      Text(
                        widget.button.label,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withOpacity(0.9),  // 白色文字
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
