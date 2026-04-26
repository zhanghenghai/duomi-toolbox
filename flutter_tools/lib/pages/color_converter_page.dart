import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;

class ColorConverterPage extends StatefulWidget {
  const ColorConverterPage({super.key});

  @override
  State<ColorConverterPage> createState() => _ColorConverterPageState();
}

class _ColorConverterPageState extends State<ColorConverterPage> {
  Color _currentColor = Colors.blue;
  
  final TextEditingController _hexController = TextEditingController();
  final TextEditingController _rController = TextEditingController();
  final TextEditingController _gController = TextEditingController();
  final TextEditingController _bController = TextEditingController();
  final TextEditingController _hController = TextEditingController();
  final TextEditingController _sController = TextEditingController();
  final TextEditingController _lController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _updateAllFields();
  }

  void _updateAllFields() {
    // HEX
    _hexController.text = '#${_currentColor.value.toRadixString(16).substring(2).toUpperCase()}';
    
    // RGB
    _rController.text = _currentColor.red.toString();
    _gController.text = _currentColor.green.toString();
    _bController.text = _currentColor.blue.toString();
    
    // HSL
    final hsl = _rgbToHsl(_currentColor.red, _currentColor.green, _currentColor.blue);
    _hController.text = hsl[0].toStringAsFixed(0);
    _sController.text = hsl[1].toStringAsFixed(0);
    _lController.text = hsl[2].toStringAsFixed(0);
  }

  void _updateColorFromHex(String hex) {
    try {
      hex = hex.replaceAll('#', '');
      if (hex.length == 6) {
        final color = Color(int.parse('FF$hex', radix: 16));
        setState(() {
          _currentColor = color;
          _updateAllFields();
        });
      }
    } catch (e) {
      // 忽略无效输入
    }
  }

  void _updateColorFromRgb() {
    try {
      final r = int.tryParse(_rController.text) ?? 0;
      final g = int.tryParse(_gController.text) ?? 0;
      final b = int.tryParse(_bController.text) ?? 0;
      
      if (r >= 0 && r <= 255 && g >= 0 && g <= 255 && b >= 0 && b <= 255) {
        setState(() {
          _currentColor = Color.fromARGB(255, r, g, b);
          _updateAllFields();
        });
      }
    } catch (e) {
      // 忽略无效输入
    }
  }

  void _updateColorFromHsl() {
    try {
      final h = double.tryParse(_hController.text) ?? 0;
      final s = double.tryParse(_sController.text) ?? 0;
      final l = double.tryParse(_lController.text) ?? 0;
      
      if (h >= 0 && h <= 360 && s >= 0 && s <= 100 && l >= 0 && l <= 100) {
        final rgb = _hslToRgb(h, s, l);
        setState(() {
          _currentColor = Color.fromARGB(255, rgb[0], rgb[1], rgb[2]);
          _updateAllFields();
        });
      }
    } catch (e) {
      // 忽略无效输入
    }
  }

  List<double> _rgbToHsl(int r, int g, int b) {
    final rd = r / 255;
    final gd = g / 255;
    final bd = b / 255;
    
    final max = math.max(rd, math.max(gd, bd));
    final min = math.min(rd, math.min(gd, bd));
    final l = (max + min) / 2;
    
    if (max == min) {
      return [0, 0, l * 100];
    }
    
    final d = max - min;
    final s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    
    double h;
    if (max == rd) {
      h = ((gd - bd) / d + (gd < bd ? 6 : 0)) / 6;
    } else if (max == gd) {
      h = ((bd - rd) / d + 2) / 6;
    } else {
      h = ((rd - gd) / d + 4) / 6;
    }
    
    return [h * 360, s * 100, l * 100];
  }

  List<int> _hslToRgb(double h, double s, double l) {
    h = h / 360;
    s = s / 100;
    l = l / 100;
    
    if (s == 0) {
      final gray = (l * 255).round();
      return [gray, gray, gray];
    }
    
    final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    final p = 2 * l - q;
    
    final r = (_hueToRgb(p, q, h + 1/3) * 255).round();
    final g = (_hueToRgb(p, q, h) * 255).round();
    final b = (_hueToRgb(p, q, h - 1/3) * 255).round();
    
    return [r, g, b];
  }

  double _hueToRgb(double p, double q, double t) {
    var tn = t;
    if (tn < 0) tn += 1;
    if (tn > 1) tn -= 1;
    if (tn < 1/6) return p + (q - p) * 6 * tn;
    if (tn < 1/2) return q;
    if (tn < 2/3) return p + (q - p) * (2/3 - tn) * 6;
    return p;
  }

  Future<void> _pickColor() async {
    // 简单的颜色选择器
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择颜色'),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Colors.red,
              Colors.pink,
              Colors.purple,
              Colors.deepPurple,
              Colors.indigo,
              Colors.blue,
              Colors.lightBlue,
              Colors.cyan,
              Colors.teal,
              Colors.green,
              Colors.lightGreen,
              Colors.lime,
              Colors.yellow,
              Colors.amber,
              Colors.orange,
              Colors.deepOrange,
              Colors.brown,
              Colors.grey,
              Colors.blueGrey,
              Colors.black,
              Colors.white,
            ].map((color) {
              return InkWell(
                onTap: () {
                  setState(() {
                    _currentColor = color;
                    _updateAllFields();
                  });
                  Navigator.pop(context);
                },
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: color,
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制 $label')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('颜色转换'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 颜色预览
          Card(
            child: InkWell(
              onTap: _pickColor,
              child: Container(
                height: 200,
                decoration: BoxDecoration(
                  color: _currentColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300, width: 2),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '点击选择颜色',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // HEX
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('HEX (十六进制)', style: theme.textTheme.titleMedium),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 20),
                        onPressed: () => _copyToClipboard(_hexController.text, 'HEX'),
                        tooltip: '复制',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _hexController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '#RRGGBB',
                      prefixText: '',
                    ),
                    onChanged: _updateColorFromHex,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[#0-9A-Fa-f]')),
                      LengthLimitingTextInputFormatter(7),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // RGB
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('RGB (红绿蓝)', style: theme.textTheme.titleMedium),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 20),
                        onPressed: () => _copyToClipboard(
                          'rgb(${_rController.text}, ${_gController.text}, ${_bController.text})',
                          'RGB',
                        ),
                        tooltip: '复制',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _rController,
                          decoration: const InputDecoration(
                            labelText: 'R',
                            border: OutlineInputBorder(),
                            hintText: '0-255',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromRgb(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _gController,
                          decoration: const InputDecoration(
                            labelText: 'G',
                            border: OutlineInputBorder(),
                            hintText: '0-255',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromRgb(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _bController,
                          decoration: const InputDecoration(
                            labelText: 'B',
                            border: OutlineInputBorder(),
                            hintText: '0-255',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromRgb(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // HSL
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('HSL (色相/饱和度/亮度)', style: theme.textTheme.titleMedium),
                      IconButton(
                        icon: const Icon(Icons.copy, size: 20),
                        onPressed: () => _copyToClipboard(
                          'hsl(${_hController.text}, ${_sController.text}%, ${_lController.text}%)',
                          'HSL',
                        ),
                        tooltip: '复制',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _hController,
                          decoration: const InputDecoration(
                            labelText: 'H',
                            border: OutlineInputBorder(),
                            hintText: '0-360',
                            suffixText: '°',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromHsl(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _sController,
                          decoration: const InputDecoration(
                            labelText: 'S',
                            border: OutlineInputBorder(),
                            hintText: '0-100',
                            suffixText: '%',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromHsl(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _lController,
                          decoration: const InputDecoration(
                            labelText: 'L',
                            border: OutlineInputBorder(),
                            hintText: '0-100',
                            suffixText: '%',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _updateColorFromHsl(),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 说明
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 20,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '使用说明',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• 点击颜色预览区域选择预设颜色\n'
                    '• 在任意格式输入框修改值，其他格式自动更新\n'
                    '• 点击复制按钮复制对应格式的颜色值',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _hexController.dispose();
    _rController.dispose();
    _gController.dispose();
    _bController.dispose();
    _hController.dispose();
    _sController.dispose();
    _lController.dispose();
    super.dispose();
  }
}
