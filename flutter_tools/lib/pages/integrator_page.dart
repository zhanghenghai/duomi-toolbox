import 'dart:math' as math;
import 'package:flutter/material.dart';

class IntegratorPage extends StatefulWidget {
  const IntegratorPage({super.key});

  @override
  State<IntegratorPage> createState() => _IntegratorPageState();
}

class _IntegratorPageState extends State<IntegratorPage> {
  final TextEditingController _functionController = TextEditingController();
  final TextEditingController _lowerBoundController = TextEditingController();
  final TextEditingController _upperBoundController = TextEditingController();
  
  String _result = '';
  String _method = 'simpson';
  int _steps = 1000;
  bool _isCalculating = false;

  // 预定义的常用函数
  final List<String> _commonFunctions = [
    'x^2',
    'x^3',
    'sin(x)',
    'cos(x)',
    'exp(x)',
    '1/x',
    'sqrt(x)',
    'ln(x)',
  ];

  // 解析并计算表达式
  double _evaluateExpression(String expr, double x) {
    try {
      // 替换常用数学符号
      String processedExpr = expr.toLowerCase()
          .replaceAll(' ', '')
          .replaceAll('π', math.pi.toString())
          .replaceAll('pi', math.pi.toString())
          .replaceAll('e', math.e.toString());
      
      // 处理幂运算 x^n
      final powerPattern = RegExp(r'x\^(\d+\.?\d*)');
      processedExpr = processedExpr.replaceAllMapped(powerPattern, (match) {
        final exponent = double.parse(match.group(1)!);
        return 'pow($x, $exponent)';
      });
      
      // 替换 x 为实际值
      processedExpr = processedExpr.replaceAll('x', x.toString());
      
      // 处理数学函数
      processedExpr = processedExpr
          .replaceAllMapped(RegExp(r'sin\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.sin(arg).toString();
          })
          .replaceAllMapped(RegExp(r'cos\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.cos(arg).toString();
          })
          .replaceAllMapped(RegExp(r'tan\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.tan(arg).toString();
          })
          .replaceAllMapped(RegExp(r'exp\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.exp(arg).toString();
          })
          .replaceAllMapped(RegExp(r'ln\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.log(arg).toString();
          })
          .replaceAllMapped(RegExp(r'log\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.log(arg).toString();
          })
          .replaceAllMapped(RegExp(r'sqrt\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return math.sqrt(arg).toString();
          })
          .replaceAllMapped(RegExp(r'abs\(([^)]+)\)'), (match) {
            final arg = _evaluateSimple(match.group(1)!);
            return arg.abs().toString();
          })
          .replaceAllMapped(RegExp(r'pow\(([^,]+),([^)]+)\)'), (match) {
            final base = _evaluateSimple(match.group(1)!);
            final exp = _evaluateSimple(match.group(2)!);
            return math.pow(base, exp).toString();
          });
      
      return _evaluateSimple(processedExpr);
    } catch (e) {
      throw Exception('表达式计算错误: $e');
    }
  }

  // 简单表达式求值（四则运算）
  double _evaluateSimple(String expr) {
    expr = expr.trim();
    
    // 处理括号
    while (expr.contains('(')) {
      final start = expr.lastIndexOf('(');
      final end = expr.indexOf(')', start);
      if (end == -1) throw Exception('括号不匹配');
      
      final subExpr = expr.substring(start + 1, end);
      final result = _evaluateSimple(subExpr);
      expr = expr.substring(0, start) + result.toString() + expr.substring(end + 1);
    }
    
    // 处理加减法
    for (int i = expr.length - 1; i >= 0; i--) {
      if ((expr[i] == '+' || expr[i] == '-') && i > 0 && !_isOperator(expr[i - 1])) {
        final left = _evaluateSimple(expr.substring(0, i));
        final right = _evaluateSimple(expr.substring(i + 1));
        return expr[i] == '+' ? left + right : left - right;
      }
    }
    
    // 处理乘除法
    for (int i = expr.length - 1; i >= 0; i--) {
      if ((expr[i] == '*' || expr[i] == '/') && i > 0) {
        final left = _evaluateSimple(expr.substring(0, i));
        final right = _evaluateSimple(expr.substring(i + 1));
        return expr[i] == '*' ? left * right : left / right;
      }
    }
    
    return double.parse(expr);
  }

  bool _isOperator(String char) {
    return char == '+' || char == '-' || char == '*' || char == '/';
  }

  // 辛普森法则数值积分
  double _simpsonIntegration(String function, double a, double b, int n) {
    if (n % 2 != 0) n++; // 确保 n 是偶数
    
    final h = (b - a) / n;
    double sum = _evaluateExpression(function, a) + _evaluateExpression(function, b);
    
    for (int i = 1; i < n; i++) {
      final x = a + i * h;
      final factor = i % 2 == 0 ? 2 : 4;
      sum += factor * _evaluateExpression(function, x);
    }
    
    return (h / 3) * sum;
  }

  // 梯形法则数值积分
  double _trapezoidalIntegration(String function, double a, double b, int n) {
    final h = (b - a) / n;
    double sum = (_evaluateExpression(function, a) + _evaluateExpression(function, b)) / 2;
    
    for (int i = 1; i < n; i++) {
      final x = a + i * h;
      sum += _evaluateExpression(function, x);
    }
    
    return h * sum;
  }

  // 执行积分计算
  void _calculate() async {
    final function = _functionController.text.trim();
    final lowerStr = _lowerBoundController.text.trim();
    final upperStr = _upperBoundController.text.trim();
    
    if (function.isEmpty) {
      _showError('请输入函数表达式');
      return;
    }
    
    if (lowerStr.isEmpty || upperStr.isEmpty) {
      _showError('请输入积分上下限');
      return;
    }
    
    setState(() {
      _isCalculating = true;
      _result = '';
    });
    
    try {
      final lower = double.parse(lowerStr);
      final upper = double.parse(upperStr);
      
      if (lower >= upper) {
        _showError('下限必须小于上限');
        setState(() => _isCalculating = false);
        return;
      }
      
      // 执行积分计算
      final result = _method == 'simpson'
          ? _simpsonIntegration(function, lower, upper, _steps)
          : _trapezoidalIntegration(function, lower, upper, _steps);
      
      setState(() {
        _result = result.toStringAsFixed(6);
        _isCalculating = false;
      });
    } catch (e) {
      _showError('计算失败: $e');
      setState(() => _isCalculating = false);
    }
  }

  void _showError(String message) {
    setState(() => _result = '❌ $message');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('积分器'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 说明卡片
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: theme.colorScheme.onPrimaryContainer),
                      const SizedBox(width: 8),
                      Text(
                        '数值积分计算器',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '支持函数: sin, cos, tan, exp, ln, sqrt, abs\n运算符: +, -, *, /, ^\n常量: π, e',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 函数输入
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('函数表达式 f(x)', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _functionController,
                    decoration: const InputDecoration(
                      hintText: '例如: x^2 或 sin(x)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.functions),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('常用函数', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _commonFunctions.map((func) {
                      return ActionChip(
                        label: Text(func),
                        onPressed: () {
                          _functionController.text = func;
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 积分上下限
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('积分区间', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _lowerBoundController,
                          decoration: const InputDecoration(
                            labelText: '下限 a',
                            border: OutlineInputBorder(),
                            hintText: '0',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('→', style: TextStyle(fontSize: 24)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _upperBoundController,
                          decoration: const InputDecoration(
                            labelText: '上限 b',
                            border: OutlineInputBorder(),
                            hintText: '1',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 计算方法选择
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('计算方法', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('辛普森法则'),
                          subtitle: const Text('高精度'),
                          value: 'simpson',
                          groupValue: _method,
                          onChanged: (value) => setState(() => _method = value!),
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('梯形法则'),
                          subtitle: const Text('快速'),
                          value: 'trapezoidal',
                          groupValue: _method,
                          onChanged: (value) => setState(() => _method = value!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('步数: $_steps', style: theme.textTheme.bodySmall),
                      Expanded(
                        child: Slider(
                          value: _steps.toDouble(),
                          min: 100,
                          max: 10000,
                          divisions: 99,
                          label: _steps.toString(),
                          onChanged: (value) => setState(() => _steps = value.toInt()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 计算按钮
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _isCalculating ? null : _calculate,
              icon: _isCalculating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.calculate),
              label: Text(_isCalculating ? '计算中...' : '计算积分'),
            ),
          ),
          const SizedBox(height: 16),
          
          // 结果显示
          if (_result.isNotEmpty)
            Card(
              color: _result.startsWith('❌')
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _result.startsWith('❌') ? Icons.error_outline : Icons.check_circle_outline,
                          color: _result.startsWith('❌')
                              ? theme.colorScheme.onErrorContainer
                              : theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _result.startsWith('❌') ? '计算错误' : '积分结果',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _result.startsWith('❌')
                                ? theme.colorScheme.onErrorContainer
                                : theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!_result.startsWith('❌')) ...[
                      Text(
                        '∫ f(x) dx ≈',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _result,
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ] else
                      Text(
                        _result,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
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
    _functionController.dispose();
    _lowerBoundController.dispose();
    _upperBoundController.dispose();
    super.dispose();
  }
}
