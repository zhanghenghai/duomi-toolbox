// 新首页 - 整合小部件管理和工具快捷入口
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/pages/what_to_eat_page.dart';
import 'package:flutter_tools/pages/weather_page.dart';
import 'package:flutter_tools/pages/screenshot_tool_page.dart';
import 'package:flutter_tools/pages/calendar_page.dart';
import 'package:flutter_tools/pages/translate_page.dart';
import 'package:flutter_tools/pages/alarm_page.dart';
import 'package:flutter_tools/pages/note_page.dart';
import 'package:flutter_tools/pages/pomodoro_page.dart';
import 'package:flutter_tools/pages/software_page.dart';
import 'package:flutter_tools/services/crash_recovery_service.dart';
import 'package:flutter_tools/services/error_logger.dart';
import 'package:flutter_tools/services/eye_care_service.dart';
import 'package:flutter_tools/services/widget_container_service.dart';

// 桌面小部件数据模型
class DesktopWidget {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final Size defaultSize;
  final bool isFullScreen; // 是否为全屏部件

  const DesktopWidget({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.color,
    required this.defaultSize,
    this.isFullScreen = false, // 默认不是全屏
  });
}

// 小部件设置模型
class WidgetSettings {
  final double opacity;
  final double x;
  final double y;
  final double width; // 0 表示使用基准默认尺寸进行缩放
  final double height; // 0 表示使用基准默认尺寸进行缩放
  final int skinIndex; // 皮肤索引（用于音效可视化）

  WidgetSettings({
    this.opacity = 0.9,
    this.x = 100,
    this.y = 100,
    this.width = 0,
    this.height = 0,
    this.skinIndex = 1, // 默认粉紫风格
  });

  Map<String, dynamic> toJson() => {
        'opacity': opacity,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'skinIndex': skinIndex,
      };

  factory WidgetSettings.fromJson(Map<String, dynamic> json) => WidgetSettings(
        opacity: (json['opacity'] as num?)?.toDouble() ?? 0.9,
        x: (json['x'] as num?)?.toDouble() ?? 100,
        y: (json['y'] as num?)?.toDouble() ?? 100,
        width: (json['width'] as num?)?.toDouble() ?? 0,
        height: (json['height'] as num?)?.toDouble() ?? 0,
        skinIndex: (json['skinIndex'] as int?) ?? 1,
      );
}

/// 小部件默认位置配置
/// 双列布局：
/// 第一列（靠右）：桌面时钟、系统监控、桌面便签
/// 第二列（左边）：倒计时、天气、快捷启动
/// 第三列（更左边）：截图录屏
class WidgetDefaultPositions {
  // 固定边距和间距（1920x1080 基准值）
  static const double edgeMargin = 30; // 距离屏幕边缘30px
  static const double gap = 30; // 部件之间间距30px
  static const double columnGap = 30; // 列之间间距30px
  static const double topMargin = 30; // 距离顶部30px
  static const double taskbarHeight = 60; // 任务栏预留高度

  // 默认尺寸（1920x1080 基准值）
  static const double defaultWidth = 260;
  static const double defaultHeight = 160;
  static const double monitorHeight = 260; // 系统监控高度（与实际 defaultSize 保持一致）
  static const double stickyNoteHeight = 240;

  // 三列布局配置
  static const List<String> column1 = [
    'clock',
    'system_monitor',
    'sticky_note',
    'quick_launcher_new'
  ];
  static const List<String> column2 = ['translate', 'countdown', 'weather'];
  static const List<String> column3 = ['screen_capture']; // 第三列：截图录屏

  /// 获取缩放比例 (以 1920x1080 为基准)
  static double getScale(double screenWidth) {
    if (screenWidth <= 0) return 1.0;
    return screenWidth / 1920.0;
  }

  /// 获取缩放后的尺寸
  static Size getScaledSize(Size baseSize, double screenWidth) {
    double scale = getScale(screenWidth);
    return Size(baseSize.width * scale, baseSize.height * scale);
  }

  /// 获取小部件的默认位置（使用缩放后的尺寸）
  static Offset getDefaultPosition(String widgetId,
      {double screenWidth = 1920, double screenHeight = 1080}) {
    double scale = getScale(screenWidth);

    // 特殊处理音效可视化
    if (widgetId == 'audio_visualizer') {
      return getAudioVisualizerPosition(1000 * scale, 250 * scale,
          screenWidth: screenWidth, screenHeight: screenHeight);
    }
    if (widgetId == 'desktop_manager') {
      return getDesktopManagerPosition(720 * scale, 110 * scale,
          screenWidth: screenWidth, screenHeight: screenHeight);
    }

    return getPositionForWidget(widgetId, defaultWidth * scale, {},
        screenWidth: screenWidth, screenHeight: screenHeight);
  }

  /// 根据小部件ID和实际宽度计算位置
  static Offset getPositionForWidget(
      String widgetId,
      double width, // 实际宽度，用于计算 x 坐标
      Map<String, double> allWidgetHeights, // 此参数仅用于兼容，不影响位置计算
      {double screenWidth = 1920,
      double screenHeight = 1080,
      double? height}) {
    double scale = getScale(screenWidth);

    // 保持固定边距和间距（不随比例缩放）
    final double sEdgeMargin = edgeMargin;
    final double sGap = gap;
    final double sColumnGap = columnGap;
    final double sTopMargin = topMargin;
    final double sDefaultWidth = defaultWidth * scale;
    final double sDefaultHeight = defaultHeight * scale;
    final double sStickyNoteHeight = stickyNoteHeight * scale;

    // 特殊处理音效可视化：使用专用位置计算方法
    if (widgetId == 'audio_visualizer') {
      return getAudioVisualizerPosition(width, height ?? (250 * scale),
          screenWidth: screenWidth, screenHeight: screenHeight);
    }
    if (widgetId == 'desktop_manager') {
      return getDesktopManagerPosition(width, height ?? (110 * scale),
          screenWidth: screenWidth, screenHeight: screenHeight);
    }

    double x, y;

    // 判断部件在哪一列
    if (column1.contains(widgetId)) {
      // 第一列（靠右）：x = 屏幕宽度 - 边距 - 宽度
      x = screenWidth - sEdgeMargin - width;

      // y 坐标：根据在列中的位置计算
      y = sTopMargin;
      for (final id in column1) {
        if (id == widgetId) break;

        // 优先使用传入的实时高度，如果没有则使用默认缩放高度
        double h;
        if (allWidgetHeights.containsKey(id)) {
          h = allWidgetHeights[id]!;
        } else if (id == 'system_monitor') {
          h = 260 * scale;
        } else if (id == 'sticky_note') {
          h = 240 * scale;
        } else {
          h = 160 * scale;
        }
        y += h + sGap;
      }
    } else if (column2.contains(widgetId)) {
      // 第二列（左边）：x = 屏幕宽度 - 边距 - 第一列宽度 - 列间距 - 宽度
      x = screenWidth - sEdgeMargin - sDefaultWidth - sColumnGap - width;

      // y 坐标：根据在列中的位置计算
      y = sTopMargin;
      for (final id in column2) {
        if (id == widgetId) break;

        // 优先使用传入的实时高度，如果没有则使用默认缩放高度
        double h;
        if (allWidgetHeights.containsKey(id)) {
          h = allWidgetHeights[id]!;
        } else if (id == 'countdown') {
          h = 200 * scale; // 倒计时默认高度
        } else if (id == 'weather') {
          h = 160 * scale; // 天气默认高度
        } else {
          h = 180 * scale; // 快捷启动默认高度
        }
        y += h + sGap;
      }
    } else if (column3.contains(widgetId)) {
      // 第三列（更左边）：x = 屏幕宽度 - 边距 - 第一列宽度 - 列间距 - 第二列宽度 - 列间距 - 宽度
      x = screenWidth -
          sEdgeMargin -
          sDefaultWidth -
          sColumnGap -
          sDefaultWidth -
          sColumnGap -
          width;

      // y 坐标：根据在列中的位置计算
      y = sTopMargin;
      for (final id in column3) {
        if (id == widgetId) break;

        // 优先使用传入的实时高度，如果没有则使用默认缩放高度
        double h;
        if (allWidgetHeights.containsKey(id)) {
          h = allWidgetHeights[id]!;
        } else if (id == 'screen_capture') {
          h = 260 * scale; // 截图录屏默认高度
        } else {
          h = 160 * scale;
        }
        y += h + sGap;
      }
    } else {
      // 其他部件（如 eye_care）：放在第一列下方
      x = screenWidth - sEdgeMargin - width;
      y = sTopMargin +
          (sDefaultHeight + sGap) +
          (monitorHeight * scale + sGap) +
          (sDefaultHeight + sGap); // 修正偏移计算
    }

    debugPrint(
        '[WidgetDefaultPositions] $widgetId: x=$x, y=$y (screenWidth=$screenWidth, scale=$scale)');
    return Offset(x, y);
  }

  /// 获取快捷启动的位置
  static Offset getQuickLauncherPosition(double width, double height,
      {double screenWidth = 1920, double screenHeight = 1080}) {
    return getPositionForWidget('quick_launcher_new', width, {},
        screenWidth: screenWidth, screenHeight: screenHeight, height: height);
  }

  /// 获取音效可视化的位置（底部居中）
  static Offset getAudioVisualizerPosition(double width, double height,
      {double screenWidth = 1920, double screenHeight = 1080}) {
    double scale = getScale(screenWidth);
    final x = (screenWidth - width) / 2;
    // 底部间距也保持固定值（例如 80px，或根据需求调整为固定值）
    final y = screenHeight - height - 80;
    debugPrint('[WidgetDefaultPositions] audio_visualizer: x=$x, y=$y');
    return Offset(x, y);
  }

  /// 获取桌面管理部件的位置（底部居中，类似 Dock）
  static Offset getDesktopManagerPosition(double width, double height,
      {double screenWidth = 1920, double screenHeight = 1080}) {
    final x = (screenWidth - width) / 2;
    final y = screenHeight - height - taskbarHeight - 10;
    debugPrint('[WidgetDefaultPositions] desktop_manager: x=$x, y=$y');
    return Offset(x, y);
  }
}

class QuickAccessTool {
  final String id;
  final String name;
  final String description; // 添加描述字段用于搜索
  final IconData icon;
  final Color color;
  final Widget? page; // 改为可选，用于区分首页工具和搜索结果
  final String? category; // 工具分类，用于搜索结果导航

  const QuickAccessTool({
    required this.id,
    required this.name,
    this.description = '',
    required this.icon,
    required this.color,
    this.page,
    this.category,
  });
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();

  // 活动小部件状态持久化存储键
  static const String _activeWidgetIdsKey = 'active_widget_ids';

  // 所有小部件列表（优化后的紧凑尺寸）
  final List<DesktopWidget> _allWidgets = const [
    DesktopWidget(
      id: 'clock',
      name: '桌面时钟',
      description: '透明悬浮时钟，显示当前时间和日期',
      icon: Icons.access_time,
      color: Colors.blue,
      defaultSize: Size(260, 160), // 紧凑尺寸
    ),
    DesktopWidget(
      id: 'system_monitor',
      name: '系统监控',
      description: 'CPU、内存、网络及磁盘IO监控',
      icon: Icons.monitor_heart,
      color: Colors.green,
      defaultSize: Size(260, 260), // 增加高度以显示磁盘 IO
    ),
    DesktopWidget(
      id: 'sticky_note',
      name: '桌面便签',
      description: '透明便签，随时记录想法',
      icon: Icons.sticky_note_2,
      color: Colors.amber,
      defaultSize: Size(260, 240), // 便签需要更多高度
    ),
    DesktopWidget(
      id: 'quick_launcher_new',
      name: '快捷启动',
      description: '快速访问常用系统工具（控制面板、设置、计算器、命令行等）',
      icon: Icons.apps,
      color: Colors.deepOrange,
      defaultSize: Size(260, 180), // 增加高度以容纳更多图标和间距
    ),
    DesktopWidget(
      id: 'translate',
      name: '翻译',
      description: '多语言即时翻译，使用可配置代理接口',
      icon: Icons.translate,
      color: Colors.purple,
      defaultSize: Size(260, 360), // 与其他部件保持一致的宽度
    ),
    DesktopWidget(
      id: 'countdown',
      name: '倒计时',
      description: '重要日期倒计时显示',
      icon: Icons.event,
      color: Colors.indigo,
      defaultSize: Size(260, 200), // 增加默认高度，避免初始遮挡
    ),
    DesktopWidget(
      id: 'weather',
      name: '天气小部件',
      description: '显示当前天气信息',
      icon: Icons.cloud,
      color: Colors.cyan,
      defaultSize: Size(260, 160), // 紧凑尺寸
    ),
    DesktopWidget(
      id: 'desktop_manager',
      name: '桌面管理',
      description: '类似 Dock 的桌面应用栏，管理应用、文件夹和文件快捷入口',
      icon: Icons.desktop_windows,
      color: Colors.teal,
      defaultSize: Size(980, 110),
    ),
    DesktopWidget(
      id: 'audio_visualizer',
      name: '音效可视化',
      description: '实时显示音频播放频谱效果',
      icon: Icons.graphic_eq,
      color: Colors.deepPurple,
      defaultSize: Size(1000, 250), // 适合桌面底部显示
    ),
    DesktopWidget(
      id: 'screen_capture',
      name: '截图录屏',
      description: '全屏/区域截图，图片编辑，MP4录屏（支持暂停）',
      icon: Icons.screenshot_monitor,
      color: Colors.redAccent,
      defaultSize: Size(280, 260), // 增加高度以显示所有控件
    ),
    DesktopWidget(
      id: 'eye_care',
      name: '护眼模式',
      description: '系统级护眼覆盖，减少蓝光保护视力',
      icon: Icons.remove_red_eye,
      color: Colors.green,
      defaultSize: Size(260, 160), // 紧凑尺寸
      isFullScreen: false, // 不再使用 Flutter 全屏窗口
    ),
  ];

  // 首页显示的工具列表
  late final List<QuickAccessTool> _allTools;

  // 全局搜索工具列表（包含所有工具）
  late final List<QuickAccessTool> _globalTools;

  // 过滤后的列表
  List<DesktopWidget> _filteredWidgets = const [];
  List<QuickAccessTool> _filteredTools = const [];

  // 小部件状态管理
  final Map<String, WindowController?> _activeWindows = {};
  final Map<String, WidgetSettings> _widgetSettings = {};
  Timer? _windowMonitorTimer;

  // 小部件架构模式：true = widget_host（更稳定），false = multi_window
  bool _useWidgetHost = true; // 启用新架构，避免 flutter_windows.dll 崩溃
  final Set<String> _widgetHostActiveWidgets = {}; // widget_host 模式下的活动小部件

  // 小部件置顶状态（全局）
  bool _widgetsAlwaysOnTop = false; // 默认不置顶

  // 小部件位置锁定状态（全局）
  bool _widgetsPositionLocked = false; // 默认未锁定

  // 护眼模式服务
  final EyeCareService _eyeCareService = EyeCareService();
  StreamSubscription<bool>? _eyeCareStatusSubscription;

  // 小部件位置和大小变化监听
  StreamSubscription<Map<String, dynamic>>? _boundsChangedSubscription;

  bool _isInitializing = true; // 是否正在初始化过程中
  void initState() {
    super.initState();

    // 延迟初始化，确保 widget 完全构建后再执行异步操作
    // 这样可以避免在 initState 中直接调用异步方法导致的问题
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeServices();
    });

    // 初始化工具列表（日常分类的前8个工具）
    _allTools = [
      const QuickAccessTool(
        id: 'what_to_eat',
        name: '吃什么',
        icon: Icons.restaurant_outlined,
        color: Colors.orange,
        description: '随机推荐美食，解决选择困难',
        page: WhatToEatPage(),
      ),
      const QuickAccessTool(
        id: 'weather',
        name: '天气',
        icon: Icons.wb_sunny_outlined,
        color: Colors.blue,
        description: '实时天气预报和空气质量',
        page: WeatherPage(),
      ),
      const QuickAccessTool(
        id: 'screenshot',
        name: '截图工具',
        icon: Icons.screenshot_outlined,
        color: Colors.red,
        description: '快速截图、标注和分享',
        page: ScreenshotToolPage(),
      ),
      const QuickAccessTool(
        id: 'calendar',
        name: '日历',
        icon: Icons.calendar_today_outlined,
        color: Colors.green,
        description: '日程管理和节假日查看',
        page: CalendarPage(),
      ),
      const QuickAccessTool(
        id: 'translate',
        name: '翻译',
        icon: Icons.translate_outlined,
        color: Colors.purple,
        description: '多语言即时翻译工具',
        page: TranslatePage(),
      ),
      const QuickAccessTool(
        id: 'alarm',
        name: '闹钟',
        icon: Icons.alarm_outlined,
        color: Colors.teal,
        description: '定时提醒和闹钟设置',
        page: AlarmPage(),
      ),
      const QuickAccessTool(
        id: 'note',
        name: '笔记',
        icon: Icons.note_outlined,
        color: Colors.indigo,
        description: '快速记录灵感和想法',
        page: NotePage(),
      ),
      const QuickAccessTool(
        id: 'pomodoro',
        name: '番茄钟',
        icon: Icons.timer_outlined,
        color: Colors.pink,
        description: '专注工作，高效时间管理',
        page: PomodoroPage(),
      ),
    ];

    // 初始化全局搜索工具列表（包含所有主要工具）
    _globalTools = [
      ..._allTools, // 包含首页的8个工具
      // 其他常用工具
      const QuickAccessTool(
        id: 'countdown',
        name: '倒计时',
        description: '自定义时间倒计时提醒',
        icon: Icons.hourglass_empty_outlined,
        color: Colors.amber,
        category: '日常',
      ),
      const QuickAccessTool(
        id: 'decision',
        name: '做决定',
        description: '随机选择帮你做决定',
        icon: Icons.casino_outlined,
        color: Colors.deepOrange,
        category: '日常',
      ),
      const QuickAccessTool(
        id: 'calculator',
        name: '计算器',
        description: '简单计算工具',
        icon: Icons.calculate_outlined,
        color: Colors.blue,
        category: '计算',
      ),
      const QuickAccessTool(
        id: 'password_generator',
        name: '密码生成器',
        description: '安全随机密码生成工具',
        icon: Icons.lock_outlined,
        color: Colors.orange,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'qrcode',
        name: '二维码工具',
        description: '生成文本/链接/WiFi二维码',
        icon: Icons.qr_code_2_outlined,
        color: Colors.green,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'formatter',
        name: 'JSON/XML格式化',
        description: 'JSON和XML格式化/压缩工具',
        icon: Icons.data_object_outlined,
        color: Colors.purple,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'regex',
        name: '正则表达式测试器',
        description: '实时测试正则表达式匹配',
        icon: Icons.pattern_outlined,
        color: Colors.indigo,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'base64',
        name: 'Base64编解码',
        description: '文本/文件Base64编码解码',
        icon: Icons.transform_outlined,
        color: Colors.cyan,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'hash',
        name: '哈希计算器',
        description: 'MD5/SHA等哈希值计算',
        icon: Icons.tag_outlined,
        color: Colors.teal,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'timestamp',
        name: '时间戳转换器',
        description: 'Unix时间戳与日期转换',
        icon: Icons.access_time_outlined,
        color: Colors.brown,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'url_encoder',
        name: 'URL编解码',
        description: 'URL编码解码和解析',
        icon: Icons.link_outlined,
        color: Colors.blueGrey,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'uuid',
        name: 'UUID生成器',
        description: 'UUID/GUID v1/v4/v5生成',
        icon: Icons.fingerprint_outlined,
        color: Colors.deepPurple,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'text_diff',
        name: '文本差异对比',
        description: '左右对比和统一视图',
        icon: Icons.compare_arrows_outlined,
        color: Colors.pink,
        category: '开发',
      ),
      const QuickAccessTool(
        id: 'markdown',
        name: 'Markdown编辑器',
        description: '实时预览、导出HTML/PDF',
        icon: Icons.edit_note_outlined,
        color: Colors.lightBlue,
        category: '办公',
      ),
      const QuickAccessTool(
        id: 'pdf_merge',
        name: 'PDF合并',
        description: '合并多个PDF文件',
        icon: Icons.merge_outlined,
        color: Colors.red,
        category: '办公',
      ),
      const QuickAccessTool(
        id: 'image_compress',
        name: '图片压缩',
        description: '批量压缩图片减小体积',
        icon: Icons.compress_outlined,
        color: Colors.lightGreen,
        category: '图片',
      ),
      const QuickAccessTool(
        id: 'image_convert',
        name: '图片格式转换',
        description: 'JPG/PNG/WebP等格式互转',
        icon: Icons.transform_outlined,
        color: Colors.lime,
        category: '图片',
      ),
      const QuickAccessTool(
        id: 'system_info',
        name: '系统信息',
        description: 'CPU、内存、磁盘、环境变量',
        icon: Icons.computer_outlined,
        color: Colors.grey,
        category: '系统',
      ),
      const QuickAccessTool(
        id: 'port_scanner',
        name: '端口扫描器',
        description: '扫描指定IP的开放端口',
        icon: Icons.radar_outlined,
        color: Colors.deepOrange,
        category: '系统',
      ),
    ];

    // 初始化时显示所有内容
    _filteredWidgets = _allWidgets;
    _filteredTools = _allTools;

    // 启动窗口监控（不涉及异步操作，可以在 initState 中调用）
    _startWindowMonitoring();
  }

  /// 初始化所有服务（串行执行，避免并发问题）
  /// 这个方法在 widget 完全构建后通过 addPostFrameCallback 调用
  Future<void> _initializeServices() async {
    debugPrint('[HomePage] 开始初始化服务...');

    // 针对自启动场景，增加初始化前的延迟，等待系统显示设置稳定
    await Future.delayed(const Duration(seconds: 2));

    try {
      // 0. 加载置顶状态和锁定状态
      final prefs = await SharedPreferences.getInstance();
      _widgetsAlwaysOnTop =
          prefs.getBool('widgets_always_on_top') ?? false; // 默认不置顶
      _widgetsPositionLocked =
          prefs.getBool('widgets_position_locked') ?? false; // 默认未锁定

      // 1. 首先初始化护眼模式服务（不恢复状态）
      debugPrint('[HomePage] 初始化护眼模式服务...');
      await _eyeCareService.init();

      // 监听护眼模式状态变化
      _eyeCareStatusSubscription =
          _eyeCareService.statusStream.listen((isRunning) {
        if (mounted) {
          setState(() {
            // 状态变化时更新 UI
          });
        }
      });

      // 2. 启动 widget_host（如果使用新架构）
      if (_useWidgetHost) {
        debugPrint('[HomePage] 启动 WidgetContainer 服务...');
        final started = await WidgetContainerService.instance.start();
        if (started) {
          debugPrint('[HomePage] WidgetContainer 启动成功');

          // 监听小部件位置和大小变化
          _boundsChangedSubscription =
              WidgetContainerService.instance.boundsChanged.listen((data) {
            _onWidgetBoundsChanged(
                data['id'] as String,
                data['x'] as double,
                data['y'] as double,
                data['width'] as double,
                data['height'] as double);
          });

          // 同步 C# 容器中的小部件状态
          debugPrint('[HomePage] 同步小部件状态...');
          final activeIds =
              await WidgetContainerService.instance.getActiveWidgetIds();
          if (activeIds.isNotEmpty) {
            debugPrint('[HomePage] C# 容器中已有小部件: $activeIds');
            setState(() {
              _widgetHostActiveWidgets.clear();
              _widgetHostActiveWidgets.addAll(activeIds);
            });
          }
        } else {
          debugPrint('[HomePage] WidgetContainer 启动失败，小部件可能无法显示');
          // 显示提示
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('小部件容器启动失败，请确保 WidgetContainer.exe 已编译'),
                    duration: Duration(seconds: 5),
                  ),
                );
              }
            });
          }
        }
      }

      // 3. 加载小部件设置（这会恢复之前打开的部件）
      debugPrint('[HomePage] 加载小部件设置...');
      await _loadSettings();

      // 4. 最后恢复护眼模式（如果之前是启用状态）
      // 放在最后是因为护眼模式是全屏覆盖，不会与其他部件冲突
      if (_eyeCareService.settings.enabled) {
        debugPrint('[HomePage] 检测到上次护眼模式已启用，延迟恢复...');
        // 额外延迟 500ms，确保其他部件完全初始化
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) {
          try {
            await _eyeCareService.start();
            debugPrint('[HomePage] 护眼模式恢复成功');
          } catch (e) {
            debugPrint('[HomePage] 护眼模式恢复失败: $e');
          }
        }
      }

      debugPrint('[HomePage] 所有服务初始化完成');
    } catch (e, stack) {
      debugPrint('[HomePage] 服务初始化失败: $e');
      debugPrint('[HomePage] 堆栈: $stack');
      // 即使初始化失败，也不应该导致应用崩溃
    } finally {
      _isInitializing = false;
      debugPrint('[HomePage] 服务初始化阶段结束');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _windowMonitorTimer?.cancel();
    _eyeCareStatusSubscription?.cancel();
    _boundsChangedSubscription?.cancel();
    // 关闭护眼模式（如果正在运行）
    // 使用 userInitiated: false 表示这是应用关闭，不是用户主动关闭
    // 这样下次启动时可以自动恢复护眼模式
    if (_eyeCareService.isRunning) {
      _eyeCareService.stop(userInitiated: false);
    }
    // 关闭 widget_host（如果使用新架构）
    if (_useWidgetHost && WidgetContainerService.instance.isConnected) {
      WidgetContainerService.instance.stop();
    }
    super.dispose();
  }

  // 获取屏幕工作区域宽度（考虑 DPI 缩放）
  Future<double> _getScreenWidth() async {
    for (int i = 0; i < 5; i++) {
      try {
        if (Platform.isWindows) {
          final primary = await screenRetriever.getPrimaryDisplay();
          final width = primary.visibleSize?.width;
          if (width != null && width > 100) {
            // 增加合理性检查
            debugPrint('[HomePage] 第 ${i + 1} 次尝试获取屏幕宽度成功: $width');
            return width;
          }
        }
      } catch (e) {
        debugPrint('[HomePage] 第 ${i + 1} 次获取屏幕宽度失败: $e');
      }
      // 如果获取失败或数值不合理，等待一段时间重试
      await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
    }

    // 降级方案：原有 PowerShell 方式
    try {
      if (Platform.isWindows) {
        final result = await Process.run('powershell', [
          '-Command',
          'Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width'
        ]);
        final output = result.stdout.toString().trim();
        final width = double.tryParse(output);
        if (width != null && width > 0) {
          debugPrint('[HomePage] 通过 PowerShell 获取屏幕宽度: $width');
          return width;
        }
      }
    } catch (e) {
      debugPrint('[HomePage] 通过 PowerShell 获取屏幕宽度失败: $e');
    }
    return 1920; // 默认值
  }

  // 获取屏幕工作区域高度（考虑 DPI 缩放）
  Future<double> _getScreenHeight() async {
    for (int i = 0; i < 5; i++) {
      try {
        if (Platform.isWindows) {
          final primary = await screenRetriever.getPrimaryDisplay();
          final height = primary.visibleSize?.height;
          if (height != null && height > 100) {
            debugPrint('[HomePage] 第 ${i + 1} 次尝试获取屏幕高度成功: $height');
            return height;
          }
        }
      } catch (e) {
        debugPrint('[HomePage] 第 ${i + 1} 次获取屏幕高度失败: $e');
      }
      await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
    }

    try {
      if (Platform.isWindows) {
        final result = await Process.run('powershell', [
          '-Command',
          'Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height'
        ]);
        final output = result.stdout.toString().trim();
        final height = double.tryParse(output);
        if (height != null && height > 0) {
          debugPrint('[HomePage] 通过 PowerShell 获取屏幕高度: $height');
          return height;
        }
      }
    } catch (e) {
      debugPrint('[HomePage] 通过 PowerShell 获取屏幕高度失败: $e');
    }
    return 1080; // 默认值
  }

  // 加载小部件设置
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // 获取屏幕尺寸
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();

    // 第一遍：加载所有小部件的尺寸设置
    final widgetHeights = <String, double>{};
    final widgetWidths = <String, double>{};
    final widgetOpacities = <String, double>{};
    final widgetSkinIndexes = <String, int>{};

    for (final widget in _allWidgets) {
      final settingsJson = prefs.getString('widget_${widget.id}_settings');

      // 获取基准默认尺寸并根据当前屏幕宽度进行缩放
      final scaledDefaultSize =
          WidgetDefaultPositions.getScaledSize(widget.defaultSize, screenWidth);

      // 初始值使用缩放后的默认值
      double width = scaledDefaultSize.width;
      double height = scaledDefaultSize.height;
      double opacity = 0.9;
      int skinIndex = 1;

      if (settingsJson != null) {
        try {
          final saved = WidgetSettings.fromJson(jsonDecode(settingsJson));
          opacity = saved.opacity;
          skinIndex = saved.skinIndex;
          // 如果保存了自定义尺寸（>0），则使用保存的尺寸
          if (saved.width > 0) {
            width = saved.width;
          }
          if (saved.height > 0) {
            height = saved.height;
          }

          // 特殊处理系统监控：如果保存的高度小于缩放后的基准高度，自动升级
          if (widget.id == 'system_monitor' &&
              height < scaledDefaultSize.height) {
            height = scaledDefaultSize.height;
          }
          if (widget.id == 'desktop_manager' &&
              width < scaledDefaultSize.width) {
            width = scaledDefaultSize.width;
          }
        } catch (_) {}
      }

      widgetWidths[widget.id] = width;
      widgetHeights[widget.id] = height;
      widgetOpacities[widget.id] = opacity;
      widgetSkinIndexes[widget.id] = skinIndex;
    }

    // 第二遍：根据所有小部件的尺寸计算位置
    for (final widget in _allWidgets) {
      final width = widgetWidths[widget.id] ?? widget.defaultSize.width;
      final height = widgetHeights[widget.id] ?? widget.defaultSize.height;
      final opacity = widgetOpacities[widget.id] ?? 0.9;
      final skinIndex = widgetSkinIndexes[widget.id] ?? 1;

      double x, y;

      // 优先从已加载的设置中获取保存的位置（如果不是 100, 100 默认值）
      final savedSettingsJson = prefs.getString('widget_${widget.id}_settings');
      WidgetSettings? saved;
      if (savedSettingsJson != null) {
        try {
          saved = WidgetSettings.fromJson(jsonDecode(savedSettingsJson));
        } catch (_) {}
      }

      if (saved != null) {
        // 如果有保存的位置，直接使用（解决自启动位置偏移问题）
        x = widget.id == 'desktop_manager'
            ? WidgetDefaultPositions.getDesktopManagerPosition(
                width,
                height,
                screenWidth: screenWidth,
                screenHeight: screenHeight,
              ).dx
            : saved.x;
        y = saved.y;
        debugPrint('[HomePage] 使用保存的位置: ${widget.id} -> ($x, $y)');
      } else {
        // 否则使用默认位置逻辑
        if (widget.id == 'quick_launcher_new') {
          // 快捷启动：根据尺寸计算位置，保持固定边距30px
          final pos = WidgetDefaultPositions.getQuickLauncherPosition(
            width,
            height,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
          x = pos.dx;
          y = pos.dy;
        } else if (widget.id == 'audio_visualizer') {
          // 音效可视化：底部居中
          final pos = WidgetDefaultPositions.getAudioVisualizerPosition(
            width,
            height,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
          x = pos.dx;
          y = pos.dy;
        } else if (widget.id == 'desktop_manager') {
          // 桌面管理：底部居中
          final pos = WidgetDefaultPositions.getDesktopManagerPosition(
            width,
            height,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
          x = pos.dx;
          y = pos.dy;
        } else {
          // 普通小部件：使用动态位置计算（保持右对齐和30px间距）
          final pos = WidgetDefaultPositions.getPositionForWidget(
            widget.id,
            width,
            widgetHeights,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
          );
          x = pos.dx;
          y = pos.dy;
        }
        debugPrint('[HomePage] 计算默认位置: ${widget.id} -> ($x, $y)');
      }

      _widgetSettings[widget.id] = WidgetSettings(
        opacity: opacity,
        x: x,
        y: y,
        width: width,
        height: height,
        skinIndex: skinIndex,
      );
    }

    if (mounted) {
      setState(() {});
    }

    // 恢复之前打开的小部件
    await _restoreActiveWidgets();
  }

  // 保存小部件设置
  Future<void> _saveSettings(String widgetId, WidgetSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'widget_${widgetId}_settings',
      jsonEncode(settings.toJson()),
    );
    _widgetSettings[widgetId] = settings;
  }

  /// 处理小部件位置或大小变化（来自 C# 端）
  void _onWidgetBoundsChanged(
      String widgetId, double x, double y, double width, double height) {
    // 如果正在初始化中，忽略来自 C# 的坐标反馈，防止自启动时因屏幕分辨率未就绪导致的坐标偏移被误保存
    if (_isInitializing) {
      debugPrint('[HomePage] 初始化期间忽略坐标反馈: $widgetId');
      return;
    }

    debugPrint('[HomePage] 小部件边界变化: $widgetId -> ($x, $y, $width, $height)');

    // 获取现有设置
    final oldSettings = _widgetSettings[widgetId];
    if (oldSettings == null) return;

    // 无论是否为自定义尺寸，内存中都记录最新的实际尺寸，以便布局计算准确
    final newSettings = WidgetSettings(
      opacity: oldSettings.opacity,
      x: x,
      y: y,
      width: width,
      height: height,
      skinIndex: oldSettings.skinIndex,
    );

    // 判断是否发生了实质性变化（针对保存到磁盘的逻辑）
    final bool hasMoved =
        (oldSettings.x - x).abs() > 1.0 || (oldSettings.y - y).abs() > 1.0;
    final bool hasResized = (oldSettings.width - width).abs() > 1.0 ||
        (oldSettings.height - height).abs() > 1.0;

    // 更新内存中的状态
    _widgetSettings[widgetId] = newSettings;

    if (hasMoved || (oldSettings.width > 0 && hasResized)) {
      // 如果是位置移动或者是自定义尺寸下的缩放，则保存到磁盘
      // 注意：这里保存时，如果是非自定义模式，我们依然要把 width/height 设为 0 以保持自动缩放属性
      _saveSettings(
          widgetId,
          WidgetSettings(
            opacity: newSettings.opacity,
            x: newSettings.x,
            y: newSettings.y,
            width: oldSettings.width > 0 ? newSettings.width : 0,
            height: oldSettings.height > 0 ? newSettings.height : 0,
            skinIndex: newSettings.skinIndex,
          ));
    }

    // 如果高度发生变化，更新同列下方部件的位置以维持 30px 间距
    if (hasResized) {
      _updateColumnLayout(widgetId, width, height);
    }
  }

  /// 当某个部件高度变化时，更新同列下方所有部件的位置
  Future<void> _updateColumnLayout(
      String changedWidgetId, double newWidth, double newHeight) async {
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();

    // 收集当前所有部件的高度
    final Map<String, double> currentHeights = {};
    for (final w in _allWidgets) {
      if (w.id == changedWidgetId) {
        currentHeights[w.id] = newHeight;
      } else {
        final s = _widgetSettings[w.id];
        if (s != null) {
          currentHeights[w.id] = s.height > 0
              ? s.height
              : WidgetDefaultPositions.getScaledSize(w.defaultSize, screenWidth)
                  .height;
        }
      }
    }

    // 找出受影响的列
    List<String>? targetColumn;
    if (WidgetDefaultPositions.column1.contains(changedWidgetId)) {
      targetColumn = WidgetDefaultPositions.column1;
    } else if (WidgetDefaultPositions.column2.contains(changedWidgetId)) {
      targetColumn = WidgetDefaultPositions.column2;
    } else if (WidgetDefaultPositions.column3.contains(changedWidgetId)) {
      targetColumn = WidgetDefaultPositions.column3;
    }

    if (targetColumn == null) return;

    // 找到当前部件在列中的索引
    final startIndex = targetColumn.indexOf(changedWidgetId);
    if (startIndex == -1 || startIndex == targetColumn.length - 1) return;

    // 更新该索引之后所有部件的位置
    for (int i = startIndex + 1; i < targetColumn.length; i++) {
      final id = targetColumn[i];
      final settings = _widgetSettings[id];
      if (settings == null) continue;

      // 计算新位置
      final newPos = WidgetDefaultPositions.getPositionForWidget(
        id,
        settings.width > 0
            ? settings.width
            : WidgetDefaultPositions.getScaledSize(
                    _allWidgets.firstWhere((w) => w.id == id).defaultSize,
                    screenWidth)
                .width,
        currentHeights,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );

      if ((settings.x - newPos.dx).abs() > 1.0 ||
          (settings.y - newPos.dy).abs() > 1.0) {
        final updatedSettings = WidgetSettings(
          opacity: settings.opacity,
          x: newPos.dx,
          y: newPos.dy,
          width: settings.width,
          height: settings.height,
          skinIndex: settings.skinIndex,
        );

        // 更新内存和磁盘
        _widgetSettings[id] = updatedSettings;
        await _saveSettings(id, updatedSettings);

        // 通知 C# 端移动窗口
        if (_useWidgetHost && _widgetHostActiveWidgets.contains(id)) {
          await WidgetContainerService.instance
              .moveWidget(id, newPos.dx, newPos.dy);
        } else if (!_useWidgetHost && _activeWindows[id] != null) {
          final size = updatedSettings.width > 0
              ? Size(updatedSettings.width, updatedSettings.height)
              : WidgetDefaultPositions.getScaledSize(
                  _allWidgets.firstWhere((w) => w.id == id).defaultSize,
                  screenWidth);
          await _activeWindows[id]!
              .setFrame(Offset(newPos.dx, newPos.dy) & size);
        }
      }
    }
  }

  /// 保存活动小部件状态到 SharedPreferences
  /// 排除 eye_care 小部件（使用独立的 EyeCareService）
  Future<void> _saveActiveWidgetIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String> activeIds;

      if (_useWidgetHost) {
        // widget_host 模式
        activeIds =
            _widgetHostActiveWidgets.where((id) => id != 'eye_care').toList();
      } else {
        // multi_window 模式
        activeIds = _activeWindows.entries
            .where((e) => e.value != null && e.key != 'eye_care')
            .map((e) => e.key)
            .toList();
      }

      await prefs.setString(_activeWidgetIdsKey, jsonEncode(activeIds));
    } catch (e) {
      // 静默处理保存错误
      debugPrint('保存活动小部件状态失败: $e');
    }
  }

  /// 从 SharedPreferences 加载活动小部件 ID 列表
  Future<List<String>> _loadActiveWidgetIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_activeWidgetIdsKey);
      if (jsonStr == null || jsonStr.isEmpty) {
        return [];
      }
      final List<dynamic> decoded = jsonDecode(jsonStr);
      return decoded.cast<String>();
    } catch (e) {
      // 数据损坏时返回空列表
      debugPrint('加载活动小部件状态失败: $e');
      return [];
    }
  }

  /// 恢复之前打开的小部件
  /// 在应用启动时调用，自动恢复上次打开的小部件
  /// 优化：
  /// 1. 检查崩溃恢复服务，连续崩溃时跳过部件恢复
  /// 2. 将音效可视化移到最后恢复，避免并发初始化导致崩溃
  /// 3. 增加更长的延迟，确保每个部件完全初始化
  /// 4. 增强错误处理，单个部件失败不影响其他部件
  /// 5. 使用 try-catch 包装整个恢复过程，防止异常传播到上层
  Future<void> _restoreActiveWidgets() async {
    debugPrint('[WidgetRestore] 开始恢复部件...');

    // 使用 try-catch 包装整个恢复过程，防止任何异常导致应用崩溃
    try {
      // 检查是否应该跳过部件恢复（连续崩溃保护）
      final crashRecovery = CrashRecoveryService.instance;
      if (crashRecovery.shouldSkipWidgetRestore) {
        debugPrint(
            '[WidgetRestore] 检测到连续崩溃 ${crashRecovery.crashCount} 次，跳过部件恢复');
        ErrorLogger.instance.warning(
          '检测到连续崩溃，跳过部件自动恢复以保护应用稳定性',
          context: 'HomePage._restoreActiveWidgets',
        );

        // 显示提示给用户
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('检测到应用不稳定，已跳过部件自动恢复。您可以手动启动部件。'),
                  duration: const Duration(seconds: 5),
                  action: SnackBarAction(
                    label: '清除崩溃记录',
                    onPressed: () async {
                      await crashRecovery.clearCrashState();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('崩溃记录已清除')),
                        );
                      }
                    },
                  ),
                ),
              );
            }
          });
        }
        return;
      }

      final activeIds = await _loadActiveWidgetIds();

      if (activeIds.isEmpty) {
        debugPrint('[WidgetRestore] 没有需要恢复的部件');
        return;
      }

      debugPrint('[WidgetRestore] 需要恢复的部件: $activeIds');

      // 将音效可视化移到列表末尾（避免并发初始化导致崩溃）
      final reorderedIds = <String>[];
      String? audioVisualizerId;

      for (final widgetId in activeIds) {
        if (widgetId == 'audio_visualizer') {
          audioVisualizerId = widgetId;
        } else {
          reorderedIds.add(widgetId);
        }
      }

      // 如果有音效可视化，添加到末尾
      if (audioVisualizerId != null) {
        reorderedIds.add(audioVisualizerId);
        debugPrint('[WidgetRestore] 音效可视化将最后恢复');
      }

      // 恢复部件前先等待一小段时间，确保主窗口完全初始化
      await Future.delayed(const Duration(milliseconds: 200));

      // 恢复部件（串行执行，每个部件之间有延迟）
      int restoredCount = 0;
      int failedCount = 0;

      for (final widgetId in reorderedIds) {
        // 检查 widget 是否还在挂载状态
        if (!mounted) {
          debugPrint('[WidgetRestore] Widget 已卸载，停止恢复');
          break;
        }

        // 跳过 eye_care（使用独立服务管理）
        if (widgetId == 'eye_care') continue;

        // 查找对应的小部件
        final widget = _allWidgets.where((w) => w.id == widgetId).firstOrNull;

        // 如果小部件不存在，跳过
        if (widget == null) {
          debugPrint('[WidgetRestore] 恢复小部件跳过: $widgetId (不存在)');
          continue;
        }

        // 如果小部件已打开，跳过
        final isAlreadyOpen = _useWidgetHost
            ? _widgetHostActiveWidgets.contains(widget.id)
            : _activeWindows[widget.id] != null;
        if (isAlreadyOpen) {
          debugPrint('[WidgetRestore] 恢复小部件跳过: $widgetId (已打开)');
          continue;
        }

        // 尝试恢复小部件
        try {
          debugPrint('[WidgetRestore] 正在恢复: $widgetId');

          // 如果是音效可视化，额外延迟800ms（确保其他部件完全初始化）
          if (widget.id == 'audio_visualizer') {
            debugPrint('[WidgetRestore] 恢复音效可视化前额外延迟800ms');
            await Future.delayed(const Duration(milliseconds: 800));

            // 再次检查挂载状态
            if (!mounted) {
              debugPrint('[WidgetRestore] Widget 已卸载，停止恢复');
              break;
            }
          }

          await _toggleWidget(widget);
          restoredCount++;
          debugPrint('[WidgetRestore] 恢复成功: $widgetId');

          // 添加延迟避免系统过载（增加到300ms）
          await Future.delayed(const Duration(milliseconds: 300));
        } catch (e, stack) {
          // 记录错误日志，继续恢复其他小部件
          failedCount++;
          debugPrint('[WidgetRestore] 恢复小部件失败: $widgetId');
          debugPrint('[WidgetRestore] 错误: $e');
          debugPrint('[WidgetRestore] 堆栈: $stack');

          ErrorLogger.instance.error(
            e,
            context: 'HomePage._restoreActiveWidgets($widgetId)',
            stack: stack,
          );
        }
      }

      debugPrint(
          '[WidgetRestore] 恢复完成: 成功 $restoredCount 个, 失败 $failedCount 个');

      // 应用位置锁定状态（如果已启用）
      if (_widgetsPositionLocked && restoredCount > 0) {
        debugPrint('[WidgetRestore] 应用位置锁定状态...');
        await WidgetContainerService.instance.setAllWidgetsPositionLocked(true);
      }

      // 记录恢复结果
      if (failedCount > 0) {
        ErrorLogger.instance.warning(
          '部件恢复完成，成功 $restoredCount 个，失败 $failedCount 个',
          context: 'HomePage._restoreActiveWidgets',
        );
      }
    } catch (e, stack) {
      // 最外层异常捕获，防止任何恢复过程中的异常导致应用崩溃
      debugPrint('[WidgetRestore] 恢复部件时发生严重错误: $e');
      debugPrint('[WidgetRestore] 堆栈: $stack');
      ErrorLogger.instance.critical(
        '部件恢复过程发生严重错误，应用将继续运行但部件可能未正确恢复',
        context: 'HomePage._restoreActiveWidgets',
        stack: stack,
      );
    }
  }

  // 启动窗口监控（仅 multi_window 模式）
  void _startWindowMonitoring() {
    if (_useWidgetHost) return; // widget_host 模式不需要监控
    _windowMonitorTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _checkWindowStatus();
    });
  }

  // 检查窗口状态（仅 multi_window 模式）
  Future<void> _checkWindowStatus() async {
    if (_useWidgetHost) return; // widget_host 模式不需要检查
    for (final entry in _activeWindows.entries.toList()) {
      if (entry.value != null) {
        try {
          await entry.value!.setTitle(entry.value!.windowId.toString());
        } catch (e) {
          if (mounted) {
            setState(() {
              _activeWindows[entry.key] = null;
            });
          }
        }
      }
    }
  }

  /// 一键启动指定的4个部件
  Future<void> _launchFourWidgets() async {
    // 定义要启动的4个部件ID
    final targetWidgetIds = ['clock', 'system_monitor', 'countdown', 'weather'];

    for (final widgetId in targetWidgetIds) {
      // 查找对应的部件
      final widget = _allWidgets.firstWhere(
        (w) => w.id == widgetId,
        orElse: () => _allWidgets.first,
      );

      // 如果部件未启动，则启动它
      final isNotRunning = _useWidgetHost
          ? !_widgetHostActiveWidgets.contains(widget.id)
          : _activeWindows[widget.id] == null;
      if (isNotRunning) {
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
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// 切换小部件置顶状态（全局）
  Future<void> _toggleWidgetsAlwaysOnTop() async {
    final newState = !_widgetsAlwaysOnTop;

    setState(() {
      _widgetsAlwaysOnTop = newState;
    });

    debugPrint(
        '[HomePage] 切换置顶状态: $newState, 当前活动小部件: $_widgetHostActiveWidgets');

    // 更新所有活动小部件的置顶状态
    if (_useWidgetHost) {
      for (final widgetId in _widgetHostActiveWidgets) {
        // 跳过护眼模式
        if (widgetId == 'eye_care') continue;
        debugPrint('[HomePage] 设置小部件 $widgetId 置顶状态: $newState');
        await WidgetContainerService.instance
            .setWidgetAlwaysOnTop(widgetId, newState);
      }
    }

    // 保存置顶状态到 SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('widgets_always_on_top', newState);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newState ? '小部件已设为置顶显示' : '小部件已取消置顶'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// 切换小部件位置锁定状态（全局）
  Future<void> _toggleWidgetsPositionLocked() async {
    final newState = !_widgetsPositionLocked;

    setState(() {
      _widgetsPositionLocked = newState;
    });

    // 更新所有活动小部件的锁定状态
    if (_useWidgetHost) {
      await WidgetContainerService.instance
          .setAllWidgetsPositionLocked(newState);
    }

    // 保存锁定状态到 SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('widgets_position_locked', newState);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newState ? '小部件位置已锁定' : '小部件位置已解锁'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// 显示部件初始化对话框
  /// 允许用户选择要初始化的部件，重置其大小、位置和样式
  void _showWidgetInitDialog() {
    // 可选择初始化的部件列表
    final selectableWidgets =
        _allWidgets.where((w) => w.id != 'eye_care').toList();
    final selectedWidgets = <String>{};

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.settings_backup_restore,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Text('部件初始化'),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '选择要初始化的部件，将重置其大小、位置和样式为默认值：',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                // 全选/取消全选
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        setDialogState(() {
                          if (selectedWidgets.length ==
                              selectableWidgets.length) {
                            selectedWidgets.clear();
                          } else {
                            selectedWidgets
                                .addAll(selectableWidgets.map((w) => w.id));
                          }
                        });
                      },
                      icon: Icon(
                        selectedWidgets.length == selectableWidgets.length
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                      ),
                      label: Text(
                        selectedWidgets.length == selectableWidgets.length
                            ? '取消全选'
                            : '全选',
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '已选择 ${selectedWidgets.length} 个',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const Divider(),
                // 部件列表
                SizedBox(
                  height: 300,
                  child: ListView.builder(
                    itemCount: selectableWidgets.length,
                    itemBuilder: (context, index) {
                      final widget = selectableWidgets[index];
                      final isSelected = selectedWidgets.contains(widget.id);
                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: (value) {
                          setDialogState(() {
                            if (value == true) {
                              selectedWidgets.add(widget.id);
                            } else {
                              selectedWidgets.remove(widget.id);
                            }
                          });
                        },
                        title: Row(
                          children: [
                            Icon(widget.icon, color: widget.color, size: 20),
                            const SizedBox(width: 8),
                            Text(widget.name),
                          ],
                        ),
                        subtitle: Text(
                          '默认尺寸: ${widget.defaultSize.width.toInt()}x${widget.defaultSize.height.toInt()}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        dense: true,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton.icon(
              onPressed: selectedWidgets.isEmpty
                  ? null
                  : () {
                      Navigator.pop(context);
                      _initializeWidgets(selectedWidgets.toList());
                    },
              icon: const Icon(Icons.check),
              label: const Text('初始化'),
            ),
          ],
        ),
      ),
    );
  }

  /// 初始化选中的部件
  /// 关闭已打开的部件，重置设置
  Future<void> _initializeWidgets(List<String> widgetIds) async {
    // 获取屏幕尺寸
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();

    // 先关闭所有选中的已打开部件
    for (final widgetId in widgetIds) {
      if (_useWidgetHost) {
        // widget_host 模式
        if (_widgetHostActiveWidgets.contains(widgetId)) {
          await WidgetContainerService.instance.removeWidget(widgetId);
          _widgetHostActiveWidgets.remove(widgetId);
        }
      } else {
        // multi_window 模式
        if (_activeWindows[widgetId] != null) {
          try {
            await _activeWindows[widgetId]!.close();
          } catch (_) {}
          _activeWindows[widgetId] = null;
        }
      }
    }

    // 收集所有小部件的当前实时高度，用于计算位置
    final Map<String, double> currentHeights = {};
    for (final w in _allWidgets) {
      final s = _widgetSettings[w.id];
      if (s != null) {
        // 优先使用保存的高度，如果没有（为0）则根据当前屏幕宽度计算默认缩放高度
        if (s.height > 0) {
          currentHeights[w.id] = s.height;
        } else {
          currentHeights[w.id] =
              WidgetDefaultPositions.getScaledSize(w.defaultSize, screenWidth)
                  .height;
        }
      }
    }

    // 重置设置并保存
    final prefs = await SharedPreferences.getInstance();
    for (final widgetId in widgetIds) {
      final widget = _allWidgets.firstWhere((w) => w.id == widgetId);

      // 计算默认位置（传入当前收集到的高度，确保垂直间距正确）
      final defaultPos = WidgetDefaultPositions.getPositionForWidget(
        widgetId,
        WidgetDefaultPositions.getScaledSize(widget.defaultSize, screenWidth)
            .width,
        currentHeights,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );

      // 创建默认设置
      final defaultSettings = WidgetSettings(
        opacity: 0.9,
        x: defaultPos.dx,
        y: defaultPos.dy,
        width: 0, // 0 表示使用基准默认尺寸进行缩放
        height: 0, // 0 表示使用基准默认尺寸进行缩放
        skinIndex: 1,
      );

      // 保存设置
      await prefs.setString(
        'widget_${widgetId}_settings',
        jsonEncode(defaultSettings.toJson()),
      );
      _widgetSettings[widgetId] = defaultSettings;

      // 重置时钟样式
      if (widgetId == 'clock') {
        await prefs.setInt('clock_style', 0);
      }
      // 重置天气样式
      if (widgetId == 'weather') {
        await prefs.setInt('weather_style', 0);
      }
    }

    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已初始化 ${widgetIds.length} 个部件的设置'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // 切换小部件开关
  Future<void> _toggleWidget(DesktopWidget widget) async {
    // 护眼模式使用特殊处理（通过 C# 程序）
    if (widget.id == 'eye_care') {
      await _toggleEyeCare();
      return;
    }

    // 使用 widget_host 模式（更稳定）
    if (_useWidgetHost) {
      await _toggleWidgetViaWidgetHost(widget);
      return;
    }

    // 使用 multi_window 模式（原有方式）
    await _toggleWidgetViaMultiWindow(widget);
  }

  // 通过 widget_host 切换小部件（新架构，更稳定）
  Future<void> _toggleWidgetViaWidgetHost(DesktopWidget widget) async {
    final service = WidgetContainerService.instance;

    // 确保 widget_host 已启动
    if (!service.isConnected) {
      final started = await service.start();
      if (!started) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无法启动小部件容器，请检查 WidgetContainer.exe')),
          );
        }
        return;
      }
    }

    if (_widgetHostActiveWidgets.contains(widget.id)) {
      // 关闭小部件
      debugPrint('[HomePage] 关闭小部件: ${widget.id}');
      debugPrint('[HomePage] 当前活动小部件: $_widgetHostActiveWidgets');
      final success = await service.removeWidget(widget.id);
      debugPrint('[HomePage] 关闭命令发送结果: $success');
      setState(() {
        _widgetHostActiveWidgets.remove(widget.id);
      });
      await _saveActiveWidgetIds();
    } else {
      // 打开小部件
      WidgetSettings settings;
      if (_widgetSettings[widget.id] != null) {
        settings = _widgetSettings[widget.id]!;
      } else {
        final screenWidth = await _getScreenWidth();
        final screenHeight = await _getScreenHeight();
        final defaultPos = WidgetDefaultPositions.getDefaultPosition(
          widget.id,
          screenWidth: screenWidth,
          screenHeight: screenHeight,
        );
        settings = WidgetSettings(x: defaultPos.dx, y: defaultPos.dy);
      }

      // 获取屏幕尺寸用于默认尺寸缩放计算
      final screenWidth = await _getScreenWidth();
      final scaledDefaultSize =
          WidgetDefaultPositions.getScaledSize(widget.defaultSize, screenWidth);

      // 计算最终显示的宽度和高度
      final double finalWidth =
          settings.width > 0 ? settings.width : scaledDefaultSize.width;
      final double finalHeight =
          settings.height > 0 ? settings.height : scaledDefaultSize.height;

      debugPrint(
          '[HomePage] 打开小部件: ${widget.id}, 位置: (${settings.x}, ${settings.y}), 尺寸: ($finalWidth, $finalHeight)');

      // 映射小部件类型（C# 容器使用的类型名）
      String widgetType;
      switch (widget.id) {
        case 'clock':
          widgetType = 'clock';
          break;
        case 'system_monitor':
          widgetType = 'system_monitor';
          break;
        case 'audio_visualizer':
          widgetType = 'audio_visualizer';
          break;
        case 'sticky_note':
          widgetType = 'sticky_note';
          break;
        case 'countdown':
          widgetType = 'countdown';
          break;
        case 'weather':
          widgetType = 'weather';
          break;
        case 'translate':
          widgetType = 'translate';
          break;
        case 'quick_launcher_new':
          widgetType = 'quick_launcher';
          break;
        case 'desktop_manager':
          widgetType = 'desktop_manager';
          break;
        default:
          widgetType = widget.id;
      }

      // 构建配置参数
      final configMap = <String, dynamic>{'skinIndex': settings.skinIndex};

      // 时钟部件：添加时钟样式配置
      if (widget.id == 'clock') {
        final prefs = await SharedPreferences.getInstance();
        final clockStyle = prefs.getInt('clock_style') ?? 0;
        configMap['clockStyle'] = clockStyle;
      }

      // 系统监控部件：添加监控样式配置
      if (widget.id == 'system_monitor') {
        final prefs = await SharedPreferences.getInstance();
        final monitorStyle = prefs.getInt('system_monitor_style') ?? 0;
        configMap['style'] = monitorStyle;
        debugPrint('[HomePage] 系统监控样式配置: $monitorStyle');
      }

      // 倒计时部件：添加倒计时列表
      if (widget.id == 'countdown') {
        final prefs = await SharedPreferences.getInstance();
        final jsonStr = prefs.getString('countdown_items');
        if (jsonStr != null && jsonStr.isNotEmpty) {
          try {
            final countdowns = jsonDecode(jsonStr) as List<dynamic>;
            configMap['countdownItems'] = countdowns;
            debugPrint('[HomePage] 倒计时数据: ${countdowns.length} 个项目');
          } catch (e) {
            debugPrint('[HomePage] 解析倒计时数据失败: $e');
          }
        }
      }

      debugPrint('[HomePage] 发送配置到 C# 端: $configMap');

      await service.addWidget(
        type: widgetType,
        id: widget.id,
        x: settings.x,
        y: settings.y,
        width: finalWidth,
        height: finalHeight,
        opacity: settings.opacity,
        alwaysOnTop: _widgetsAlwaysOnTop, // 使用全局置顶状态
        config: configMap,
      );

      setState(() {
        _widgetHostActiveWidgets.add(widget.id);
      });
      await _saveActiveWidgetIds();

      // 应用位置锁定状态（如果已启用）
      if (_widgetsPositionLocked) {
        await WidgetContainerService.instance
            .setWidgetPositionLocked(widget.id, true);
        debugPrint('[HomePage] 已应用位置锁定: ${widget.id}');
      }
    }
  }

  // 通过 multi_window 切换小部件（原有方式）
  Future<void> _toggleWidgetViaMultiWindow(DesktopWidget widget) async {
    if (_activeWindows[widget.id] != null) {
      // 关闭小部件
      try {
        await _activeWindows[widget.id]!.close();
      } catch (_) {}
      setState(() {
        _activeWindows[widget.id] = null;
      });
      // 保存活动小部件状态
      await _saveActiveWidgetIds();
    } else {
      // 打开小部件
      try {
        // 获取设置，如果没有则使用默认位置
        WidgetSettings settings;
        if (_widgetSettings[widget.id] != null) {
          settings = _widgetSettings[widget.id]!;
        } else {
          final defaultPos =
              WidgetDefaultPositions.getDefaultPosition(widget.id);
          settings = WidgetSettings(x: defaultPos.dx, y: defaultPos.dy);
        }

        final window = await DesktopMultiWindow.createWindow(jsonEncode({
          'widgetId': widget.id,
          'widgetName': widget.name,
          'opacity': settings.opacity,
          'skinIndex': settings.skinIndex, // 传递皮肤设置
        }));

        // 如果是全屏部件，使用全屏尺寸
        if (widget.isFullScreen) {
          final screenWidth = await _getScreenWidth();
          final screenHeight = await _getScreenHeight();
          await window
              .setFrame(const Offset(0, 0) & Size(screenWidth, screenHeight));
        } else {
          // 使用自定义尺寸（如果有）或默认尺寸
          final size = (settings.width > 0 && settings.height > 0)
              ? Size(settings.width, settings.height)
              : widget.defaultSize;
          await window.setFrame(Offset(settings.x, settings.y) & size);
        }

        await window.setTitle(widget.name);
        window.show();

        setState(() {
          _activeWindows[widget.id] = window;
        });
        // 保存活动小部件状态
        await _saveActiveWidgetIds();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('无法创建小部件窗口: $e')),
          );
        }
      }
    }
  }

  // 切换护眼模式
  Future<void> _toggleEyeCare() async {
    try {
      if (_eyeCareService.isRunning) {
        await _eyeCareService.stop();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('护眼模式已关闭'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      } else {
        await _eyeCareService.start();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('护眼模式已开启'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      }
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('护眼模式启动失败: $e')),
        );
      }
    }
  }

  // 显示设置对话框
  void _showSettingsDialog(DesktopWidget widget) async {
    // 护眼模式使用专用设置对话框
    if (widget.id == 'eye_care') {
      _showEyeCareSettingsDialog(widget);
      return;
    }

    // 倒计时使用专用设置对话框
    if (widget.id == 'countdown') {
      _showCountdownSettingsDialog(widget);
      return;
    }

    final settings = _widgetSettings[widget.id] ?? WidgetSettings();
    double opacity = settings.opacity;
    double x = settings.x;
    double y = settings.y;
    int skinIndex = settings.skinIndex;
    final bool isDesktopManager = widget.id == 'desktop_manager';

    // 获取实际屏幕尺寸
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();
    final maxX = screenWidth;
    final maxY = screenHeight;

    // 计算缩放后的默认尺寸
    final scaledDefaultSize =
        WidgetDefaultPositions.getScaledSize(widget.defaultSize, screenWidth);

    // 是否开启自定义尺寸：如果 settings.width > 0 则视为开启了自定义
    bool useCustomSize = settings.width > 0;

    double width =
        settings.width > 0 ? settings.width : scaledDefaultSize.width;
    double height =
        settings.height > 0 ? settings.height : scaledDefaultSize.height;

    if (isDesktopManager) {
      x = WidgetDefaultPositions.getDesktopManagerPosition(
        width,
        height,
        screenWidth: maxX,
        screenHeight: maxY,
      ).dx;
    }

    x = x.clamp(0.0, maxX);
    y = y.clamp(0.0, maxY);

    // 时钟样式（从 SharedPreferences 加载）
    int clockStyleIndex = 0;
    if (widget.id == 'clock') {
      final prefs = await SharedPreferences.getInstance();
      clockStyleIndex = prefs.getInt('clock_style') ?? 0;
    }

    // 时钟样式列表
    final clockStyleNames = [
      '毛玻璃',
      '模拟时钟',
      '翻页时钟',
      '极简时钟',
      '世界时钟',
      '艺术时钟',
      '日历时钟'
    ];
    final clockStyleIcons = [
      Icons.blur_on,
      Icons.watch,
      Icons.flip,
      Icons.remove_circle_outline,
      Icons.public,
      Icons.palette,
      Icons.calendar_today,
    ];

    // 天气样式列表
    final weatherStyleNames = ['极简卡片', '仪表盘', '动态背景'];
    final weatherStyleIcons = [
      Icons.crop_square,
      Icons.speed,
      Icons.image,
    ];

    // 天气样式（从 SharedPreferences 加载）
    int weatherStyleIndex = 0;
    if (widget.id == 'weather') {
      final prefs = await SharedPreferences.getInstance();
      weatherStyleIndex = prefs.getInt('weather_style') ?? 0;
    }

    // 系统监控样式列表
    final monitorStyleNames = ['毛玻璃', '科技风格', '渐变卡片'];
    final monitorStyleIcons = [
      Icons.blur_on,
      Icons.memory,
      Icons.gradient,
    ];

    // 系统监控样式（从 SharedPreferences 加载）
    int monitorStyleIndex = 0;
    if (widget.id == 'system_monitor') {
      final prefs = await SharedPreferences.getInstance();
      monitorStyleIndex = prefs.getInt('system_monitor_style') ?? 0;
    }

    // 音效可视化皮肤列表
    final skinNames = ['霓虹彩虹', '粉紫简约', '海洋蓝绿', '火焰红橙', '单色极简', '蓝色柱状', '红色柱状'];
    final skinColors = [
      [Colors.cyan, Colors.purple, Colors.pink],
      [
        const Color(0xFF8B4789),
        const Color(0xFFD4A5C9),
        const Color(0xFFE91E8C)
      ],
      [Colors.cyan, Colors.blue, Colors.teal],
      [Colors.red, Colors.orange, Colors.yellow],
      [Colors.grey.shade400, Colors.grey.shade600, Colors.grey.shade800],
      [
        const Color(0xFF2196F3),
        const Color(0xFF2196F3),
        const Color(0xFF2196F3)
      ], // 蓝色柱状
      [
        const Color(0xFFF44336),
        const Color(0xFFF44336),
        const Color(0xFFF44336)
      ], // 红色柱状
    ];

    if (!mounted) return;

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
            width: 350,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 时钟样式选择（仅时钟小部件显示）
                  if (widget.id == 'clock') ...[
                    const Text('时钟样式:',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(clockStyleNames.length, (i) {
                        final isSelected = clockStyleIndex == i;
                        return InkWell(
                          onTap: () =>
                              setDialogState(() => clockStyleIndex = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 72,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? widget.color.withOpacity(0.15)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? widget.color
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(clockStyleIcons[i],
                                    color:
                                        isSelected ? widget.color : Colors.grey,
                                    size: 20),
                                const SizedBox(height: 4),
                                Text(
                                  clockStyleNames[i],
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isSelected
                                        ? widget.color
                                        : Colors.grey.shade700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                  ],
                  // 天气样式选择（仅天气小部件显示）
                  if (widget.id == 'weather') ...[
                    const Text('天气样式:',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(weatherStyleNames.length, (i) {
                        final isSelected = weatherStyleIndex == i;
                        return InkWell(
                          onTap: () =>
                              setDialogState(() => weatherStyleIndex = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 72,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? widget.color.withOpacity(0.15)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? widget.color
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(weatherStyleIcons[i],
                                    color:
                                        isSelected ? widget.color : Colors.grey,
                                    size: 20),
                                const SizedBox(height: 4),
                                Text(
                                  weatherStyleNames[i],
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isSelected
                                        ? widget.color
                                        : Colors.grey.shade700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                  ],
                  // 系统监控样式选择（仅系统监控小部件显示）
                  if (widget.id == 'system_monitor') ...[
                    const Text('监控样式:',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(monitorStyleNames.length, (i) {
                        final isSelected = monitorStyleIndex == i;
                        return InkWell(
                          onTap: () =>
                              setDialogState(() => monitorStyleIndex = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 72,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? widget.color.withOpacity(0.15)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? widget.color
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(monitorStyleIcons[i],
                                    color:
                                        isSelected ? widget.color : Colors.grey,
                                    size: 20),
                                const SizedBox(height: 4),
                                Text(
                                  monitorStyleNames[i],
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isSelected
                                        ? widget.color
                                        : Colors.grey.shade700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                  ],
                  Text('透明度: ${(opacity * 100).toInt()}%'),
                  Slider(
                    value: opacity,
                    min: 0.3,
                    max: 1.0,
                    divisions: 14,
                    onChanged: (v) => setDialogState(() => opacity = v),
                  ),
                  // 位置 X 和 Y 仅在未锁定时显示
                  if (!_widgetsPositionLocked) ...[
                    const SizedBox(height: 16),
                    if (isDesktopManager) ...[
                      const Text('水平位置：固定居中'),
                    ] else ...[
                      Text('位置 X: ${x.toInt()} (屏幕宽度: ${maxX.toInt()})'),
                      Slider(
                        value: x,
                        min: 0,
                        max: maxX,
                        onChanged: (v) => setDialogState(() => x = v),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text('位置 Y: ${y.toInt()} (屏幕高度: ${maxY.toInt()})'),
                    Slider(
                      value: y,
                      min: 0,
                      max: maxY,
                      onChanged: (v) => setDialogState(() => y = v),
                    ),
                  ],
                  // 尺寸设置开关（护眼模式除外）
                  if (widget.id != 'eye_care') ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    // 启用自定义尺寸（禁用状态，永久关闭）
                    ListTile(
                      title: const Text('启用自定义尺寸',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: const Text('当前已按屏幕比例自动缩放 (推荐)'),
                      trailing: Switch(
                        value: false,
                        onChanged: null, // 禁用交互
                      ),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                  // 音效可视化专属设置：皮肤选择
                  if (widget.id == 'audio_visualizer') ...[
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                    const Text('选择皮肤风格:',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(skinNames.length, (i) {
                        final isSelected = skinIndex == i;
                        return InkWell(
                          onTap: () => setDialogState(() => skinIndex = i),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected
                                    ? widget.color
                                    : Colors.grey.shade300,
                                width: isSelected ? 2 : 1,
                              ),
                              color: isSelected
                                  ? widget.color.withOpacity(0.1)
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 颜色预览
                                Container(
                                  width: 36,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    gradient: LinearGradient(
                                      colors: skinColors[i],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  skinNames[i],
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected ? widget.color : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                // 确定最终要保存的尺寸：0 表示跟随默认缩放
                final double saveWidth = useCustomSize ? width : 0.0;
                final double saveHeight = useCustomSize ? height : 0.0;

                // 确定显示的实际尺寸
                final displayWidth =
                    useCustomSize ? width : scaledDefaultSize.width;
                final displayHeight =
                    useCustomSize ? height : scaledDefaultSize.height;

                // 收集所有小部件的实时显示高度（用于重新计算位置）
                final widgetHeights = <String, double>{};
                for (final w in _allWidgets) {
                  if (w.id == widget.id) {
                    widgetHeights[w.id] = displayHeight;
                  } else {
                    final ws = _widgetSettings[w.id];
                    if (ws != null && ws.width > 0) {
                      widgetHeights[w.id] = ws.height;
                    } else {
                      widgetHeights[w.id] =
                          WidgetDefaultPositions.getScaledSize(
                                  w.defaultSize, maxX)
                              .height;
                    }
                  }
                }

                // 重新计算当前小部件的位置
                double adjustedX, adjustedY;
                if (widget.id == 'quick_launcher_new') {
                  final pos = WidgetDefaultPositions.getQuickLauncherPosition(
                    displayWidth,
                    displayHeight,
                    screenWidth: maxX,
                    screenHeight: maxY,
                  );
                  adjustedX = pos.dx;
                  adjustedY = pos.dy;
                } else if (widget.id == 'audio_visualizer') {
                  final pos = WidgetDefaultPositions.getAudioVisualizerPosition(
                    displayWidth,
                    displayHeight,
                    screenWidth: maxX,
                    screenHeight: maxY,
                  );
                  adjustedX = pos.dx;
                  adjustedY = pos.dy;
                } else if (widget.id == 'desktop_manager') {
                  final pos = WidgetDefaultPositions.getDesktopManagerPosition(
                    displayWidth,
                    displayHeight,
                    screenWidth: maxX,
                    screenHeight: maxY,
                  );
                  adjustedX = pos.dx;
                  adjustedY = y.clamp(0.0, maxY);
                } else {
                  final pos = WidgetDefaultPositions.getPositionForWidget(
                    widget.id,
                    displayWidth,
                    widgetHeights,
                    screenWidth: maxX,
                    screenHeight: maxY,
                  );
                  adjustedX = pos.dx;
                  adjustedY = pos.dy;
                }

                final newSettings = WidgetSettings(
                  opacity: opacity,
                  x: adjustedX,
                  y: adjustedY,
                  width: saveWidth,
                  height: saveHeight,
                  skinIndex: skinIndex,
                );
                _saveSettings(widget.id, newSettings);

                // 保存样式索引
                final prefs = await SharedPreferences.getInstance();
                if (widget.id == 'clock')
                  await prefs.setInt('clock_style', clockStyleIndex);
                if (widget.id == 'weather')
                  await prefs.setInt('weather_style', weatherStyleIndex);
                if (widget.id == 'system_monitor')
                  await prefs.setInt('system_monitor_style', monitorStyleIndex);

                Navigator.pop(context);

                // 更新窗口位置和大小
                if (_useWidgetHost) {
                  if (_widgetHostActiveWidgets.contains(widget.id)) {
                    await WidgetContainerService.instance
                        .moveWidget(widget.id, adjustedX, adjustedY);
                    await WidgetContainerService.instance
                        .resizeWidget(widget.id, displayWidth, displayHeight);

                    final configMap = <String, dynamic>{};
                    if (widget.id == 'clock')
                      configMap['clockStyle'] = clockStyleIndex;
                    if (widget.id == 'system_monitor')
                      configMap['style'] = monitorStyleIndex;

                    await WidgetContainerService.instance.updateWidget(
                      widget.id,
                      opacity: opacity,
                      config: configMap.isNotEmpty ? configMap : null,
                    );
                  }
                } else {
                  if (_activeWindows[widget.id] != null) {
                    _activeWindows[widget.id]!.setFrame(
                      Offset(adjustedX, adjustedY) &
                          Size(displayWidth, displayHeight),
                    );
                  }
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  // 尺寸预设按钮
  Widget _buildSizePresetButton(
      String label,
      double w,
      double h,
      double currentW,
      double currentH,
      void Function(double, double) onTap,
      Color color) {
    final isSelected = (currentW - w).abs() < 5 && (currentH - h).abs() < 5;
    return InkWell(
      onTap: () => onTap(w, h),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          color: isSelected ? color.withOpacity(0.1) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? color : null,
                fontSize: 12,
              ),
            ),
            Text(
              '${w.toInt()}×${h.toInt()}',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 护眼模式专用设置对话框
  void _showEyeCareSettingsDialog(DesktopWidget widget) {
    final eyeCareSettings = _eyeCareService.settings;
    double opacity = eyeCareSettings.opacity;
    String colorPreset = eyeCareSettings.colorPreset;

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
            width: 350,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 不透明度设置
                Text('滤镜强度: ${(opacity * 100).toInt()}%'),
                Slider(
                  value: opacity,
                  min: 0.1,
                  max: 0.5,
                  divisions: 8,
                  onChanged: (v) => setDialogState(() => opacity = v),
                ),
                const SizedBox(height: 8),
                Text(
                  '提示: 强度越高，护眼效果越明显',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),

                // 颜色预设选择（按分类显示）
                const Text('选择色调:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                ...EyeCareSettings.colorPresetCategories.entries
                    .map((category) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.key,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: category.value.map((presetKey) {
                          final isSelected = colorPreset == presetKey;
                          final rgb =
                              EyeCareSettings.colorPresetRgb[presetKey]!;
                          final color =
                              Color.fromRGBO(rgb[0], rgb[1], rgb[2], 1);
                          final name =
                              EyeCareSettings.colorPresetNames[presetKey]!;

                          return InkWell(
                            onTap: () =>
                                setDialogState(() => colorPreset = presetKey),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? widget.color
                                      : Colors.grey.shade300,
                                  width: isSelected ? 2 : 1,
                                ),
                                color: isSelected
                                    ? widget.color.withOpacity(0.1)
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: color,
                                      border: Border.all(
                                          color: Colors.grey.shade400,
                                          width: 0.5),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isSelected ? widget.color : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ],
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                // 保存设置
                await _eyeCareService.updateSettings(
                  opacity: opacity,
                  colorPreset: colorPreset,
                );
                Navigator.pop(context);

                // 如果护眼模式正在运行，显示提示
                if (_eyeCareService.isRunning) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('设置已更新'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  }
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  // 倒计时专用设置对话框
  void _showCountdownSettingsDialog(DesktopWidget widget) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = _widgetSettings[widget.id] ?? WidgetSettings();

    // 加载倒计时列表
    List<Map<String, dynamic>> countdowns = [];
    final jsonStr = prefs.getString('countdown_items');
    if (jsonStr != null) {
      try {
        final List<dynamic> jsonList = jsonDecode(jsonStr);
        countdowns = jsonList.map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (_) {}
    }

    // 获取实际屏幕尺寸
    final screenWidth = await _getScreenWidth();
    final screenHeight = await _getScreenHeight();
    final maxX = screenWidth;
    final maxY = screenHeight;

    // 计算缩放后的默认尺寸
    final scaledDefaultSize =
        WidgetDefaultPositions.getScaledSize(widget.defaultSize, screenWidth);

    // 是否开启自定义尺寸：如果 settings.width > 0 则视为开启了自定义
    bool useCustomSize = settings.width > 0;

    double width =
        settings.width > 0 ? settings.width : scaledDefaultSize.width;
    double height =
        settings.height > 0 ? settings.height : scaledDefaultSize.height;

    double x = settings.x;
    double y = settings.y;
    double opacity = settings.opacity;

    if (!mounted) return;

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
            width: 400,
            height: 550, // 稍微增加高度
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 倒计时列表
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('倒计时列表:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      if (countdowns.length < 5)
                        TextButton.icon(
                          onPressed: () => _showAddCountdownDialog(
                              context, countdowns, (newList) {
                            setDialogState(() => countdowns = newList);
                          }),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('添加'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (countdowns.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Text(
                          '暂无倒计时，点击上方"添加"按钮创建',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ...countdowns.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      final targetDate = DateTime.parse(item['targetDate']);
                      final remaining = targetDate.difference(DateTime.now());
                      final isExpired = remaining.isNegative;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isExpired
                              ? Colors.grey.shade200
                              : widget.color.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isExpired
                                ? Colors.grey
                                : widget.color.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['name'],
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isExpired ? Colors.grey : null,
                                      decoration: isExpired
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isExpired
                                          ? Colors.grey
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                  if (!isExpired)
                                    Text(
                                      '还剩 ${remaining.inDays} 天',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: widget.color,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              color: Colors.red.shade400,
                              onPressed: () {
                                setDialogState(() {
                                  countdowns.removeAt(index);
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }),

                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),

                  // 透明度设置
                  Text('透明度: ${(opacity * 100).toInt()}%'),
                  Slider(
                    value: opacity,
                    min: 0.3,
                    max: 1.0,
                    divisions: 14,
                    onChanged: (v) => setDialogState(() => opacity = v),
                  ),

                  // 位置 X 和 Y 仅在未锁定时显示
                  if (!_widgetsPositionLocked) ...[
                    const SizedBox(height: 16),

                    // 位置 X
                    Text('位置 X: ${x.toInt()} (屏幕宽度: ${maxX.toInt()})'),
                    Slider(
                      value: x,
                      min: 0,
                      max: maxX,
                      onChanged: (v) => setDialogState(() => x = v),
                    ),
                    const SizedBox(height: 8),

                    // 位置 Y
                    Text('位置 Y: ${y.toInt()} (屏幕高度: ${maxY.toInt()})'),
                    Slider(
                      value: y,
                      min: 0,
                      max: maxY,
                      onChanged: (v) => setDialogState(() => y = v),
                    ),
                  ],

                  const SizedBox(height: 16),
                  const Divider(),

                  // 尺寸设置开关（禁用状态，永久关闭）
                  ListTile(
                    title: const Text('启用自定义尺寸',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('当前已按屏幕比例自动缩放 (推荐)'),
                    trailing: Switch(
                      value: false,
                      onChanged: null, // 禁用交互
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                // 保存倒计时列表
                await prefs.setString(
                    'countdown_items', jsonEncode(countdowns));

                // 确定最终要保存的尺寸：0 表示跟随默认缩放
                final double saveWidth = useCustomSize ? width : 0.0;
                final double saveHeight = useCustomSize ? height : 0.0;

                // 确定显示的实际尺寸
                final displayWidth =
                    useCustomSize ? width : scaledDefaultSize.width;
                final displayHeight =
                    useCustomSize ? height : scaledDefaultSize.height;

                // 保存设置（使用用户设置的位置和透明度）
                final newSettings = WidgetSettings(
                  opacity: opacity,
                  x: x,
                  y: y,
                  width: saveWidth,
                  height: saveHeight,
                  skinIndex: settings.skinIndex,
                );
                _saveSettings(widget.id, newSettings);

                Navigator.pop(context);

                // 更新窗口
                if (_useWidgetHost) {
                  // widget_host 模式 - 通知 C# 端更新配置
                  if (_widgetHostActiveWidgets.contains(widget.id)) {
                    await WidgetContainerService.instance
                        .moveWidget(widget.id, x, y);
                    await WidgetContainerService.instance
                        .resizeWidget(widget.id, displayWidth, displayHeight);
                    // 发送倒计时数据给 C# 端
                    await WidgetContainerService.instance.updateWidget(
                      widget.id,
                      opacity: opacity,
                      config: {
                        'countdownItems': countdowns,
                      },
                    );
                  }
                } else {
                  // multi_window 模式
                  if (_activeWindows[widget.id] != null) {
                    _activeWindows[widget.id]!.setFrame(
                      Offset(x, y) & Size(displayWidth, displayHeight),
                    );
                  }
                }

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('倒计时设置已保存'),
                      duration: Duration(seconds: 1),
                    ),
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

  // 添加倒计时对话框
  void _showAddCountdownDialog(
      BuildContext parentContext,
      List<Map<String, dynamic>> countdowns,
      Function(List<Map<String, dynamic>>) onUpdate) {
    final nameController = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 30));

    showDialog(
      context: parentContext,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('添加倒计时'),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: '事件名称',
                    hintText: '例如：生日、考试、纪念日',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: 20,
                ),
                const SizedBox(height: 16),
                const Text('目标日期:'),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 16),
                        ),
                        const Icon(Icons.calendar_today),
                      ],
                    ),
                  ),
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
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('请输入事件名称')),
                  );
                  return;
                }

                final newItem = {
                  'id': DateTime.now().millisecondsSinceEpoch.toString(),
                  'name': nameController.text.trim(),
                  'targetDate': selectedDate.toIso8601String(),
                  'color': Colors.indigo.value,
                };

                countdowns.add(newItem);
                // 按日期排序
                countdowns.sort((a, b) => DateTime.parse(a['targetDate'])
                    .compareTo(DateTime.parse(b['targetDate'])));

                onUpdate(countdowns);
                Navigator.pop(context);
              },
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
  }

  // 搜索过滤逻辑（全局搜索）
  void _onSearchChanged(String query) {
    setState(() {
      if (query.isEmpty) {
        // 清空搜索，显示首页内容
        _filteredWidgets = _allWidgets;
        _filteredTools = _allTools;
      } else {
        // 全局搜索：过滤小部件
        final lowerQuery = query.toLowerCase();
        _filteredWidgets = _allWidgets
            .where((w) =>
                w.name.toLowerCase().contains(lowerQuery) ||
                w.description.toLowerCase().contains(lowerQuery))
            .toList();

        // 全局搜索：过滤所有工具（使用全局工具列表）
        _filteredTools = _globalTools
            .where((t) =>
                t.name.toLowerCase().contains(lowerQuery) ||
                t.description.toLowerCase().contains(lowerQuery))
            .toList();
      }
    });
  }

  // 清空搜索
  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 搜索栏区域
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 搜索框
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: '搜索工具和小部件...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: _clearSearch,
                              tooltip: '清除搜索',
                            )
                          : null,
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest
                          .withOpacity(0.3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: _onSearchChanged,
                  ),

                  // 搜索结果提示
                  if (_searchController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _filteredWidgets.isEmpty && _filteredTools.isEmpty
                          ? Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '未找到匹配项',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(
                                  Icons.search,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '找到 ${_filteredWidgets.length} 个小部件，${_filteredTools.length} 个工具',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                    ),
                ],
              ),
            ),
          ),

          // 小部件区域占位符
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.widgets, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            '桌面小部件',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          // 位置锁定开关
                          Tooltip(
                            message: _widgetsPositionLocked
                                ? '小部件位置已锁定（点击解锁）'
                                : '小部件位置未锁定（点击锁定）',
                            child: InkWell(
                              onTap: _toggleWidgetsPositionLocked,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _widgetsPositionLocked
                                      ? Colors.orange.withOpacity(0.1)
                                      : Colors.grey.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _widgetsPositionLocked
                                        ? Colors.orange.withOpacity(0.3)
                                        : Colors.grey.withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _widgetsPositionLocked
                                          ? Icons.lock
                                          : Icons.lock_open,
                                      size: 16,
                                      color: _widgetsPositionLocked
                                          ? Colors.orange
                                          : Colors.grey,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _widgetsPositionLocked ? '已锁定' : '未锁定',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _widgetsPositionLocked
                                            ? Colors.orange
                                            : Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // 置顶开关
                          Tooltip(
                            message: _widgetsAlwaysOnTop
                                ? '小部件置顶显示（点击关闭）'
                                : '小部件不置顶（点击开启）',
                            child: InkWell(
                              onTap: _toggleWidgetsAlwaysOnTop,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _widgetsAlwaysOnTop
                                      ? theme.colorScheme.primary
                                          .withOpacity(0.1)
                                      : Colors.grey.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _widgetsAlwaysOnTop
                                        ? theme.colorScheme.primary
                                            .withOpacity(0.3)
                                        : Colors.grey.withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _widgetsAlwaysOnTop
                                          ? Icons.push_pin
                                          : Icons.push_pin_outlined,
                                      size: 16,
                                      color: _widgetsAlwaysOnTop
                                          ? theme.colorScheme.primary
                                          : Colors.grey,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _widgetsAlwaysOnTop ? '置顶' : '不置顶',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _widgetsAlwaysOnTop
                                            ? theme.colorScheme.primary
                                            : Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: _showWidgetInitDialog,
                            icon: const Icon(Icons.settings_backup_restore,
                                size: 18),
                            label: const Text('部件初始化'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 小部件网格
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // 根据屏幕宽度动态调整列数
                      int crossAxisCount = 3;
                      if (constraints.maxWidth > 1200) {
                        crossAxisCount = 6;
                      } else if (constraints.maxWidth > 800) {
                        crossAxisCount = 4;
                      }

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.5,
                        ),
                        itemCount: _filteredWidgets.length,
                        itemBuilder: (context, index) {
                          final widget = _filteredWidgets[index];
                          // 判断小部件是否激活
                          bool isActive;
                          if (widget.id == 'eye_care') {
                            // 护眼模式使用 EyeCareService 的状态
                            isActive = _eyeCareService.isRunning;
                          } else if (_useWidgetHost) {
                            // widget_host 模式
                            isActive =
                                _widgetHostActiveWidgets.contains(widget.id);
                          } else {
                            // multi_window 模式
                            isActive = _activeWindows[widget.id] != null;
                          }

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
                ],
              ),
            ),
          ),

          const SliverPadding(padding: EdgeInsets.only(top: 32)),

          // 工具区域占位符
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.apps, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            '常用工具',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const SoftwarePage()),
                          );
                        },
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('查看全部'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 工具网格
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // 根据屏幕宽度动态调整列数
                      int crossAxisCount = 3;
                      if (constraints.maxWidth > 1200) {
                        crossAxisCount = 6;
                      } else if (constraints.maxWidth > 800) {
                        crossAxisCount = 4;
                      }

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.5,
                        ),
                        itemCount: _filteredTools.length,
                        itemBuilder: (context, index) {
                          final tool = _filteredTools[index];

                          return _ToolCard(
                            tool: tool,
                            onTap: () {
                              if (tool.page != null) {
                                // 首页工具，直接导航到页面
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => tool.page!),
                                );
                              } else {
                                // 搜索结果工具，导航到工具页面
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => const SoftwarePage()),
                                );
                                // 显示提示
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        '${tool.name} 在 ${tool.category ?? "工具"} 分类中'),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}

// 小部件卡片组件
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
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 2,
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
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 顶部：图标和开关
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: widget.widget.color.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: widget.widget.color.withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            widget.widget.icon,
                            color: widget.widget.color,
                            size: 20,
                          ),
                        ),
                        const Spacer(),
                        Transform.scale(
                          scale: 0.75,
                          child: Switch(
                            value: widget.isActive,
                            onChanged: (_) => widget.onToggle(),
                            activeThumbColor: widget.widget.color,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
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
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: widget.widget.color,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.widget.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.7),
                              fontSize: 10,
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.green.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '运行中',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.green,
                                    fontSize: 9,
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
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: IconButton(
                            onPressed: widget.onSettings,
                            icon: Icon(
                              Icons.settings_outlined,
                              size: 16,
                              color: widget.widget.color,
                            ),
                            padding: const EdgeInsets.all(4),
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
    );
  }
}

// 工具卡片组件 - 详细版本
class _ToolCard extends StatelessWidget {
  final QuickAccessTool tool;
  final VoidCallback onTap;

  const _ToolCard({
    required this.tool,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 2,
      shadowColor: tool.color.withOpacity(0.3),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: tool.color.withOpacity(0.15),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        splashColor: tool.color.withOpacity(0.2),
        highlightColor: tool.color.withOpacity(0.1),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tool.color.withOpacity(0.05),
                tool.color.withOpacity(0.12),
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
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tool.color.withOpacity(0.08),
                  ),
                ),
              ),
              // 主要内容
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 顶部：图标和名称
                    Row(
                      children: [
                        // 图标容器
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                tool.color.withOpacity(0.2),
                                tool.color.withOpacity(0.35),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: tool.color.withOpacity(0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            tool.icon,
                            size: 22,
                            color: tool.color,
                          ),
                        ),
                        const SizedBox(width: 10),
                        // 名称
                        Expanded(
                          child: Text(
                            tool.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: tool.color,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 描述文字
                    Expanded(
                      child: Text(
                        tool.description.isNotEmpty
                            ? tool.description
                            : '点击打开${tool.name}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.7),
                          fontSize: 11,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // 底部：打开按钮提示
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: tool.color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '打开',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: tool.color,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_forward_ios,
                                size: 10,
                                color: tool.color,
                              ),
                            ],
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
    );
  }
}
