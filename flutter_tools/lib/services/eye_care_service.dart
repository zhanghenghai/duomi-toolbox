// 护眼模式服务 - 管理 EyeCareOverlay.exe 进程和设置
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 护眼模式设置数据模型
class EyeCareSettings {
  /// 不透明度 (0.1 - 0.5)
  final double opacity;
  
  /// 颜色预设: green, mint, skyblue, fogblue, cream, beige, warmgray, lavender
  final String colorPreset;
  
  /// 上次是否启用
  final bool enabled;

  const EyeCareSettings({
    this.opacity = 0.15,
    this.colorPreset = 'green',
    this.enabled = false,
  });

  /// 验证不透明度是否在有效范围内
  static bool isValidOpacity(double value) {
    return value >= 0.1 && value <= 0.5;
  }

  /// 有效的颜色预设列表
  static const List<String> validColorPresets = [
    'green', 'mint',           // 绿色系
    'skyblue', 'fogblue',      // 蓝色系
    'cream', 'beige',          // 暖色系
    'warmgray', 'lavender',    // 中性色系
  ];

  /// 验证颜色预设是否有效
  static bool isValidColorPreset(String preset) {
    return validColorPresets.contains(preset.toLowerCase());
  }

  /// 颜色预设对应的 RGB 值（基于护眼科学原理）
  static Map<String, List<int>> get colorPresetRgb => {
    // 绿色系 - 可见光谱中间波段，对眼睛调节压力小
    'green': [199, 237, 204],      // 豆沙绿，经典护眼色
    'mint': [189, 236, 220],       // 薄荷绿，清新舒适
    // 蓝色系 - 柔和不刺眼
    'skyblue': [230, 243, 255],    // 天蓝色，清爽明亮
    'fogblue': [220, 235, 245],    // 雾蓝色，柔和宁静
    // 暖色系 - 接近自然光，减少蓝光
    'cream': [255, 251, 240],      // 米白色，温暖柔和
    'beige': [245, 245, 220],      // 浅米色，自然舒适
    // 中性色系 - 低饱和度，适合长时间使用
    'warmgray': [240, 235, 230],   // 暖灰色，低调护眼
    'lavender': [235, 230, 240],   // 淡紫灰，优雅舒缓
  };

  /// 颜色预设的中文名称
  static Map<String, String> get colorPresetNames => {
    'green': '豆沙绿',
    'mint': '薄荷绿',
    'skyblue': '天蓝色',
    'fogblue': '雾蓝色',
    'cream': '米白色',
    'beige': '浅米色',
    'warmgray': '暖灰色',
    'lavender': '淡紫灰',
  };

  /// 颜色预设的分类
  static Map<String, List<String>> get colorPresetCategories => {
    '绿色系': ['green', 'mint'],
    '蓝色系': ['skyblue', 'fogblue'],
    '暖色系': ['cream', 'beige'],
    '中性色': ['warmgray', 'lavender'],
  };

  /// 从 JSON 创建设置对象
  factory EyeCareSettings.fromJson(Map<String, dynamic> json) {
    double opacity = (json['opacity'] as num?)?.toDouble() ?? 0.15;
    String colorPreset = (json['colorPreset'] as String?) ?? 'green';
    bool enabled = (json['enabled'] as bool?) ?? false;

    // 验证并修正无效值
    if (!isValidOpacity(opacity)) {
      opacity = 0.2;
    }
    if (!isValidColorPreset(colorPreset)) {
      colorPreset = 'warm';
    }

    return EyeCareSettings(
      opacity: opacity,
      colorPreset: colorPreset.toLowerCase(),
      enabled: enabled,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() => {
    'opacity': opacity,
    'colorPreset': colorPreset,
    'enabled': enabled,
  };

  /// 创建副本并修改部分属性
  EyeCareSettings copyWith({
    double? opacity,
    String? colorPreset,
    bool? enabled,
  }) {
    return EyeCareSettings(
      opacity: opacity ?? this.opacity,
      colorPreset: colorPreset ?? this.colorPreset,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EyeCareSettings &&
        other.opacity == opacity &&
        other.colorPreset == colorPreset &&
        other.enabled == enabled;
  }

  @override
  int get hashCode => Object.hash(opacity, colorPreset, enabled);

  @override
  String toString() => 'EyeCareSettings(opacity: $opacity, colorPreset: $colorPreset, enabled: $enabled)';
}


/// 护眼模式服务
/// 负责管理 EyeCareOverlay.exe 进程生命周期和设置持久化
class EyeCareService {
  static final EyeCareService _instance = EyeCareService._internal();
  factory EyeCareService() => _instance;
  EyeCareService._internal();

  /// 当前进程
  Process? _process;

  /// 当前设置
  EyeCareSettings _settings = const EyeCareSettings();

  /// 状态变化流控制器
  final _statusController = StreamController<bool>.broadcast();
  
  /// 是否正在停止（防止重复调用）
  bool _isStopping = false;
  
  /// 是否是用户主动停止（用于区分应用关闭和用户操作）
  bool _isUserStopping = false;

  /// 状态变化流
  Stream<bool> get statusStream => _statusController.stream;

  /// 是否正在运行
  bool get isRunning => _process != null;

  /// 当前设置
  EyeCareSettings get settings => _settings;

  /// 配置文件路径
  String get _configFilePath {
    final tempDir = Platform.environment['TEMP'] ?? Platform.environment['TMP'] ?? '.';
    return '$tempDir\\flutter_tools_eye_care.json';
  }

  /// 查找 EyeCareOverlay.exe 路径（与其他C#部件保持一致）
  String? _findExePath() {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final projectRoot = Directory.current.path;
    
    // 尝试多个可能的路径（与 AudioPeakMeter 和 CatMode 保持一致）
    final possiblePaths = [
      // 开发模式路径（优先）
      '$projectRoot\\flutter_tools\\tools\\EyeCareOverlay.exe',
      '$projectRoot\\tools\\EyeCareOverlay.exe',
      'tools\\EyeCareOverlay.exe',
      
      // 生产模式路径（主目录优先，与打包配置一致）
      '$exeDir\\EyeCareOverlay.exe',
      '$exeDir\\tools\\EyeCareOverlay.exe',
    ];
    
    debugPrint('[EyeCare] 尝试查找 EyeCareOverlay.exe，路径列表:');
    for (final path in possiblePaths) {
      debugPrint('[EyeCare]   检查: $path');
      if (File(path).existsSync()) {
        debugPrint('[EyeCare]   找到: $path');
        return path;
      }
    }
    
    debugPrint('[EyeCare] 未找到 EyeCareOverlay.exe');
    return null;
  }

  /// 初始化服务，加载保存的设置
  Future<void> init() async {
    _settings = await loadSettings();
  }

  /// 启动护眼模式
  Future<bool> start({double? opacity, String? colorPreset}) async {
    if (_process != null) {
      return true; // 已经在运行
    }

    // 查找可执行文件路径
    final exePath = _findExePath();
    if (exePath == null) {
      throw Exception('EyeCareOverlay.exe 不存在');
    }

    return _startProcess(exePath, opacity, colorPreset);
  }

  /// 启动进程
  Future<bool> _startProcess(String exePath, double? opacity, String? colorPreset) async {
    try {
      // 更新设置
      final newOpacity = opacity ?? _settings.opacity;
      final newColorPreset = colorPreset ?? _settings.colorPreset;

      // 写入配置文件
      await _writeConfigFile(newOpacity, newColorPreset);

      // 构建命令行参数
      final args = [
        '-o', newOpacity.toString(),
        '-c', newColorPreset,
        '-w', // 监听配置文件变化
      ];

      // 启动进程
      _process = await Process.start(exePath, args);

      // 监听进程输出
      _process!.stdout.transform(utf8.decoder).listen((data) {
        final lines = data.trim().split('\n');
        for (final line in lines) {
          if (line == 'READY') {
            _statusController.add(true);
          } else if (line.startsWith('STATUS:')) {
            // 状态更新，可以记录日志
          }
        }
      });

      // 监听错误输出
      _process!.stderr.transform(utf8.decoder).listen((data) {
        // 错误信息，可以记录日志
      });

      // 监听进程退出
      _process!.exitCode.then((code) {
        _process = null;
        _statusController.add(false);
        // 只有用户主动停止时才更新 enabled 状态为 false
        // 应用关闭导致的进程退出不应该改变 enabled 状态
        if (_isUserStopping) {
          _settings = _settings.copyWith(enabled: false);
          saveSettings(_settings);
          _isUserStopping = false;
        }
      });

      // 更新设置
      _settings = EyeCareSettings(
        opacity: newOpacity,
        colorPreset: newColorPreset,
        enabled: true,
      );
      await saveSettings(_settings);

      return true;
    } catch (e) {
      _process = null;
      rethrow;
    }
  }

  /// 停止护眼模式
  /// [userInitiated] 是否是用户主动停止，默认为 true
  /// 如果是用户主动停止，会将 enabled 设置为 false
  /// 如果是应用关闭导致的停止，保持 enabled 状态不变
  Future<void> stop({bool userInitiated = true}) async {
    // 防止重复调用
    if (_isStopping) {
      debugPrint('[EyeCare] 已经在停止中，跳过重复调用');
      return;
    }
    
    // 如果进程没有运行，直接返回
    if (_process == null) {
      debugPrint('[EyeCare] 护眼进程未运行，跳过停止操作');
      _statusController.add(false);
      if (userInitiated) {
        _settings = _settings.copyWith(enabled: false);
        await saveSettings(_settings);
      }
      return;
    }
    
    _isStopping = true;
    _isUserStopping = userInitiated;
    debugPrint('[EyeCare] 正在停止护眼模式进程... (用户主动: $userInitiated)');
    
    // 使用 taskkill 强制终止进程
    if (Platform.isWindows) {
      try {
        // 直接使用强制终止，不等待
        Process.run('taskkill', ['/F', '/IM', 'EyeCareOverlay.exe']).then((result) {
          debugPrint('[EyeCare] taskkill /F 返回: ${result.exitCode}');
        }).catchError((e) {
          debugPrint('[EyeCare] taskkill 失败: $e');
        });
      } catch (e) {
        debugPrint('[EyeCare] taskkill 启动失败: $e');
      }
    }
    
    // 如果有进程引用，也尝试 kill
    try {
      _process?.kill(ProcessSignal.sigkill);
    } catch (e) {
      debugPrint('[EyeCare] kill() 失败: $e');
    }
    
    _process = null;
    _statusController.add(false);

    // 只有用户主动停止时才更新 enabled 状态
    if (userInitiated) {
      _settings = _settings.copyWith(enabled: false);
      await saveSettings(_settings);
    }
    
    _isStopping = false;
    _isUserStopping = false;
    debugPrint('[EyeCare] 护眼模式已停止');
  }

  /// 更新设置（实时生效）
  Future<void> updateSettings({double? opacity, String? colorPreset}) async {
    final newOpacity = opacity ?? _settings.opacity;
    final newColorPreset = colorPreset ?? _settings.colorPreset;

    // 验证参数
    if (!EyeCareSettings.isValidOpacity(newOpacity)) {
      throw ArgumentError('不透明度必须在 0.1 到 0.5 之间');
    }
    if (!EyeCareSettings.isValidColorPreset(newColorPreset)) {
      throw ArgumentError('无效的颜色预设');
    }

    // 写入配置文件（C# 程序会自动读取）
    await _writeConfigFile(newOpacity, newColorPreset);

    // 更新本地设置
    _settings = _settings.copyWith(
      opacity: newOpacity,
      colorPreset: newColorPreset,
    );
    await saveSettings(_settings);
  }

  /// 写入配置文件
  Future<void> _writeConfigFile(double opacity, String colorPreset) async {
    final config = {
      'opacity': opacity,
      'colorPreset': colorPreset,
    };
    final file = File(_configFilePath);
    await file.writeAsString(jsonEncode(config));
  }

  /// 加载保存的设置
  Future<EyeCareSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString('eye_care_settings');
      if (json != null) {
        return EyeCareSettings.fromJson(jsonDecode(json));
      }
    } catch (_) {
      // 加载失败，使用默认设置
    }
    return const EyeCareSettings();
  }

  /// 保存设置
  Future<void> saveSettings(EyeCareSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('eye_care_settings', jsonEncode(settings.toJson()));
      _settings = settings;
    } catch (_) {
      // 保存失败，忽略
    }
  }

  /// 释放资源
  void dispose() {
    stop();
    _statusController.close();
  }
}
