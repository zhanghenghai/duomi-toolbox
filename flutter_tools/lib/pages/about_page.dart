import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_tools/services/baidu_analytics_service.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  // 软件版本（从 pubspec.yaml 动态读取）
  String _appVersion = '加载中...';
  // 构建日期
  static const String buildDate = '2025-01-01';

  // 统计数据
  Map<String, dynamic> _stats = {};

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
    _loadStats();
  }

  /// 加载应用信息
  Future<void> _loadAppInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        _appVersion = packageInfo.version;
      });
    } catch (e) {
      setState(() {
        _appVersion = '未知';
      });
    }
  }

  void _loadStats() {
    setState(() {
      _stats = BaiduAnalyticsService.instance.getLocalStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('关于'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 应用图标和名称
            Icon(
              Icons.build_circle,
              size: 80,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              '多秘工具箱',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '版本 $_appVersion',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),

            // 使用统计
            _buildSection(
              context,
              icon: Icons.analytics_outlined,
              title: '使用统计',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatItem(
                      context, '启动次数', '${_stats['launchCount'] ?? 0} 次'),
                  if (_stats['firstLaunchDate'] != null &&
                      _stats['firstLaunchDate'].toString().isNotEmpty)
                    _buildStatItem(context, '首次使用',
                        _formatDate(_stats['firstLaunchDate'])),
                  if (_stats['lastLaunchDate'] != null &&
                      _stats['lastLaunchDate'].toString().isNotEmpty)
                    _buildStatItem(
                        context, '最后使用', _formatDate(_stats['lastLaunchDate'])),
                ],
              ),
            ),

            // 软件介绍
            _buildSection(
              context,
              icon: Icons.info_outline,
              title: '软件介绍',
              content: '多秘工具箱是一款功能丰富的 Windows 桌面工具集合软件，'
                  '集成了多种实用小工具和桌面小部件，旨在提升您的工作效率和桌面体验。',
            ),

            // 主要功能
            _buildSection(
              context,
              icon: Icons.featured_play_list_outlined,
              title: '主要功能',
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FeatureItem(icon: Icons.widgets, text: '桌面小部件（时钟、天气、便签等）'),
                  _FeatureItem(icon: Icons.calculate, text: '计算器'),
                  _FeatureItem(icon: Icons.password, text: '密码生成器'),
                  _FeatureItem(icon: Icons.qr_code, text: '二维码工具'),
                  _FeatureItem(icon: Icons.palette, text: '多主题切换'),
                  _FeatureItem(icon: Icons.pets, text: '猫猫模式'),
                ],
              ),
            ),

            // 免责声明
            _buildSection(
              context,
              icon: Icons.gavel_outlined,
              title: '免责声明',
              content: '1. 本软件按"现状"提供，不提供任何明示或暗示的保证，'
                  '包括但不限于对适销性、特定用途适用性和非侵权性的保证。\n\n'
                  '2. 在任何情况下，作者或版权持有人均不对任何索赔、损害或其他责任负责，'
                  '无论是在合同诉讼、侵权行为或其他方面，由软件或软件的使用或其他交易引起。\n\n'
                  '3. 用户应自行承担使用本软件的风险，作者不对因使用本软件而导致的任何直接或间接损失负责。\n\n'
                  '4. 本软件可能包含第三方组件，这些组件受其各自的许可证约束。',
            ),

            // 隐私说明
            _buildSection(
              context,
              icon: Icons.privacy_tip_outlined,
              title: '隐私说明',
              content: '• 本软件默认仅在本地记录启动次数等基础使用数据\n'
                  '• 官方构建如启用远程匿名统计，会在发布说明中明确告知\n'
                  '• 所有用户数据均存储在本地设备上\n'
                  '• 不会向任何第三方服务器发送个人信息\n'
                  '• 天气功能需要网络连接获取天气信息',
            ),

            // 开源许可
            _buildSection(
              context,
              icon: Icons.code_outlined,
              title: '开源许可',
              content: '本软件基于 MIT 许可证开源。\n'
                  '使用了以下开源技术和框架：\n'
                  '• Flutter - Google 开源 UI 框架\n'
                  '• Material Design 3 - 设计语言',
            ),

            // 版权信息
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              '© 2025 多秘工具箱 版权所有',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '使用 Flutter 构建 ❤️',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic dateStr) {
    if (dateStr == null || dateStr.toString().isEmpty) return '未知';
    try {
      final date = DateTime.parse(dateStr.toString());
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return '未知';
    }
  }

  Widget _buildStatItem(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? content,
    Widget? child,
  }) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (content != null)
            Text(
              content,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.6,
              ),
            ),
          if (child != null) child,
        ],
      ),
    );
  }
}

class _FeatureItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
