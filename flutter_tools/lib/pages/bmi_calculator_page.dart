import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BmiCalculatorPage extends StatefulWidget {
  const BmiCalculatorPage({super.key});

  @override
  State<BmiCalculatorPage> createState() => _BmiCalculatorPageState();
}

class _BmiCalculatorPageState extends State<BmiCalculatorPage> {
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  
  double? _bmi;
  String _category = '';
  String _advice = '';
  Color _categoryColor = Colors.grey;
  
  // BMI 分类标准（中国标准）
  final List<Map<String, dynamic>> _bmiCategories = [
    {'min': 0, 'max': 18.5, 'label': '偏瘦', 'color': Colors.blue, 'icon': Icons.trending_down},
    {'min': 18.5, 'max': 24, 'label': '正常', 'color': Colors.green, 'icon': Icons.check_circle},
    {'min': 24, 'max': 28, 'label': '超重', 'color': Colors.orange, 'icon': Icons.warning},
    {'min': 28, 'max': 32, 'label': '肥胖', 'color': Colors.deepOrange, 'icon': Icons.error},
    {'min': 32, 'max': 100, 'label': '重度肥胖', 'color': Colors.red, 'icon': Icons.dangerous},
  ];

  final Map<String, String> _adviceMap = {
    '偏瘦': '您的体重偏轻，建议适当增加营养摄入，保持规律饮食，可以进行适量力量训练增加肌肉。',
    '正常': '恭喜！您的BMI在健康范围内，请继续保持良好的饮食和运动习惯。',
    '超重': '您的体重略微超标，建议控制饮食热量摄入，增加有氧运动，如快走、游泳、骑车等。',
    '肥胖': '您的体重已超出健康范围，建议制定科学的减重计划，控制饮食并坚持规律运动。',
    '重度肥胖': '您的体重严重超标，建议尽快咨询医生或营养师，制定专业的健康管理方案。',
  };

  void _calculateBMI() {
    final height = double.tryParse(_heightController.text);
    final weight = double.tryParse(_weightController.text);
    
    if (height == null || weight == null || height <= 0 || weight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入有效的身高和体重')),
      );
      return;
    }
    
    // BMI = 体重(kg) / 身高(m)²
    final heightInMeters = height / 100;
    final bmi = weight / (heightInMeters * heightInMeters);
    
    String category = '';
    Color color = Colors.grey;
    
    for (final cat in _bmiCategories) {
      if (bmi >= cat['min'] && bmi < cat['max']) {
        category = cat['label'];
        color = cat['color'];
        break;
      }
    }
    
    setState(() {
      _bmi = bmi;
      _category = category;
      _categoryColor = color;
      _advice = _adviceMap[category] ?? '';
    });
  }

  void _reset() {
    setState(() {
      _heightController.clear();
      _weightController.clear();
      _bmi = null;
      _category = '';
      _advice = '';
      _categoryColor = Colors.grey;
    });
  }

  // 计算健康体重范围
  Map<String, double>? _getHealthyWeightRange() {
    final height = double.tryParse(_heightController.text);
    if (height == null || height <= 0) return null;
    
    final heightInMeters = height / 100;
    final minWeight = 18.5 * heightInMeters * heightInMeters;
    final maxWeight = 24 * heightInMeters * heightInMeters;
    
    return {'min': minWeight, 'max': maxWeight};
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthyRange = _getHealthyWeightRange();
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('BMI计算器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '重置',
            onPressed: _reset,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 输入区域
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('输入数据', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _heightController,
                          decoration: const InputDecoration(
                            labelText: '身高',
                            suffixText: 'cm',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.height),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                          ],
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _weightController,
                          decoration: const InputDecoration(
                            labelText: '体重',
                            suffixText: 'kg',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.monitor_weight_outlined),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _calculateBMI,
                            icon: const Icon(Icons.calculate),
                            label: const Text('计算BMI'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // 结果显示区域
                if (_bmi != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text('您的BMI指数', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 16),
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _categoryColor.withOpacity(0.1),
                              border: Border.all(color: _categoryColor, width: 4),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _bmi!.toStringAsFixed(1),
                                    style: theme.textTheme.headlineLarge?.copyWith(
                                      color: _categoryColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _category,
                                    style: TextStyle(
                                      color: _categoryColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          // BMI 刻度条
                          _buildBMIScale(),
                          const SizedBox(height: 20),
                          // 健康建议
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _categoryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.lightbulb_outline, color: _categoryColor),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _advice,
                                    style: TextStyle(color: _categoryColor.withOpacity(0.8)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                
                // 健康体重范围
                if (healthyRange != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.favorite_outline, color: theme.colorScheme.primary),
                              const SizedBox(width: 8),
                              Text('健康体重范围', style: theme.textTheme.titleMedium),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '根据您的身高，健康体重范围为：',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${healthyRange['min']!.toStringAsFixed(1)} kg',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                                const Text('  ~  ', style: TextStyle(fontSize: 18)),
                                Text(
                                  '${healthyRange['max']!.toStringAsFixed(1)} kg',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                
                const SizedBox(height: 20),
                
                // BMI 分类说明
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.info_outline, color: theme.colorScheme.primary),
                            const SizedBox(width: 8),
                            Text('BMI分类标准（中国）', style: theme.textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ..._bmiCategories.map((cat) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: cat['color'],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  cat['label'],
                                  style: TextStyle(
                                    color: cat['color'],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                cat['max'] == 100 
                                  ? 'BMI ≥ ${cat['min']}'
                                  : 'BMI ${cat['min']} ~ ${cat['max']}',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        )),
                        const SizedBox(height: 12),
                        Text(
                          '注：BMI仅供参考，实际健康状况还需结合体脂率、肌肉量等因素综合评估。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBMIScale() {
    return Column(
      children: [
        Row(
          children: _bmiCategories.map((cat) {
            final isActive = _category == cat['label'];
            return Expanded(
              child: Container(
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: isActive ? cat['color'] : cat['color'].withOpacity(0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('18.5', style: TextStyle(fontSize: 10)),
            Text('24', style: TextStyle(fontSize: 10)),
            Text('28', style: TextStyle(fontSize: 10)),
            Text('32', style: TextStyle(fontSize: 10)),
          ],
        ),
      ],
    );
  }
}
