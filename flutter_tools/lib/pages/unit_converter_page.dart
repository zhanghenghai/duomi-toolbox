import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class UnitConverterPage extends StatefulWidget {
  const UnitConverterPage({super.key});

  @override
  State<UnitConverterPage> createState() => _UnitConverterPageState();
}

class _UnitConverterPageState extends State<UnitConverterPage> {
  String _selectedCategory = '长度';
  String _fromUnit = '米';
  String _toUnit = '千米';
  final TextEditingController _inputController = TextEditingController();
  String _result = '';

  // 单位类别和对应的单位
  final Map<String, List<String>> _categories = {
    '长度': ['米', '千米', '厘米', '毫米', '英寸', '英尺', '码', '英里', '海里'],
    '重量': ['千克', '克', '毫克', '吨', '磅', '盎司', '斤', '两'],
    '温度': ['摄氏度', '华氏度', '开尔文'],
    '面积': ['平方米', '平方千米', '平方厘米', '公顷', '亩', '平方英尺', '平方英里'],
    '体积': ['立方米', '升', '毫升', '立方厘米', '加仑', '品脱'],
    '速度': ['米/秒', '千米/小时', '英里/小时', '节'],
    '时间': ['秒', '分钟', '小时', '天', '周', '月', '年'],
    '数据': ['字节', 'KB', 'MB', 'GB', 'TB', 'PB'],
  };

  // 转换为基本单位的系数
  final Map<String, Map<String, double>> _conversionFactors = {
    '长度': {
      '米': 1.0,
      '千米': 1000.0,
      '厘米': 0.01,
      '毫米': 0.001,
      '英寸': 0.0254,
      '英尺': 0.3048,
      '码': 0.9144,
      '英里': 1609.344,
      '海里': 1852.0,
    },
    '重量': {
      '千克': 1.0,
      '克': 0.001,
      '毫克': 0.000001,
      '吨': 1000.0,
      '磅': 0.453592,
      '盎司': 0.0283495,
      '斤': 0.5,
      '两': 0.05,
    },
    '面积': {
      '平方米': 1.0,
      '平方千米': 1000000.0,
      '平方厘米': 0.0001,
      '公顷': 10000.0,
      '亩': 666.67,
      '平方英尺': 0.092903,
      '平方英里': 2589988.11,
    },
    '体积': {
      '立方米': 1.0,
      '升': 0.001,
      '毫升': 0.000001,
      '立方厘米': 0.000001,
      '加仑': 0.00378541,
      '品脱': 0.000473176,
    },
    '速度': {
      '米/秒': 1.0,
      '千米/小时': 0.277778,
      '英里/小时': 0.44704,
      '节': 0.514444,
    },
    '时间': {
      '秒': 1.0,
      '分钟': 60.0,
      '小时': 3600.0,
      '天': 86400.0,
      '周': 604800.0,
      '月': 2592000.0,
      '年': 31536000.0,
    },
    '数据': {
      '字节': 1.0,
      'KB': 1024.0,
      'MB': 1048576.0,
      'GB': 1073741824.0,
      'TB': 1099511627776.0,
      'PB': 1125899906842624.0,
    },
  };

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_convert);
  }

  void _convert() {
    final input = _inputController.text.trim();
    if (input.isEmpty) {
      setState(() => _result = '');
      return;
    }

    try {
      final value = double.parse(input);
      double result;

      // 温度转换需要特殊处理
      if (_selectedCategory == '温度') {
        result = _convertTemperature(value, _fromUnit, _toUnit);
      } else {
        // 其他单位转换：先转换到基本单位，再转换到目标单位
        final fromFactor = _conversionFactors[_selectedCategory]![_fromUnit]!;
        final toFactor = _conversionFactors[_selectedCategory]![_toUnit]!;
        result = (value * fromFactor) / toFactor;
      }

      setState(() {
        _result = _formatResult(result);
      });
    } catch (e) {
      setState(() => _result = '输入错误');
    }
  }

  double _convertTemperature(double value, String from, String to) {
    // 先转换到摄氏度
    double celsius;
    switch (from) {
      case '摄氏度':
        celsius = value;
        break;
      case '华氏度':
        celsius = (value - 32) * 5 / 9;
        break;
      case '开尔文':
        celsius = value - 273.15;
        break;
      default:
        celsius = value;
    }

    // 再从摄氏度转换到目标单位
    switch (to) {
      case '摄氏度':
        return celsius;
      case '华氏度':
        return celsius * 9 / 5 + 32;
      case '开尔文':
        return celsius + 273.15;
      default:
        return celsius;
    }
  }

  String _formatResult(double result) {
    if (result.abs() < 0.000001 && result != 0) {
      return result.toStringAsExponential(6);
    } else if (result.abs() > 1000000) {
      return result.toStringAsExponential(6);
    } else {
      return result.toStringAsFixed(6).replaceAll(RegExp(r'0*$'), '').replaceAll(RegExp(r'\.$'), '');
    }
  }

  void _swapUnits() {
    setState(() {
      final temp = _fromUnit;
      _fromUnit = _toUnit;
      _toUnit = temp;
      _convert();
    });
  }

  void _changeCategory(String category) {
    setState(() {
      _selectedCategory = category;
      _fromUnit = _categories[category]!.first;
      _toUnit = _categories[category]![1];
      _result = '';
      _convert();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('单位换算'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 类别选择
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('类别', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.keys.map((category) {
                      final isSelected = category == _selectedCategory;
                      return FilterChip(
                        label: Text(category),
                        selected: isSelected,
                        onSelected: (_) => _changeCategory(category),
                        selectedColor: theme.colorScheme.primaryContainer,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 输入区域
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('从', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _inputController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            hintText: '输入数值',
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\-?\d*\.?\d*')),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _fromUnit,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: _categories[_selectedCategory]!.map((unit) {
                            return DropdownMenuItem(
                              value: unit,
                              child: Text(unit, style: const TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _fromUnit = value!;
                              _convert();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // 交换按钮
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: IconButton.filled(
                onPressed: _swapUnits,
                icon: const Icon(Icons.swap_vert),
                iconSize: 32,
                tooltip: '交换单位',
              ),
            ),
          ),
          
          // 输出区域
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '到',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: theme.colorScheme.outline),
                          ),
                          child: SelectableText(
                            _result.isEmpty ? '结果' : _result,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _result.isEmpty
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _toUnit,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: _categories[_selectedCategory]!.map((unit) {
                            return DropdownMenuItem(
                              value: unit,
                              child: Text(unit, style: const TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _toUnit = value!;
                              _convert();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 常用换算快捷方式
          if (_result.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('换算结果', style: theme.textTheme.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_inputController.text} $_fromUnit = $_result $_toUnit',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _result));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('已复制到剪贴板')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('复制结果'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }
}
