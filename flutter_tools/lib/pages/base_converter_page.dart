import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BaseConverterPage extends StatefulWidget {
  const BaseConverterPage({super.key});

  @override
  State<BaseConverterPage> createState() => _BaseConverterPageState();
}

class _BaseConverterPageState extends State<BaseConverterPage> {
  final TextEditingController _binaryController = TextEditingController();
  final TextEditingController _octalController = TextEditingController();
  final TextEditingController _decimalController = TextEditingController();
  final TextEditingController _hexController = TextEditingController();

  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _decimalController.text = '0';
    _updateAllFields(10, '0');
  }

  void _updateAllFields(int sourceBase, String value) {
    if (_isUpdating) return;
    _isUpdating = true;

    try {
      if (value.isEmpty) value = '0';
      
      // 转换为十进制
      int decimalValue = int.parse(value, radix: sourceBase);
      
      // 更新所有字段
      if (sourceBase != 2) {
        _binaryController.text = decimalValue.toRadixString(2).toUpperCase();
      }
      if (sourceBase != 8) {
        _octalController.text = decimalValue.toRadixString(8).toUpperCase();
      }
      if (sourceBase != 10) {
        _decimalController.text = decimalValue.toString();
      }
      if (sourceBase != 16) {
        _hexController.text = decimalValue.toRadixString(16).toUpperCase();
      }
    } catch (e) {
      // 无效输入，不更新
    }

    _isUpdating = false;
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制 $label')),
    );
  }

  void _clear() {
    setState(() {
      _binaryController.text = '0';
      _octalController.text = '0';
      _decimalController.text = '0';
      _hexController.text = '0';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('进制转换'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: _clear,
            tooltip: '清空',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 说明卡片
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    Icons.calculate_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '支持二进制、八进制、十进制、十六进制互转',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 二进制
          _buildBaseCard(
            theme,
            title: '二进制 (Binary)',
            subtitle: '基数: 2 | 字符: 0-1',
            controller: _binaryController,
            base: 2,
            regex: r'^[01]*$',
            icon: Icons.looks_two_outlined,
            color: Colors.blue,
          ),
          const SizedBox(height: 16),
          
          // 八进制
          _buildBaseCard(
            theme,
            title: '八进制 (Octal)',
            subtitle: '基数: 8 | 字符: 0-7',
            controller: _octalController,
            base: 8,
            regex: r'^[0-7]*$',
            icon: Icons.filter_8_outlined,
            color: Colors.green,
          ),
          const SizedBox(height: 16),
          
          // 十进制
          _buildBaseCard(
            theme,
            title: '十进制 (Decimal)',
            subtitle: '基数: 10 | 字符: 0-9',
            controller: _decimalController,
            base: 10,
            regex: r'^\d*$',
            icon: Icons.dialpad_outlined,
            color: Colors.orange,
          ),
          const SizedBox(height: 16),
          
          // 十六进制
          _buildBaseCard(
            theme,
            title: '十六进制 (Hexadecimal)',
            subtitle: '基数: 16 | 字符: 0-9, A-F',
            controller: _hexController,
            base: 16,
            regex: r'^[0-9A-Fa-f]*$',
            icon: Icons.hexagon_outlined,
            color: Colors.purple,
          ),
          const SizedBox(height: 16),
          
          // 快捷输入
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('常用数值', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      '0', '1', '8', '10', '16', '32', '64', 
                      '100', '128', '255', '256', '512', '1024'
                    ].map((value) {
                      return ActionChip(
                        label: Text(value),
                        onPressed: () {
                          _decimalController.text = value;
                          _updateAllFields(10, value);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBaseCard(
    ThemeData theme, {
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required int base,
    required String regex,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 20),
                  onPressed: () => _copyToClipboard(controller.text, title),
                  tooltip: '复制',
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: '输入$title...',
                filled: true,
                fillColor: color.withOpacity(0.05),
              ),
              style: const TextStyle(
                fontSize: 18,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w500,
              ),
              onChanged: (value) => _updateAllFields(base, value),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(regex)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _binaryController.dispose();
    _octalController.dispose();
    _decimalController.dispose();
    _hexController.dispose();
    super.dispose();
  }
}
