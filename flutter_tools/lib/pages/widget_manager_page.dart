import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WidgetManagerPage extends StatefulWidget {
  const WidgetManagerPage({super.key});

  @override
  State<WidgetManagerPage> createState() => _WidgetManagerPageState();
}

class _WidgetManagerPageState extends State<WidgetManagerPage> {
  // 小部件列表（统一尺寸 320x200）
  final List<DesktopWidget> _widgets = [
    const DesktopWidget(
      id: 'clock',
      name: '桌面时钟',
      description: '透明悬浮时钟，显示当前时间和日期',
      icon: Icons.access_time,
      color: Colors.blue,
      defaultSize: Size(320, 200),  // 统一尺寸
    ),
    const DesktopWidget(
      id: 'system_monitor',
      name: '系统监控',
      description: 'CPU、内存、网络及磁盘IO监控',
      icon: Icons.monitor_heart,
      color: Colors.green,
      defaultSize: Size(260, 260),  // 统一尺寸
    ),
    const DesktopWidget(
      id: 'sticky_note',
      name: '桌面便签',
      description: '透明便签，随时记录想法',
      icon: Icons.sticky_note_2,
      color: Colors.amber,
      defaultSize: Size(320, 300),  // 增加高度以显示更多文字
    ),
    const DesktopWidget(
      id: 'countdown',
      name: '倒计时',
      description: '重要日期倒计时显示',
      icon: Icons.event,
      color: Colors.indigo,
      defaultSize: Size(320, 200),  // 统一尺寸
    ),

    const DesktopWidget(
      id: 'weather',
      name: '天气小部件',
      description: '显示当前天气信息',
      icon: Icons.cloud,
      color: Colors.cyan,
      defaultSize: Size(320, 200),  // 统一尺寸
    ),
    const DesktopWidget(
      id: 'audio_visualizer',
      name: '音效可视化',
      description: '实时显示音频播放频谱效果',
      icon: Icons.graphic_eq,
      color: Colors.deepPurple,
      defaultSize: Size(320, 200),  // 统一尺寸
    ),
    const DesktopWidget(
      id: 'eye_care',
      name: '护眼模式',
      description: '全屏护眼色调覆盖，保护视力',
      icon: Icons.remove_red_eye,
      color: Colors.green,
      defaultSize: Size(1920, 1080),  // 全屏尺寸
      isFullScreen: true,  // 标记为全屏部件
    ),
  ];

  final Map<String, WindowController?> _activeWindows = {};
  final Map<String, WidgetSettings> _widgetSettings = {};

  @override
  void initState() {
    super.initState();
    _loadSettings();

    // 定期检查窗口是否仍然存在
    _startWindowMonitoring();
  }

  Timer? _windowMonitorTimer;

  void _startWindowMonitoring() {
    _windowMonitorTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _checkWindowStatus();
    });
  }

  Future<void> _checkWindowStatus() async {
    for (final entry in _activeWindows.entries.toList()) {
      if (entry.value != null) {
        try {
          // 尝试获取窗口信息，如果失败说明窗口已关闭
          await entry.value!.setTitle(entry.value!.windowId.toString());
        } catch (e) {
          // 窗口已关闭，更新状态
          setState(() {
            _activeWindows[entry.key] = null;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _windowMonitorTimer?.cancel();
    super.dispose();
  }

  // 获取屏幕宽度（使用 Windows 命令）
  Future<double> _getScreenWidth() async {
    try {
      if (Platform.isWindows) {
        final result = await Process.run('wmic', [
          'path', 'Win32_VideoController', 'get', 'CurrentHorizontalResolution', '/value'
        ]);
        final output = result.stdout.toString();
        final match = RegExp(r'CurrentHorizontalResolution=(\d+)').firstMatch(output);
        if (match != null) {
          return double.parse(match.group(1)!);
        }
      }
    } catch (_) {}
    return 1920; // 默认值
  }
  
  // 获取屏幕高度（使用 Windows 命令）
  Future<double> _getScreenHeight() async {
    try {
      if (Platform.isWindows) {
        final result = await Process.run('wmic', [
          'path', 'Win32_VideoController', 'get', 'CurrentVerticalResolution', '/value'
        ]);
        final output = result.stdout.toString();
        final match = RegExp(r'CurrentVerticalResolution=(\d+)').firstMatch(output);
        if (match != null) {
          return double.parse(match.group(1)!);
        }
      }
    } catch (_) {}
    return 1080; // 默认值
  }
  
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    
    // 获取屏幕尺寸
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();
    
    for (final widget in _widgets) {
      // 始终使用默认位置（基于实际屏幕尺寸），只加载透明度设置
      final defaultPos = WidgetDefaultPositions.getDefaultPosition(
        widget.id, 
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );
      final settingsJson = prefs.getString('widget_${widget.id}_settings');
      double opacity = 0.9;
      
      if (settingsJson != null) {
        try {
          final saved = WidgetSettings.fromJson(jsonDecode(settingsJson));
          opacity = saved.opacity;
        } catch (_) {}
      }
      
      _widgetSettings[widget.id] = WidgetSettings(
        opacity: opacity,
        x: defaultPos.dx,
        y: defaultPos.dy,
      );
    }
    setState(() {});
  }

  Future<void> _saveSettings(String widgetId, WidgetSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'widget_${widgetId}_settings',
      jsonEncode(settings.toJson()),
    );
    _widgetSettings[widgetId] = settings;
  }

  Future<void> _toggleWidget(DesktopWidget widget) async {
    if (_activeWindows[widget.id] != null) {
      // 关闭小部件
      try {
        await _activeWindows[widget.id]!.close();
      } catch (_) {}
      setState(() {
        _activeWindows[widget.id] = null;
      });
    } else {
      // 打开小部件
      try {
        // 获取设置，如果没有则使用默认位置
        WidgetSettings settings;
        if (_widgetSettings[widget.id] != null) {
          settings = _widgetSettings[widget.id]!;
        } else {
          final defaultPos = WidgetDefaultPositions.getDefaultPosition(widget.id);
          settings = WidgetSettings(x: defaultPos.dx, y: defaultPos.dy);
        }
        
        final window = await DesktopMultiWindow.createWindow(jsonEncode({
          'widgetId': widget.id,
          'widgetName': widget.name,
          'opacity': settings.opacity,
        }));

        // 设置窗口属性：无边框、置顶、透明
        // 如果是全屏部件，使用全屏尺寸
        if (widget.isFullScreen) {
          final screenWidth = await _getScreenWidth();
          final screenHeight = await _getScreenHeight();
          await window.setFrame(const Offset(0, 0) & Size(screenWidth, screenHeight));
        } else {
          await window.setFrame(Offset(settings.x, settings.y) & widget.defaultSize);
        }
        await window.setTitle(widget.name);

        window.show();

        setState(() {
          _activeWindows[widget.id] = window;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('无法创建小部件窗口: $e')),
          );
        }
      }
    }
  }

  void _showSettingsDialog(DesktopWidget widget) {
    final settings = _widgetSettings[widget.id] ?? WidgetSettings();
    double opacity = settings.opacity;
    double x = settings.x;
    double y = settings.y;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(widget.icon, color: widget.color),
              const SizedBox(width: 8),
              Text('${widget.name} 设置'),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('透明度: ${(opacity * 100).toInt()}%'),
                Slider(
                  value: opacity,
                  min: 0.3,
                  max: 1.0,
                  divisions: 14,
                  onChanged: (v) => setDialogState(() => opacity = v),
                ),
                const SizedBox(height: 16),
                Text('位置 X: ${x.toInt()}'),
                Slider(
                  value: x,
                  min: 0,
                  max: 1920,
                  onChanged: (v) => setDialogState(() => x = v),
                ),
                const SizedBox(height: 8),
                Text('位置 Y: ${y.toInt()}'),
                Slider(
                  value: y,
                  min: 0,
                  max: 1080,
                  onChanged: (v) => setDialogState(() => y = v),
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
                final newSettings = WidgetSettings(
                  opacity: opacity,
                  x: x,
                  y: y,
                );
                _saveSettings(widget.id, newSettings);
                Navigator.pop(context);
                
                // 如果窗口已打开，更新位置
                if (_activeWindows[widget.id] != null) {
                  _activeWindows[widget.id]!.setFrame(
                    Offset(x, y) & widget.defaultSize,
                  );
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  /// 一键启动指定的4个部件
  Future<void> _launchFourWidgets() async {
    // 定义要启动的4个部件ID
    final targetWidgetIds = ['clock', 'system_monitor', 'countdown', 'weather'];
    
    for (final widgetId in targetWidgetIds) {
      // 查找对应的部件
      final widget = _widgets.firstWhere(
        (w) => w.id == widgetId,
        orElse: () => _widgets.first,
      );
      
      // 如果部件未启动，则启动它
      if (_activeWindows[widget.id] == null) {
        await _toggleWidget(widget);
        // 添加短暂延迟，避免同时创建过多窗口
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已启动桌面时钟、系统监控、倒计时、天气小部件'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('桌面小部件'),
        centerTitle: true,
        actions: [
          FilledButton.icon(
            icon: const Icon(Icons.rocket_launch),
            label: const Text('一键启动'),
            onPressed: _launchFourWidgets,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.blue,
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            icon: const Icon(Icons.close_fullscreen),
            label: const Text('全部关闭'),
            onPressed: () async {
              for (final entry in _activeWindows.entries) {
                if (entry.value != null) {
                  try {
                    await entry.value!.close();
                  } catch (_) {}
                }
              }
              setState(() {
                _activeWindows.clear();
              });
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 根据屏幕宽度动态调整列数
            int crossAxisCount = 3;
            if (constraints.maxWidth > 1400) {
              crossAxisCount = 6;
            } else if (constraints.maxWidth > 1100) {
              crossAxisCount = 5;
            } else if (constraints.maxWidth > 800) {
              crossAxisCount = 4;
            }

            return GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.2, // 调整卡片宽高比，使其更紧凑
              ),
              itemCount: _widgets.length,
              itemBuilder: (context, index) {
                final widget = _widgets[index];
                final isActive = _activeWindows[widget.id] != null;
                
                return _WidgetCard(
                  widget: widget,
                  isActive: isActive,
                  onToggle: () => _toggleWidget(widget),
                  onSettings: () => _showSettingsDialog(widget),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// 小部件数据模型
class DesktopWidget {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final Size defaultSize;
  final bool isFullScreen;  // 是否为全屏部件

  const DesktopWidget({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.color,
    required this.defaultSize,
    this.isFullScreen = false,  // 默认不是全屏
  });
}

// 小部件设置
class WidgetSettings {
  final double opacity;
  final double x;
  final double y;

  WidgetSettings({
    this.opacity = 0.9,
    this.x = 100,
    this.y = 100,
  });

  Map<String, dynamic> toJson() => {
    'opacity': opacity,
    'x': x,
    'y': y,
  };

  factory WidgetSettings.fromJson(Map<String, dynamic> json) => WidgetSettings(
    opacity: (json['opacity'] as num?)?.toDouble() ?? 0.9,
    x: (json['x'] as num?)?.toDouble() ?? 100,
    y: (json['y'] as num?)?.toDouble() ?? 100,
  );
}

/// 小部件默认位置配置
/// 单列布局，紧贴右边缘，距离右侧30px，部件间距30px
class WidgetDefaultPositions {
  // 固定边距和间距
  static const double edgeMargin = 30;   // 距离屏幕右边缘30px
  static const double gap = 30;          // 部件之间间距30px
  static const double topMargin = 30;    // 距离顶部30px
  static const double taskbarHeight = 60; // 任务栏预留高度
  
  // 默认尺寸
  static const double defaultWidth = 260;
  static const double defaultHeight = 160;
  static const double stickyNoteHeight = 240;
  
  /// 获取小部件的默认位置（使用默认尺寸）
  static Offset getDefaultPosition(String widgetId, {double screenWidth = 1920, double screenHeight = 1080}) {
    // 默认高度映射
    const defaultHeights = <String, double>{
      'clock': defaultHeight,
      'system_monitor': defaultHeight,
      'countdown': defaultHeight,
      'weather': defaultHeight,
      'sticky_note': stickyNoteHeight,
    };
    
    // 特殊处理音效可视化
    if (widgetId == 'audio_visualizer') {
      const audioVisualizerWidth = 1000.0;
      const audioVisualizerHeight = 250.0;
      final x = (screenWidth - audioVisualizerWidth) / 2;
      final y = screenHeight - audioVisualizerHeight - 80;
      return Offset(x, y);
    }
    
    // 特殊处理快捷启动
    if (widgetId == 'quick_launcher_new') {
      const quickLauncherWidth = 800.0;
      const quickLauncherHeight = 160.0;
      final x = screenWidth - edgeMargin - quickLauncherWidth;
      final y = screenHeight - edgeMargin - taskbarHeight - quickLauncherHeight;
      return Offset(x, y);
    }
    
    // x 坐标：距离右边缘30px
    final x = screenWidth - edgeMargin - defaultWidth;
    
    // y 坐标：根据上方小部件的高度累加计算
    double y = topMargin;
    
    // 定义小部件的垂直排列顺序
    const order = ['clock', 'system_monitor', 'countdown', 'weather', 'sticky_note'];
    
    for (final id in order) {
      if (id == widgetId) {
        break; // 找到当前小部件，停止累加
      }
      // 累加上方小部件的高度 + 间距
      final h = defaultHeights[id] ?? defaultHeight;
      y += h + gap;
    }
    
    return Offset(x, y);
  }
}

// 小部件卡片
class _WidgetCard extends StatefulWidget {
  final DesktopWidget widget;
  final bool isActive;
  final VoidCallback onToggle;
  final VoidCallback onSettings;

  const _WidgetCard({
    required this.widget,
    required this.isActive,
    required this.onToggle,
    required this.onSettings,
  });

  @override
  State<_WidgetCard> createState() => _WidgetCardState();
}

class _WidgetCardState extends State<_WidgetCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.identity()..scale(_isHovered ? 1.02 : 1.0),
        child: Card(
          elevation: _isHovered ? 8 : 2,
          shadowColor: widget.widget.color.withOpacity(0.3),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: widget.isActive
                ? BorderSide(color: widget.widget.color.withOpacity(0.5), width: 2)
                : BorderSide.none,
          ),
          child: InkWell(
            onTap: widget.onToggle,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: widget.isActive
                      ? [
                          widget.widget.color.withOpacity(0.15),
                          widget.widget.color.withOpacity(0.25),
                        ]
                      : [
                          widget.widget.color.withOpacity(0.05),
                          widget.widget.color.withOpacity(0.1),
                        ],
                ),
              ),
              child: Stack(
                children: [
                  // 背景装饰圆圈
                  Positioned(
                    right: -20,
                    bottom: -20,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.widget.color.withOpacity(0.05),
                      ),
                    ),
                  ),
                  // 主要内容
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 顶部：图标和开关
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: widget.widget.color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: widget.widget.color.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                widget.widget.icon,
                                color: widget.widget.color,
                                size: 24,
                              ),
                            ),
                            const Spacer(),
                            Transform.scale(
                              scale: 0.85,
                              child: Switch(
                                value: widget.isActive,
                                onChanged: (_) => widget.onToggle(),
                                activeThumbColor: widget.widget.color,
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ),
                        
                        // 中间：名称和描述
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                widget.widget.name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: widget.widget.color,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.widget.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                                  fontSize: 11,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        
                        // 底部：状态和设置
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // 运行状态
                            if (widget.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.green.withOpacity(0.3),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        color: Colors.green,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '运行中',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: Colors.green,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            // 设置按钮
                            Container(
                              decoration: BoxDecoration(
                                color: widget.widget.color.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: IconButton(
                                onPressed: widget.onSettings,
                                icon: Icon(
                                  Icons.settings_outlined,
                                  size: 18,
                                  color: widget.widget.color,
                                ),
                                padding: const EdgeInsets.all(6),
                                constraints: const BoxConstraints(),
                                tooltip: '设置',
                              ),
                            ),
                          ],
                        ),
                      ],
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

