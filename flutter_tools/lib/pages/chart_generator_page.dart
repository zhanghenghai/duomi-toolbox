import 'package:flutter/material.dart';
import 'dart:math' as math;

class ChartGeneratorPage extends StatefulWidget {
  const ChartGeneratorPage({super.key});

  @override
  State<ChartGeneratorPage> createState() => _ChartGeneratorPageState();
}

class _ChartGeneratorPageState extends State<ChartGeneratorPage> {
  // 图表数据
  final List<ChartData> _chartData = [];
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _valueController = TextEditingController();
  String _chartType = 'bar';
  
  @override
  void dispose() {
    _labelController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  // 添加图表数据
  void _addChartData() {
    if (_labelController.text.isEmpty || _valueController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入标签和数值')),
      );
      return;
    }

    setState(() {
      _chartData.add(ChartData(
        label: _labelController.text,
        value: double.tryParse(_valueController.text) ?? 0,
        color: _getRandomColor(),
      ));
      _labelController.clear();
      _valueController.clear();
    });
  }

  Color _getRandomColor() {
    final random = math.Random();
    return Color.fromARGB(
      255,
      random.nextInt(256),
      random.nextInt(256),
      random.nextInt(256),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('图表生成器'),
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
                      '图表生成器\n\n'
                      '功能说明：\n\n'
                      '1. 支持的图表类型\n'
                      '   • 柱状图：数据对比\n'
                      '   • 饼图：占比分析\n'
                      '   • 折线图：趋势展示\n\n'
                      '2. 使用方法\n'
                      '   • 选择图表类型\n'
                      '   • 输入标签和数值\n'
                      '   • 点击添加数据点\n'
                      '   • 实时预览图表效果\n\n'
                      '3. 数据管理\n'
                      '   • 添加：输入数据后点击添加\n'
                      '   • 清空：清除所有数据点\n'
                      '   • 颜色：自动随机分配\n\n'
                      '适用场景：\n'
                      '• PPT 演示\n'
                      '• 数据报告\n'
                      '• 分析展示\n'
                      '• 可视化设计',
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
          // 控制面板
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.insert_chart, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    const Text('图表类型：', style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'bar', label: Text('柱状图'), icon: Icon(Icons.bar_chart)),
                          ButtonSegment(value: 'pie', label: Text('饼图'), icon: Icon(Icons.pie_chart)),
                          ButtonSegment(value: 'line', label: Text('折线图'), icon: Icon(Icons.show_chart)),
                        ],
                        selected: {_chartType},
                        onSelectionChanged: (Set<String> newSelection) {
                          setState(() {
                            _chartType = newSelection.first;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _labelController,
                        decoration: const InputDecoration(
                          labelText: '标签',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.label),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _valueController,
                        decoration: const InputDecoration(
                          labelText: '数值',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.numbers),
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _addChartData,
                      icon: const Icon(Icons.add),
                      label: const Text('添加'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _chartData.isEmpty ? null : () {
                        setState(() {
                          _chartData.clear();
                        });
                      },
                      icon: const Icon(Icons.clear),
                      label: const Text('清空'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // 图表预览
          Expanded(
            child: _chartData.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.insert_chart_outlined,
                          size: 100,
                          color: theme.colorScheme.onSurface.withOpacity(0.3),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '请添加数据点',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '输入标签和数值后点击"添加"按钮',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: _buildChart(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChart() {
    switch (_chartType) {
      case 'bar':
        return _buildBarChart();
      case 'pie':
        return _buildPieChart();
      case 'line':
        return _buildLineChart();
      default:
        return const SizedBox();
    }
  }

  Widget _buildBarChart() {
    final maxValue = _chartData.map((e) => e.value).reduce(math.max);
    
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: _chartData.map((data) {
              final height = (data.value / maxValue) * 0.8;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        data.value.toStringAsFixed(0),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: height * 300,
                        decoration: BoxDecoration(
                          color: data.color,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        data.label,
                        style: const TextStyle(fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildPieChart() {
    final total = _chartData.fold<double>(0, (sum, item) => sum + item.value);
    double startAngle = -math.pi / 2;
    
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: CustomPaint(
                painter: PieChartPainter(_chartData, total, startAngle),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: _chartData.map((data) {
            final percentage = (data.value / total * 100).toStringAsFixed(1);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 16,
                  height: 16,
                  color: data.color,
                ),
                const SizedBox(width: 8),
                Text('${data.label}: $percentage%'),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLineChart() {
    final maxValue = _chartData.map((e) => e.value).reduce(math.max);
    
    return Column(
      children: [
        Expanded(
          child: CustomPaint(
            painter: LineChartPainter(_chartData, maxValue),
            child: Container(),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          children: _chartData.asMap().entries.map((entry) {
            return Text(
              '${entry.key + 1}. ${entry.value.label}',
              style: const TextStyle(fontSize: 12),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// 数据模型
class ChartData {
  final String label;
  final double value;
  final Color color;

  ChartData({
    required this.label,
    required this.value,
    required this.color,
  });
}

// 饼图绘制器
class PieChartPainter extends CustomPainter {
  final List<ChartData> data;
  final double total;
  final double startAngle;

  PieChartPainter(this.data, this.total, this.startAngle);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    double currentAngle = startAngle;

    for (final item in data) {
      final sweepAngle = (item.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        currentAngle,
        sweepAngle,
        true,
        paint,
      );

      currentAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// 折线图绘制器
class LineChartPainter extends CustomPainter {
  final List<ChartData> data;
  final double maxValue;

  LineChartPainter(this.data, this.maxValue);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final pointPaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.fill;

    final path = Path();
    final spacing = size.width / (data.length + 1);

    for (int i = 0; i < data.length; i++) {
      final x = spacing * (i + 1);
      final y = size.height - (data[i].value / maxValue * size.height * 0.8) - 20;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }

      canvas.drawCircle(Offset(x, y), 6, pointPaint);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
