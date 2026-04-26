import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/services/theme_service.dart';
import 'package:flutter_tools/services/reset_service.dart';
import 'package:flutter_tools/services/update_service.dart';
import 'package:flutter_tools/widgets/update_dialog.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:launch_at_startup/launch_at_startup.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _autoStart = false;
  String _currentVersion = '加载中...';
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  /// 加载设置
  Future<void> _loadSettings() async {
    final packageInfo = await PackageInfo.fromPlatform();
    
    // 使用 launch_at_startup 获取真实的自启状态
    bool isEnabled = false;
    if (Platform.isWindows) {
      isEnabled = await launchAtStartup.isEnabled();
    }
    
    setState(() {
      _autoStart = isEnabled;
      _currentVersion = packageInfo.version;
    });
  }

  /// 设置开机自启
  Future<void> _setAutoStart(bool value) async {
    if (!Platform.isWindows) return;
    
    try {
      if (value) {
        // 启用开机自启
        await launchAtStartup.enable();
        debugPrint('[Settings] 已启用开机自启');
      } else {
        // 禁用开机自启
        await launchAtStartup.disable();
        debugPrint('[Settings] 已禁用开机自启');
      }
      
      // 重新读取状态更新 UI
      final isEnabled = await launchAtStartup.isEnabled();
      setState(() {
        _autoStart = isEnabled;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(value ? '已开启开机自启（启动时隐藏到托盘）' : '已关闭开机自启'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('[Settings] 设置开机自启失败: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('设置失败: $e'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// 检查更新
  Future<void> _checkForUpdate() async {
    setState(() {
      _isCheckingUpdate = true;
    });

    try {
      final updateInfo = await UpdateService.instance.checkForUpdate();

      if (!mounted) return;

      setState(() {
        _isCheckingUpdate = false;
      });

      if (updateInfo == null) {
        _showMessage('检查更新失败，请稍后重试');
        return;
      }

      if (updateInfo.hasUpdate) {
        showUpdateDialog(context, updateInfo);
      } else {
        _showMessage('当前已是最新版本');
      }
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _isCheckingUpdate = false;
      });
      
      _showMessage('检查更新失败: $e');
    }
  }

  /// 显示提示消息
  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// 显示主题选择对话框
  void _showThemeDialog() {
    final themeService = ThemeService.instance;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择主题'),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 主题颜色选择
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: List.generate(appThemes.length, (index) {
                  final theme = appThemes[index];
                  final isSelected = themeService.themeIndex == index;
                  return InkWell(
                    onTap: () {
                      themeService.setTheme(index);
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: theme.seedColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? theme.seedColor : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(theme.icon, color: theme.seedColor),
                          const SizedBox(height: 4),
                          Text(
                            theme.name,
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.seedColor,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              const Divider(),
              // 深色模式开关
              ListenableBuilder(
                listenable: themeService,
                builder: (context, _) => SwitchListTile(
                  title: const Text('深色模式'),
                  secondary: Icon(
                    themeService.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                  ),
                  value: themeService.isDarkMode,
                  onChanged: (value) {
                    themeService.setDarkMode(value);
                  },
                ),
              ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: ThemeService.instance,
        builder: (context, _) {
          final themeService = ThemeService.instance;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 开机自启设置
              SwitchListTile(
                secondary: const Icon(Icons.power_settings_new_outlined),
                title: const Text('开机自启'),
                subtitle: const Text('开机时自动启动多秘工具箱（后台静默运行）'),
                value: _autoStart,
                onChanged: _setAutoStart,
              ),
              const Divider(),
              // 主题设置
              ListTile(
                leading: Icon(
                  themeService.currentTheme.icon,
                  color: themeService.seedColor,
                ),
                title: const Text('主题'),
                subtitle: Text(
                  '${themeService.currentTheme.name} · ${themeService.isDarkMode ? "深色" : "浅色"}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showThemeDialog,
              ),
              const Divider(),
              const ListTile(
                leading: Icon(Icons.language_outlined),
                title: Text('语言'),
                subtitle: Text('简体中文'),
              ),
              const Divider(),
              // 软件更新
              ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('软件更新'),
                subtitle: Text('当前版本: $_currentVersion'),
                trailing: _isCheckingUpdate
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: _isCheckingUpdate ? null : _checkForUpdate,
              ),
              const Divider(),
              const SizedBox(height: 16),
              // 恢复默认设置按钮
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: OutlinedButton.icon(
                  onPressed: _showResetConfirmDialog,
                  icon: const Icon(Icons.restore, color: Colors.red),
                  label: const Text(
                    '恢复默认设置',
                    style: TextStyle(color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '此操作将清除所有设置和数据，恢复到初始状态',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }

  /// 显示重置确认对话框（第一步：询问是否备份）
  void _showResetConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.backup_outlined, color: Colors.blue),
            SizedBox(width: 8),
            Text('备份当前设置'),
          ],
        ),
        content: const Text(
          '在恢复默认设置之前，是否需要备份当前的设置？\n\n'
          '备份文件将保存在文档目录中，您可以稍后手动恢复。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _showFinalConfirmDialog(backup: false);
            },
            child: const Text('不备份，直接继续'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showFinalConfirmDialog(backup: true);
            },
            icon: const Icon(Icons.backup),
            label: const Text('备份并继续'),
          ),
        ],
      ),
    );
  }

  /// 显示最终确认对话框（第二步：二次确认）
  void _showFinalConfirmDialog({required bool backup}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('确认重置'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '此操作将：',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text('• 清除所有用户设置'),
            Text('• 清除所有缓存数据'),
            Text('• 清除所有临时文件'),
            Text('• 重置窗口位置和大小'),
            SizedBox(height: 16),
            Text(
              '⚠️ 此操作不可撤销！',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text('应用将自动重启以完成重置。'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _executeReset(backup: backup);
            },
            icon: const Icon(Icons.restore),
            label: const Text('确认重置'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  /// 执行重置操作
  Future<void> _executeReset({required bool backup}) async {
    // 显示加载对话框
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在重置应用...'),
          ],
        ),
      ),
    );

    try {
      // 1. 备份设置（如果需要）
      if (backup) {
        final backupPath = await ResetService.instance.backupSettings();
        if (backupPath != null) {
          debugPrint('[SettingsPage] 设置已备份到: $backupPath');
        }
      }

      // 2. 执行重置
      final success = await ResetService.instance.resetToDefault();
      
      if (!mounted) return;

      if (success) {
        // 重置成功，直接关闭应用
        debugPrint('[SettingsPage] 重置成功，关闭应用');
        exit(0);
      } else {
        // 关闭加载对话框
        Navigator.pop(context);
        
        // 显示失败提示
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.error, color: Colors.red),
                SizedBox(width: 8),
                Text('重置失败'),
              ],
            ),
            content: const Text('重置过程中发生错误，请稍后重试。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('确定'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // 关闭加载对话框
      
      // 显示错误提示
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.error, color: Colors.red),
              SizedBox(width: 8),
              Text('发生错误'),
            ],
          ),
          content: Text('重置失败: $e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('确定'),
            ),
          ],
        ),
      );
    }
  }
}
