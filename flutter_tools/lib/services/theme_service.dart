import 'dart:io';
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:win32/win32.dart' as win32;

/// 主题配置
class AppTheme {
  final String name;
  final Color seedColor;
  final IconData icon;

  const AppTheme({
    required this.name,
    required this.seedColor,
    required this.icon,
  });
}

/// 预设主题列表
const List<AppTheme> appThemes = [
  AppTheme(name: '默认蓝', seedColor: Colors.blue, icon: Icons.water_drop),
  AppTheme(name: '活力橙', seedColor: Colors.orange, icon: Icons.local_fire_department),
  AppTheme(name: '清新绿', seedColor: Colors.green, icon: Icons.eco),
  AppTheme(name: '优雅紫', seedColor: Colors.purple, icon: Icons.auto_awesome),
  AppTheme(name: '热情红', seedColor: Colors.red, icon: Icons.favorite),
  AppTheme(name: '沉稳青', seedColor: Colors.teal, icon: Icons.spa),
  AppTheme(name: '温暖粉', seedColor: Colors.pink, icon: Icons.cake),
  AppTheme(name: '神秘靛', seedColor: Colors.indigo, icon: Icons.nights_stay),
];

/// 主题服务 - 管理应用主题
class ThemeService extends ChangeNotifier {
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();

  static ThemeService get instance => _instance;

  int _themeIndex = 0;
  bool _isDarkMode = false;

  int get themeIndex => _themeIndex;
  bool get isDarkMode => _isDarkMode;
  AppTheme get currentTheme => appThemes[_themeIndex];
  Color get seedColor => currentTheme.seedColor;

  /// 获取当前 ThemeData
  ThemeData get themeData {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: _isDarkMode ? Brightness.dark : Brightness.light,
      ),
      useMaterial3: true,
    );
  }

  /// 初始化主题设置
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _themeIndex = prefs.getInt('themeIndex') ?? 0;
    _isDarkMode = prefs.getBool('isDarkMode') ?? false;
    
    // 确保索引有效
    if (_themeIndex < 0 || _themeIndex >= appThemes.length) {
      _themeIndex = 0;
    }
    
    // 更新 Windows 标题栏颜色
    _updateWindowsTitleBar();
    
    notifyListeners();
  }

  /// 设置主题
  Future<void> setTheme(int index) async {
    if (index < 0 || index >= appThemes.length) return;
    
    _themeIndex = index;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('themeIndex', index);
    
    // 更新 Windows 标题栏颜色
    _updateWindowsTitleBar();
    
    notifyListeners();
  }

  /// 切换深色模式
  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', value);
    
    // 更新 Windows 标题栏颜色
    _updateWindowsTitleBar();
    
    notifyListeners();
  }

  /// 更新 Windows 标题栏颜色
  void _updateWindowsTitleBar() {
    if (!Platform.isWindows) return;
    
    final hwnd = win32.GetActiveWindow();
    if (hwnd == 0) return;
    
    // DWM 属性常量
    const dwmwaUseImmersiveDarkMode = 20;
    const dwmwaCaptionColor = 35;
    const dwmwaTextColor = 36;
    const dwmwaBorderColor = 34;
    
    // 设置深色/浅色模式
    final darkMode = _isDarkMode ? 1 : 0;
    final darkModePtr = calloc<Int32>()..value = darkMode;
    win32.DwmSetWindowAttribute(
      hwnd, 
      dwmwaUseImmersiveDarkMode, 
      darkModePtr, 
      sizeOf<Int32>(),
    );
    calloc.free(darkModePtr);
    
    // 获取主题色的 surface 颜色
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: _isDarkMode ? Brightness.dark : Brightness.light,
    );
    
    // 使用 surface 颜色作为标题栏背景（沉浸式效果）
    final surfaceColor = colorScheme.surface;
    // 转换为 BGR 格式的 COLORREF
    final captionColorValue = (surfaceColor.blue << 16) | 
                              (surfaceColor.green << 8) | 
                              surfaceColor.red;
    
    final captionColorPtr = calloc<Uint32>()..value = captionColorValue;
    win32.DwmSetWindowAttribute(
      hwnd, 
      dwmwaCaptionColor, 
      captionColorPtr, 
      sizeOf<Uint32>(),
    );
    
    // 设置边框颜色
    win32.DwmSetWindowAttribute(
      hwnd, 
      dwmwaBorderColor, 
      captionColorPtr, 
      sizeOf<Uint32>(),
    );
    calloc.free(captionColorPtr);
    
    // 设置文字颜色
    final textColor = colorScheme.onSurface;
    final textColorValue = (textColor.blue << 16) | 
                           (textColor.green << 8) | 
                           textColor.red;
    
    final textColorPtr = calloc<Uint32>()..value = textColorValue;
    win32.DwmSetWindowAttribute(
      hwnd, 
      dwmwaTextColor, 
      textColorPtr, 
      sizeOf<Uint32>(),
    );
    calloc.free(textColorPtr);
  }
}
