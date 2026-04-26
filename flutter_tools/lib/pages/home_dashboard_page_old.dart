// 主页 - 仪表盘
// 显示快速访问、最近使用、功能分类等

import 'package:flutter/material.dart';
import 'package:flutter_tools/pages/widget_manager_page.dart';
import 'package:flutter_tools/pages/password_generator_page.dart';
import 'package:flutter_tools/pages/qrcode_tool_page.dart';
import 'package:flutter_tools/pages/formatter_page.dart';
import 'package:flutter_tools/pages/calculator_page.dart';
import 'package:flutter_tools/pages/screenshot_tool_page.dart';

class HomeDashboardPage extends StatefulWidget {
  const HomeDashboardPage({super.key});

  @override
  State<HomeDashboardPage> createState() => _HomeDashboardPageState();
}

class _HomeDashboardPageState extends State<HomeDashboardPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 获取问候语
  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 6) {
      return '夜深了';
    } else if (hour < 12) {
      return '早上好';
    } else if (hour < 14) {
      return '中午好';
    } else if (hour < 18) {
      return '下午好';
    } else if (hour < 22) {
      return '晚上好';
    } else {
      return '夜深了';
    }
  }

  // 获取问候语图标
  IconData _getGreetingIcon() {
    final hour = DateTime.now().hour;
    if (hour < 6) {
      return Icons.nightlight_round;
    } else if (hour < 12) {
      return Icons.wb_sunny;
    } else if (hour < 18) {
      return Icons.wb_sunny_outlined;
    } else {
      return Icons.nights_stay;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 顶部欢迎区
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primaryContainer.withOpacity(0.3),
                    theme.colorScheme.secondaryContainer.withOpacity(0.3),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 问候语
                  Row(
                    children: [
                      Icon(
                        _getGreetingIcon(),
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _getGreeting(),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '欢迎使用桌面工具大全',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.textTheme.bodyLarge?.color?.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // 搜索框
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: '搜索工具...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 快速访问
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.flash_on, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '快速访问',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _QuickAccessGrid(),
                ],
              ),
            ),
          ),

          // 功能分类
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.apps, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '功能分类',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _CategoryGrid(),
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

// 快速访问网格
class _QuickAccessGrid extends StatelessWidget {
  final List<_QuickAccessItem> items = const [
    _QuickAccessItem(
      title: '桌面小部件',
      icon: Icons.widgets,
      color: Colors.blue,
      page: WidgetManagerPage(),
    ),
    _QuickAccessItem(
      title: '密码生成器',
      icon: Icons.lock,
      color: Colors.orange,
      page: PasswordGeneratorPage(),
    ),
    _QuickAccessItem(
      title: '二维码工具',
      icon: Icons.qr_code_2,
      color: Colors.green,
      page: QRCodeToolPage(),
    ),
    _QuickAccessItem(
      title: 'JSON格式化',
      icon: Icons.code,
      color: Colors.purple,
      page: FormatterPage(),
    ),
    _QuickAccessItem(
      title: '计算器',
      icon: Icons.calculate,
      color: Colors.teal,
      page: CalculatorPage(),
    ),
    _QuickAccessItem(
      title: '截图工具',
      icon: Icons.screenshot,
      color: Colors.red,
      page: ScreenshotToolPage(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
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
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.3,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            return _QuickAccessCard(item: items[index]);
          },
        );
      },
    );
  }
}

// 快速访问项
class _QuickAccessItem {
  final String title;
  final IconData icon;
  final Color color;
  final Widget page;

  const _QuickAccessItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.page,
  });
}

// 快速访问卡片
class _QuickAccessCard extends StatefulWidget {
  final _QuickAccessItem item;

  const _QuickAccessCard({required this.item});

  @override
  State<_QuickAccessCard> createState() => _QuickAccessCardState();
}

class _QuickAccessCardState extends State<_QuickAccessCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.identity()..scale(_isHovered ? 1.05 : 1.0),
        child: Card(
          elevation: _isHovered ? 8 : 2,
          shadowColor: widget.item.color.withOpacity(0.3),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => widget.item.page),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    widget.item.color.withOpacity(0.1),
                    widget.item.color.withOpacity(0.2),
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: widget.item.color.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.item.icon,
                      size: 32,
                      color: widget.item.color,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.item.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: widget.item.color,
                    ),
                    textAlign: TextAlign.center,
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

// 功能分类网格
class _CategoryGrid extends StatelessWidget {
  final List<_CategoryItem> categories = const [
    _CategoryItem(
      title: '日常',
      count: 14,
      icon: Icons.wb_sunny,
      color: Colors.orange,
    ),
    _CategoryItem(
      title: '计算',
      count: 9,
      icon: Icons.calculate,
      color: Colors.green,
    ),
    _CategoryItem(
      title: '办公',
      count: 9,
      icon: Icons.work,
      color: Colors.purple,
    ),
    _CategoryItem(
      title: '系统',
      count: 8,
      icon: Icons.computer,
      color: Colors.grey,
    ),
    _CategoryItem(
      title: '图片',
      count: 14,
      icon: Icons.image,
      color: Colors.pink,
    ),
    _CategoryItem(
      title: '开发',
      count: 12,
      icon: Icons.code,
      color: Colors.cyan,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = 2;
        if (constraints.maxWidth > 1200) {
          crossAxisCount = 6;
        } else if (constraints.maxWidth > 900) {
          crossAxisCount = 4;
        } else if (constraints.maxWidth > 600) {
          crossAxisCount = 3;
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.5,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            return _CategoryCard(item: categories[index]);
          },
        );
      },
    );
  }
}

// 分类项
class _CategoryItem {
  final String title;
  final int count;
  final IconData icon;
  final Color color;

  const _CategoryItem({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
  });
}

// 分类卡片
class _CategoryCard extends StatefulWidget {
  final _CategoryItem item;

  const _CategoryCard({required this.item});

  @override
  State<_CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<_CategoryCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.identity()..scale(_isHovered ? 1.03 : 1.0),
        child: Card(
          elevation: _isHovered ? 6 : 2,
          shadowColor: widget.item.color.withOpacity(0.3),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: InkWell(
            onTap: () {
              // TODO: 导航到对应分类
            },
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    widget.item.color.withOpacity(0.1),
                    widget.item.color.withOpacity(0.2),
                  ],
                ),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.item.icon,
                    size: 36,
                    color: widget.item.color,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.item.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: widget.item.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.item.count} 个工具',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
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
