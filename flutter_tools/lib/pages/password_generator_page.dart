import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';

class PasswordGeneratorPage extends StatefulWidget {
  const PasswordGeneratorPage({super.key});

  @override
  State<PasswordGeneratorPage> createState() => _PasswordGeneratorPageState();
}

class _PasswordGeneratorPageState extends State<PasswordGeneratorPage> {
  String _generatedPassword = '';
  double _length = 16;
  bool _includeUppercase = true;
  bool _includeLowercase = true;
  bool _includeNumbers = true;
  bool _includeSymbols = true;
  bool _avoidAmbiguous = false;
  final List<String> _passwordHistory = [];

  static const String _uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _lowercase = 'abcdefghijklmnopqrstuvwxyz';
  static const String _numbers = '0123456789';
  static const String _symbols = '!@#\$%^&*()_+-=[]{}|;:,.<>?';
  static const String _ambiguous = 'il1Lo0O';

  @override
  void initState() {
    super.initState();
    _generatePassword();
  }

  void _generatePassword() {
    if (!_includeUppercase && !_includeLowercase && !_includeNumbers && !_includeSymbols) {
      setState(() {
        _generatedPassword = '请至少选择一种字符类型';
      });
      return;
    }

    String chars = '';
    if (_includeUppercase) chars += _uppercase;
    if (_includeLowercase) chars += _lowercase;
    if (_includeNumbers) chars += _numbers;
    if (_includeSymbols) chars += _symbols;

    if (_avoidAmbiguous) {
      for (var char in _ambiguous.split('')) {
        chars = chars.replaceAll(char, '');
      }
    }

    final random = Random.secure();
    String password = '';
    
    // 确保至少包含每种选中的字符类型
    List<String> requiredChars = [];
    if (_includeUppercase) requiredChars.add(_uppercase[random.nextInt(_uppercase.length)]);
    if (_includeLowercase) requiredChars.add(_lowercase[random.nextInt(_lowercase.length)]);
    if (_includeNumbers) requiredChars.add(_numbers[random.nextInt(_numbers.length)]);
    if (_includeSymbols) requiredChars.add(_symbols[random.nextInt(_symbols.length)]);

    // 生成剩余的随机字符
    for (int i = requiredChars.length; i < _length.toInt(); i++) {
      password += chars[random.nextInt(chars.length)];
    }

    // 将必需字符插入到随机位置
    for (var char in requiredChars) {
      int pos = random.nextInt(password.length + 1);
      password = password.substring(0, pos) + char + password.substring(pos);
    }

    // 如果长度超过限制，截取
    if (password.length > _length.toInt()) {
      password = password.substring(0, _length.toInt());
    }

    setState(() {
      _generatedPassword = password;
      if (_passwordHistory.length >= 20) {
        _passwordHistory.removeAt(0);
      }
      _passwordHistory.add(password);
    });
  }

  double _calculatePasswordStrength() {
    if (_generatedPassword.isEmpty || _generatedPassword == '请至少选择一种字符类型') {
      return 0;
    }

    double strength = 0;
    int charSetSize = 0;

    if (_includeUppercase) charSetSize += 26;
    if (_includeLowercase) charSetSize += 26;
    if (_includeNumbers) charSetSize += 10;
    if (_includeSymbols) charSetSize += _symbols.length;

    // 基于长度和字符集大小计算强度
    double entropy = _length * (charSetSize > 0 ? (log(charSetSize) / ln2) : 0);
    
    if (entropy < 40) {
      strength = 0.25;
    } else if (entropy < 60) {
      strength = 0.5;
    } else if (entropy < 80) {
      strength = 0.75;
    } else {
      strength = 1.0;
    }

    return strength;
  }

  String _getStrengthText() {
    double strength = _calculatePasswordStrength();
    if (strength <= 0.25) return '弱';
    if (strength <= 0.5) return '中等';
    if (strength <= 0.75) return '强';
    return '非常强';
  }

  Color _getStrengthColor() {
    double strength = _calculatePasswordStrength();
    if (strength <= 0.25) return Colors.red;
    if (strength <= 0.5) return Colors.orange;
    if (strength <= 0.75) return Colors.blue;
    return Colors.green;
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strength = _calculatePasswordStrength();

    return Scaffold(
      appBar: AppBar(
        title: const Text('密码生成器'),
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
                  content: const Text(
                    '1. 调整密码长度\n'
                    '2. 选择要包含的字符类型\n'
                    '3. 点击"生成"按钮生成新密码\n'
                    '4. 点击密码可复制到剪贴板\n'
                    '5. 在历史记录中查看之前生成的密码',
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
      body: Row(
        children: [
          // 左侧配置区
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 生成的密码显示区
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('生成的密码', style: theme.textTheme.titleMedium),
                              Text(
                                _getStrengthText(),
                                style: TextStyle(
                                  color: _getStrengthColor(),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: SelectableText(
                                    _generatedPassword,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy),
                                  onPressed: () => _copyToClipboard(_generatedPassword),
                                  tooltip: '复制',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: strength,
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                            color: _getStrengthColor(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 密码长度设置
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('密码长度', style: theme.textTheme.titleMedium),
                              Text(
                                _length.toInt().toString(),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _length,
                            min: 4,
                            max: 64,
                            divisions: 60,
                            label: _length.toInt().toString(),
                            onChanged: (value) {
                              setState(() {
                                _length = value;
                              });
                            },
                            onChangeEnd: (value) => _generatePassword(),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('4', style: theme.textTheme.bodySmall),
                              Text('64', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 字符类型选择
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('字符类型', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          CheckboxListTile(
                            title: const Text('大写字母 (A-Z)'),
                            subtitle: const Text(_uppercase, style: TextStyle(fontFamily: 'monospace')),
                            value: _includeUppercase,
                            onChanged: (value) {
                              setState(() {
                                _includeUppercase = value!;
                              });
                              _generatePassword();
                            },
                          ),
                          CheckboxListTile(
                            title: const Text('小写字母 (a-z)'),
                            subtitle: const Text(_lowercase, style: TextStyle(fontFamily: 'monospace')),
                            value: _includeLowercase,
                            onChanged: (value) {
                              setState(() {
                                _includeLowercase = value!;
                              });
                              _generatePassword();
                            },
                          ),
                          CheckboxListTile(
                            title: const Text('数字 (0-9)'),
                            subtitle: const Text(_numbers, style: TextStyle(fontFamily: 'monospace')),
                            value: _includeNumbers,
                            onChanged: (value) {
                              setState(() {
                                _includeNumbers = value!;
                              });
                              _generatePassword();
                            },
                          ),
                          CheckboxListTile(
                            title: const Text('特殊符号'),
                            subtitle: const Text(_symbols, style: TextStyle(fontFamily: 'monospace')),
                            value: _includeSymbols,
                            onChanged: (value) {
                              setState(() {
                                _includeSymbols = value!;
                              });
                              _generatePassword();
                            },
                          ),
                          const Divider(),
                          CheckboxListTile(
                            title: const Text('避免混淆字符'),
                            subtitle: Text('排除: $_ambiguous', style: theme.textTheme.bodySmall),
                            value: _avoidAmbiguous,
                            onChanged: (value) {
                              setState(() {
                                _avoidAmbiguous = value!;
                              });
                              _generatePassword();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 生成按钮
                  FilledButton.icon(
                    onPressed: _generatePassword,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新生成'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 右侧历史记录区
          Container(
            width: 300,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('历史记录', style: theme.textTheme.titleMedium),
                      TextButton(
                        onPressed: _passwordHistory.isEmpty
                            ? null
                            : () {
                                setState(() {
                                  _passwordHistory.clear();
                                });
                              },
                        child: const Text('清空'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _passwordHistory.isEmpty
                      ? Center(
                          child: Text(
                            '暂无历史记录',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          itemCount: _passwordHistory.length,
                          reverse: true,
                          itemBuilder: (context, index) {
                            final password = _passwordHistory[_passwordHistory.length - 1 - index];
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: ListTile(
                                dense: true,
                                title: Text(
                                  password,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.copy, size: 18),
                                  onPressed: () => _copyToClipboard(password),
                                ),
                                onTap: () => _copyToClipboard(password),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
