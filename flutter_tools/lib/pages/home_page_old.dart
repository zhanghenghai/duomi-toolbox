import 'package:flutter/material.dart';
import 'package:flutter_tools/pages/what_to_eat_page.dart';
import 'package:flutter_tools/pages/software_page.dart';
import 'package:flutter_tools/pages/note_page.dart';
import 'package:flutter_tools/pages/alarm_page.dart';
import 'package:flutter_tools/pages/pomodoro_page.dart';
import 'package:flutter_tools/pages/countdown_page.dart';
import 'package:flutter_tools/pages/decision_page.dart';
import 'package:flutter_tools/pages/password_generator_page.dart';
import 'package:flutter_tools/pages/qrcode_tool_page.dart';
import 'package:flutter_tools/pages/formatter_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SizedBox(
            height: 40,
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: '搜索软件、类别或标签…',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const _SettingsProxy(),
              ));
            },
          ),
          IconButton(
            tooltip: '关于',
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const _AboutProxy(),
              ));
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('最近使用', style: theme.textTheme.titleLarge),
              TextButton.icon(onPressed: () {}, icon: const Icon(Icons.refresh), label: const Text('刷新')),
            ],
          ),
          const SizedBox(height: 12),
          const _RecentGrid(items: [
  _RecentItem('密码生成器', Icons.lock_outlined),
  _RecentItem('二维码工具', Icons.qr_code_2_outlined),
  _RecentItem('JSON格式化', Icons.code_outlined),
  _RecentItem('吃什么', Icons.restaurant_outlined),
  _RecentItem('做决定', Icons.casino_outlined),
  _RecentItem('日历', Icons.calendar_today_outlined),
  _RecentItem('闹钟', Icons.alarm_outlined),
  _RecentItem('笔记', Icons.note_outlined),
  _RecentItem('番茄钟', Icons.timer_outlined),
  _RecentItem('倒计时', Icons.hourglass_empty_outlined),
]),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('分类概览', style: theme.textTheme.titleLarge),
              TextButton(onPressed: () {}, child: const Text('查看全部')),
            ],
          ),
          const SizedBox(height: 12),
          const _CategoryOverview(sections: [
            _CategorySection('日常', ['吃什么', '天气', '日历', '闹钟']),
            _CategorySection('开发', ['密码生成器', '二维码工具', 'JSON格式化', 'Git']),
            _CategorySection('系统', ['清理', '监控', '任务', '网络']),
          ]),
          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
        ),
        child: Row(
          children: [
            Icon(Icons.computer, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Windows 桌面 • 网络正常 • 版本 0.1.0',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 16),
            Icon(Icons.campaign_outlined, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '公告：这是示例公告内容，可在设置中关闭或替换。',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentGrid extends StatelessWidget {
  const _RecentGrid({required this.items});
  final List<_RecentItem> items;

  static void _navigateToPage(BuildContext context, String title) {
    Widget? page;
    switch (title) {
      case '密码生成器':
        page = const PasswordGeneratorPage();
        break;
      case '二维码工具':
        page = const QRCodeToolPage();
        break;
      case 'JSON格式化':
        page = const FormatterPage();
        break;
      case '吃什么':
        page = const WhatToEatPage();
        break;
      case '笔记':
        page = const NotePage();
        break;
      case '闹钟':
        page = const AlarmPage();
        break;
      case '番茄钟':
        page = const PomodoroPage();
        break;
      case '倒计时':
        page = const CountdownPage();
        break;
      case '做决定':
        page = const DecisionPage();
        break;
    }
    
    if (page != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount = 3;
        if (width > 1100) {
          crossAxisCount = 6;
        } else if (width > 900) crossAxisCount = 5;
        else if (width > 700) crossAxisCount = 4;

        return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.4,
      ),
      itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final theme = Theme.of(context);
          final colors = [
            Colors.blue.shade50,
            Colors.green.shade50,
            Colors.orange.shade50,
            Colors.purple.shade50,
            Colors.red.shade50,
            Colors.teal.shade50,
            Colors.indigo.shade50,
            Colors.pink.shade50,
          ];
          final avatarColors = [
            Colors.blue,
            Colors.green,
            Colors.orange,
            Colors.purple,
            Colors.red,
            Colors.teal,
            Colors.indigo,
            Colors.pink,
          ];
          final bgColor = colors[index % colors.length];
          final avatarColor = avatarColors[index % avatarColors.length];
          return Card(
          elevation: 1,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          color: bgColor,
          child: InkWell(
            onTap: () => _navigateToPage(context, item.title),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: avatarColor,
                        foregroundColor: Colors.white,
                        child: Icon(item.icon),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title, style: theme.textTheme.titleSmall?.copyWith(color: avatarColor), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            Text('刚刚 • 运行成功', style: theme.textTheme.bodySmall?.copyWith(color: theme.textTheme.bodySmall?.color?.withOpacity(0.8), fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _navigateToPage(context, item.title),
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: const Text('打开', style: TextStyle(fontSize: 12)),
                        style: FilledButton.styleFrom(
                          backgroundColor: avatarColor,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: const Size(0, 28),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.push_pin_outlined, size: 16),
                        label: const Text('置顶', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: avatarColor,
                          side: BorderSide(color: avatarColor),
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: const Size(0, 28),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ),
          );
        },
      );
      },
    );
  }
}

class _RecentItem {
  final String title;
  final IconData icon;
  const _RecentItem(this.title, this.icon);
}

class _CategoryOverview extends StatelessWidget {
  const _CategoryOverview({required this.sections});
  final List<_CategorySection> sections;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: sections.map((s) => _CategoryCard(section: s)).toList(),
    );
  }
}

class _CategorySection {
  final String title;
  final List<String> items;
  const _CategorySection(this.title, this.items);
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.section});
  final _CategorySection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(section.title, style: theme.textTheme.titleMedium),
                TextButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => const SoftwarePage(),
                                ));
                              },
                              icon: const Icon(Icons.apps),
                              label: const Text('查看该类')),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: section.items
                  .map((e) => Chip(label: Text(e), avatar: const Icon(Icons.extension, size: 16)))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsProxy extends StatelessWidget {
  const _SettingsProxy();
  @override
  Widget build(BuildContext context) => const _ProxyScaffold(title: '设置');
}

class _AboutProxy extends StatelessWidget {
  const _AboutProxy();
  @override
  Widget build(BuildContext context) => const _ProxyScaffold(title: '关于');
}

class _ProxyScaffold extends StatelessWidget {
  const _ProxyScaffold({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const Center(child: Text('从首页快捷进入，后续可替换为真实页面路由。')),
    );
  }
}
