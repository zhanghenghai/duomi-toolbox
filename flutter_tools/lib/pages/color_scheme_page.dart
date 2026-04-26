import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;

class ColorSchemePage extends StatefulWidget {
  const ColorSchemePage({super.key});

  @override
  State<ColorSchemePage> createState() => _ColorSchemePageState();
}

class _ColorSchemePageState extends State<ColorSchemePage> {
  List<ColorScheme> _colorSchemes = [];
  
  @override
  void initState() {
    super.initState();
    _generateColorSchemes();
  }

  // 生成配色方案
  void _generateColorSchemes() {
    final random = math.Random();
    setState(() {
      _colorSchemes = List.generate(12, (index) {
        final hue = random.nextDouble() * 360;
        return _generateSchemeFromHue(hue);
      });
    });
  }

  ColorScheme _generateSchemeFromHue(double hue) {
    return ColorScheme(
      primary: HSLColor.fromAHSL(1.0, hue, 0.7, 0.5).toColor(),
      secondary: HSLColor.fromAHSL(1.0, (hue + 30) % 360, 0.7, 0.5).toColor(),
      accent: HSLColor.fromAHSL(1.0, (hue + 60) % 360, 0.7, 0.5).toColor(),
      background: HSLColor.fromAHSL(1.0, hue, 0.1, 0.95).toColor(),
      text: HSLColor.fromAHSL(1.0, hue, 0.1, 0.2).toColor(),
    );
  }

  // 复制颜色代码
  void _copyColor(Color color) {
    final hex = '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
    Clipboard.setData(ClipboardData(text: hex));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制: $hex')),
    );
  }

  // 复制整套配色方案
  void _copyScheme(ColorScheme scheme) {
    final text = '''主色: #${scheme.primary.value.toRadixString(16).substring(2).toUpperCase()}
辅色: #${scheme.secondary.value.toRadixString(16).substring(2).toUpperCase()}
强调: #${scheme.accent.value.toRadixString(16).substring(2).toUpperCase()}
背景: #${scheme.background.value.toRadixString(16).substring(2).toUpperCase()}
文字: #${scheme.text.value.toRadixString(16).substring(2).toUpperCase()}''';
    
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('配色方案已复制到剪贴板')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('配色方案生成器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '帮助',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('使用说明'),
                  content: const SingleChildScrollView(
                    child: Text(
                      '配色方案生成器\n\n'
                      '功能说明：\n\n'
                      '1. 自动生成和谐配色\n'
                      '   • 基于 HSL 色彩空间算法\n'
                      '   • 每次生成 12 套方案\n'
                      '   • 色彩搭配和谐统一\n\n'
                      '2. 配色方案包含\n'
                      '   • 主色：主要品牌色\n'
                      '   • 辅色：辅助色彩\n'
                      '   • 强调色：突出重点\n'
                      '   • 背景色：页面背景\n'
                      '   • 文字色：文本颜色\n\n'
                      '3. 使用方法\n'
                      '   • 点击单个颜色复制色值\n'
                      '   • 长按方案卡片复制整套\n'
                      '   • 点击刷新生成新方案\n\n'
                      '适用场景：\n'
                      '• PPT 设计\n'
                      '• 海报制作\n'
                      '• 网页设计\n'
                      '• UI 界面\n'
                      '• 品牌设计',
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
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 顶部提示和刷新按钮
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.palette, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '点击颜色复制色值，长按方案卡片复制整套',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '基于 HSL 色彩空间自动生成和谐配色',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _generateColorSchemes,
                  icon: const Icon(Icons.refresh),
                  label: const Text('刷新方案'),
                ),
              ],
            ),
          ),
          
          // 配色方案网格
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.2,
              ),
              itemCount: _colorSchemes.length,
              itemBuilder: (context, index) {
                final scheme = _colorSchemes[index];
                return _buildColorSchemeCard(scheme, index + 1);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorSchemeCard(ColorScheme scheme, int number) {
    return Card(
      elevation: 4,
      child: InkWell(
        onLongPress: () => _copyScheme(scheme),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Text(
                    '方案 $number',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: '复制整套方案',
                    onPressed: () => _copyScheme(scheme),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  _buildColorBox(scheme.primary, '主色'),
                  _buildColorBox(scheme.secondary, '辅色'),
                  _buildColorBox(scheme.accent, '强调'),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  _buildColorBox(scheme.background, '背景'),
                  _buildColorBox(scheme.text, '文字'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorBox(Color color, String label) {
    final hex = '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
    
    return Expanded(
      child: Tooltip(
        message: '$label\n$hex\n点击复制',
        child: InkWell(
          onTap: () => _copyColor(color),
          child: Container(
            color: color,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: color.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hex,
                  style: TextStyle(
                    color: color.computeLuminance() > 0.5 ? Colors.black54 : Colors.white70,
                    fontSize: 9,
                    fontFamily: 'monospace',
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

// 数据模型
class ColorScheme {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color text;

  ColorScheme({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.text,
  });
}
