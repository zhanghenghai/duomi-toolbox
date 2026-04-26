import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CurrencyConverterPage extends StatefulWidget {
  const CurrencyConverterPage({super.key});

  @override
  State<CurrencyConverterPage> createState() => _CurrencyConverterPageState();
}

class _CurrencyConverterPageState extends State<CurrencyConverterPage> {
  String _fromCurrency = 'CNY';
  String _toCurrency = 'USD';
  final TextEditingController _inputController = TextEditingController();
  String _result = '';

  // 货币信息（代码、名称、符号）
  final Map<String, Map<String, String>> _currencies = {
    'CNY': {'name': '人民币', 'symbol': '¥'},
    'USD': {'name': '美元', 'symbol': '\$'},
    'EUR': {'name': '欧元', 'symbol': '€'},
    'GBP': {'name': '英镑', 'symbol': '£'},
    'JPY': {'name': '日元', 'symbol': '¥'},
    'HKD': {'name': '港币', 'symbol': 'HK\$'},
    'KRW': {'name': '韩元', 'symbol': '₩'},
    'AUD': {'name': '澳元', 'symbol': 'A\$'},
    'CAD': {'name': '加元', 'symbol': 'C\$'},
    'SGD': {'name': '新加坡元', 'symbol': 'S\$'},
    'TWD': {'name': '新台币', 'symbol': 'NT\$'},
    'THB': {'name': '泰铢', 'symbol': '฿'},
    'MYR': {'name': '马来西亚林吉特', 'symbol': 'RM'},
    'RUB': {'name': '卢布', 'symbol': '₽'},
    'CHF': {'name': '瑞士法郎', 'symbol': 'Fr'},
    'INR': {'name': '印度卢比', 'symbol': '₹'},
  };

  // 汇率（相对于人民币CNY的汇率）
  // 注意：这些是示例汇率，实际使用时应该定期更新
  final Map<String, double> _exchangeRates = {
    'CNY': 1.0,
    'USD': 0.1382,      // 1 CNY = 0.1382 USD
    'EUR': 0.1287,      // 1 CNY = 0.1287 EUR
    'GBP': 0.1096,      // 1 CNY = 0.1096 GBP
    'JPY': 21.15,       // 1 CNY = 21.15 JPY
    'HKD': 1.0771,      // 1 CNY = 1.0771 HKD
    'KRW': 188.42,      // 1 CNY = 188.42 KRW
    'AUD': 0.2123,      // 1 CNY = 0.2123 AUD
    'CAD': 0.1931,      // 1 CNY = 0.1931 CAD
    'SGD': 0.1856,      // 1 CNY = 0.1856 SGD
    'TWD': 4.4628,      // 1 CNY = 4.4628 TWD
    'THB': 4.7895,      // 1 CNY = 4.7895 THB
    'MYR': 0.6183,      // 1 CNY = 0.6183 MYR
    'RUB': 13.45,       // 1 CNY = 13.45 RUB
    'CHF': 0.1223,      // 1 CNY = 0.1223 CHF
    'INR': 11.58,       // 1 CNY = 11.58 INR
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
      
      // 先转换到CNY（基准货币），再转换到目标货币
      final fromRate = _exchangeRates[_fromCurrency]!;
      final toRate = _exchangeRates[_toCurrency]!;
      
      final cnyAmount = value / fromRate;
      final result = cnyAmount * toRate;

      setState(() {
        _result = _formatResult(result);
      });
    } catch (e) {
      setState(() => _result = '输入错误');
    }
  }

  String _formatResult(double result) {
    if (result.abs() < 0.01 && result != 0) {
      return result.toStringAsFixed(6).replaceAll(RegExp(r'0*$'), '').replaceAll(RegExp(r'\.$'), '');
    } else {
      return result.toStringAsFixed(2);
    }
  }

  void _swapCurrencies() {
    setState(() {
      final temp = _fromCurrency;
      _fromCurrency = _toCurrency;
      _toCurrency = temp;
      _convert();
    });
  }

  void _editExchangeRate(String currency) {
    final controller = TextEditingController(
      text: _exchangeRates[currency].toString(),
    );
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('编辑 $currency 汇率'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('当前: 1 CNY = ${_exchangeRates[currency]} $currency'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '汇率',
                hintText: '输入新汇率',
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final newRate = double.tryParse(controller.text);
              if (newRate != null && newRate > 0) {
                setState(() {
                  _exchangeRates[currency] = newRate;
                  _convert();
                });
              }
              Navigator.pop(context);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('汇率转换'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('关于汇率'),
                  content: const Text(
                    '汇率数据为示例数据，仅供参考。\n\n'
                    '您可以点击汇率卡片来手动更新汇率。\n\n'
                    '建议使用前查询最新汇率并更新。',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('知道了'),
                    ),
                  ],
                ),
              );
            },
            tooltip: '关于',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 提示卡片
          Card(
            color: theme.colorScheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    Icons.currency_exchange,
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '点击汇率卡片可手动更新汇率',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onTertiaryContainer,
                      ),
                    ),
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
                            hintText: '输入金额',
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest,
                            prefixText: _currencies[_fromCurrency]!['symbol'],
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _fromCurrency,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            isDense: true,
                          ),
                          items: _currencies.keys.map((code) {
                            return DropdownMenuItem(
                              value: code,
                              child: Text(
                                code,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _fromCurrency = value!;
                              _convert();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 汇率显示
                  InkWell(
                    onTap: () => _editExchangeRate(_fromCurrency),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '1 CNY = ${_exchangeRates[_fromCurrency]} $_fromCurrency',
                            style: theme.textTheme.bodySmall,
                          ),
                          Icon(Icons.edit, size: 16, color: theme.colorScheme.primary),
                        ],
                      ),
                    ),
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
                onPressed: _swapCurrencies,
                icon: const Icon(Icons.swap_vert),
                iconSize: 32,
                tooltip: '交换货币',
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
                          child: Row(
                            children: [
                              Text(
                                _currencies[_toCurrency]!['symbol']!,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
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
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _toCurrency,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            isDense: true,
                          ),
                          items: _currencies.keys.map((code) {
                            return DropdownMenuItem(
                              value: code,
                              child: Text(
                                code,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _toCurrency = value!;
                              _convert();
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 汇率显示
                  InkWell(
                    onTap: () => _editExchangeRate(_toCurrency),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '1 CNY = ${_exchangeRates[_toCurrency]} $_toCurrency',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          Icon(Icons.edit, size: 16, color: theme.colorScheme.onPrimaryContainer),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // 结果详情
          if (_result.isNotEmpty && _result != '输入错误') ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calculate, size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('换算详情', style: theme.textTheme.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildConversionDetail(theme),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            final text = '${_inputController.text} $_fromCurrency = $_result $_toCurrency';
                            Clipboard.setData(ClipboardData(text: text));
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
          
          // 常用货币快捷列表
          const SizedBox(height: 16),
          Text('常用货币', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['USD', 'EUR', 'GBP', 'JPY', 'HKD', 'KRW'].map((code) {
              return ActionChip(
                avatar: Text(_currencies[code]!['symbol']!),
                label: Text(code),
                onPressed: () {
                  setState(() {
                    if (_fromCurrency != code) {
                      _toCurrency = code;
                    } else {
                      _fromCurrency = code;
                    }
                    _convert();
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildConversionDetail(ThemeData theme) {
    final fromRate = _exchangeRates[_fromCurrency]!;
    final toRate = _exchangeRates[_toCurrency]!;
    final directRate = toRate / fromRate;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_inputController.text} $_fromCurrency = $_result $_toCurrency',
          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          '汇率: 1 $_fromCurrency = ${directRate.toStringAsFixed(6)} $_toCurrency',
          style: theme.textTheme.bodySmall,
        ),
        Text(
          '逆汇率: 1 $_toCurrency = ${(1 / directRate).toStringAsFixed(6)} $_fromCurrency',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }
}
