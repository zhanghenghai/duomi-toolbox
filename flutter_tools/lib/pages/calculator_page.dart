import 'package:flutter/material.dart';

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expression = '';
  String _result = '0';

  void _onPressed(String text) {
    setState(() {
      if (text == 'C') {
        _expression = '';
        _result = '0';
      } else if (text == '⌫') {
        if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
        }
      } else if (text == '=') {
        try {
          _result = _evaluate(_expression);
        } catch (e) {
          _result = 'Error';
        }
      } else {
        _expression += text;
      }
    });
  }

  String _evaluate(String expression) {
    if (expression.isEmpty) return '0';
    try {
      String exp = expression.replaceAll('×', '*').replaceAll('÷', '/');
      List<String> rpn = _shuntingYard(exp);
      double res = _evaluateRPN(rpn);
      if (res.isInfinite || res.isNaN) return 'Error';
      if (res % 1 == 0) {
        return res.toInt().toString();
      } else {
        return res.toStringAsFixed(8).replaceAll(RegExp(r"([.]*0+)(?!.*\d)"), "");
      }
    } catch (e) {
      return 'Error';
    }
  }

  List<String> _shuntingYard(String exp) {
    List<String> outputQueue = [];
    List<String> operatorStack = [];
    final RegExp tokenPattern = RegExp(r'(\d+(\.\d+)?)|([+\-*/()])');
    final matches = tokenPattern.allMatches(exp);
    for (final match in matches) {
      String token = match.group(0)!;
      if (double.tryParse(token) != null) {
        outputQueue.add(token);
      } else if (token == '(') {
        operatorStack.add(token);
      } else if (token == ')') {
        while (operatorStack.isNotEmpty && operatorStack.last != '(') {
          outputQueue.add(operatorStack.removeLast());
        }
        if (operatorStack.isNotEmpty && operatorStack.last == '(') {
          operatorStack.removeLast();
        }
      } else {
        while (operatorStack.isNotEmpty && operatorStack.last != '(' && _getPrecedence(operatorStack.last) >= _getPrecedence(token)) {
          outputQueue.add(operatorStack.removeLast());
        }
        operatorStack.add(token);
      }
    }
    while (operatorStack.isNotEmpty) {
      outputQueue.add(operatorStack.removeLast());
    }
    return outputQueue;
  }

  int _getPrecedence(String op) {
    if (op == '*' || op == '/') return 2;
    if (op == '+' || op == '-') return 1;
    return 0;
  }

  double _evaluateRPN(List<String> rpn) {
    List<double> stack = [];
    for (String token in rpn) {
      if (double.tryParse(token) != null) {
        stack.add(double.parse(token));
      } else {
        if (stack.length < 2) throw Exception('Invalid Expression');
        double b = stack.removeLast();
        double a = stack.removeLast();
        switch (token) {
          case '+': stack.add(a + b); break;
          case '-': stack.add(a - b); break;
          case '*': stack.add(a * b); break;
          case '/': if (b == 0) throw Exception('Div by zero'); stack.add(a / b); break;
        }
      }
    }
    if (stack.isEmpty) return 0;
    if (stack.length != 1) throw Exception('Invalid Expression');
    return stack.first;
  }

  Widget _buildButton(String text, {Color? color, Color? textColor}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        child: ElevatedButton(
          onPressed: () => _onPressed(text),
          style: ElevatedButton.styleFrom(
            backgroundColor: color ?? Theme.of(context).colorScheme.surfaceContainerHighest,
            foregroundColor: textColor ?? Theme.of(context).colorScheme.onSurfaceVariant,
            padding: const EdgeInsets.all(20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('计算器'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.bottomRight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _expression,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.right,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _result,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        _buildButton('C', color: theme.colorScheme.errorContainer, textColor: theme.colorScheme.onErrorContainer),
                        _buildButton('('),
                        _buildButton(')'),
                        _buildButton('÷', color: theme.colorScheme.primaryContainer, textColor: theme.colorScheme.onPrimaryContainer),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildButton('7'),
                        _buildButton('8'),
                        _buildButton('9'),
                        _buildButton('×', color: theme.colorScheme.primaryContainer, textColor: theme.colorScheme.onPrimaryContainer),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildButton('4'),
                        _buildButton('5'),
                        _buildButton('6'),
                        _buildButton('-', color: theme.colorScheme.primaryContainer, textColor: theme.colorScheme.onPrimaryContainer),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildButton('1'),
                        _buildButton('2'),
                        _buildButton('3'),
                        _buildButton('+', color: theme.colorScheme.primaryContainer, textColor: theme.colorScheme.onPrimaryContainer),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildButton('0'),
                        _buildButton('.'),
                        _buildButton('⌫'),
                        _buildButton('=', color: theme.colorScheme.primary, textColor: theme.colorScheme.onPrimary),
                      ],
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
}
