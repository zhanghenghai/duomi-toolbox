import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;

class MortgageCalculatorPage extends StatefulWidget {
  const MortgageCalculatorPage({super.key});

  @override
  State<MortgageCalculatorPage> createState() => _MortgageCalculatorPageState();
}

class _MortgageCalculatorPageState extends State<MortgageCalculatorPage> {
  final TextEditingController _loanAmountController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  
  String _paymentType = '等额本息'; // 等额本息 或 等额本金
  bool _hasCalculated = false;
  
  // 计算结果
  double _monthlyPayment = 0;
  double _totalPayment = 0;
  double _totalInterest = 0;
  double _firstMonthPayment = 0;
  double _lastMonthPayment = 0;

  void _calculate() {
    final loanAmount = double.tryParse(_loanAmountController.text);
    final years = int.tryParse(_yearController.text);
    final annualRate = double.tryParse(_rateController.text);

    if (loanAmount == null || loanAmount <= 0) {
      _showError('请输入有效的贷款总额');
      return;
    }
    if (years == null || years <= 0 || years > 30) {
      _showError('贷款年限应在1-30年之间');
      return;
    }
    if (annualRate == null || annualRate <= 0 || annualRate > 20) {
      _showError('年利率应在0-20%之间');
      return;
    }

    final months = years * 12;
    final monthlyRate = annualRate / 100 / 12;

    if (_paymentType == '等额本息') {
      _calculateEqualPayment(loanAmount, months, monthlyRate);
    } else {
      _calculateEqualPrincipal(loanAmount, months, monthlyRate);
    }

    setState(() {
      _hasCalculated = true;
    });
  }

  // 等额本息计算
  void _calculateEqualPayment(double loanAmount, int months, double monthlyRate) {
    // 月供 = 贷款本金 × [月利率 × (1+月利率)^还款月数] ÷ [(1+月利率)^还款月数 - 1]
    final temp = math.pow(1 + monthlyRate, months);
    _monthlyPayment = loanAmount * monthlyRate * temp / (temp - 1);
    _totalPayment = _monthlyPayment * months;
    _totalInterest = _totalPayment - loanAmount;
    _firstMonthPayment = _monthlyPayment;
    _lastMonthPayment = _monthlyPayment;
  }

  // 等额本金计算
  void _calculateEqualPrincipal(double loanAmount, int months, double monthlyRate) {
    final monthlyPrincipal = loanAmount / months;
    
    // 首月月供 = 每月本金 + 贷款本金 × 月利率
    _firstMonthPayment = monthlyPrincipal + loanAmount * monthlyRate;
    
    // 末月月供 = 每月本金 + 每月本金 × 月利率
    _lastMonthPayment = monthlyPrincipal + monthlyPrincipal * monthlyRate;
    
    // 总利息 = (还款月数 + 1) × 贷款本金 × 月利率 ÷ 2
    _totalInterest = (months + 1) * loanAmount * monthlyRate / 2;
    _totalPayment = loanAmount + _totalInterest;
    
    // 平均月供
    _monthlyPayment = _totalPayment / months;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _reset() {
    setState(() {
      _loanAmountController.clear();
      _yearController.clear();
      _rateController.clear();
      _hasCalculated = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('房贷计算器'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reset,
            tooltip: '重置',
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
                    Icons.home_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '支持等额本息和等额本金两种还款方式',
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
          
          // 贷款信息输入
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('贷款信息', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 16),
                  
                  // 贷款总额
                  TextField(
                    controller: _loanAmountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '贷款总额（元）',
                      hintText: '例如：1000000',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.money),
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // 贷款年限
                  TextField(
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '贷款年限（年）',
                      hintText: '例如：30',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_today),
                      suffixText: '年',
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // 年利率
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: '年利率（%）',
                      hintText: '例如：4.9',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.percent),
                      suffixText: '%',
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // 还款方式选择
                  Text('还款方式', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('等额本息'),
                          subtitle: const Text('月供固定'),
                          value: '等额本息',
                          groupValue: _paymentType,
                          onChanged: (value) {
                            setState(() {
                              _paymentType = value!;
                              if (_hasCalculated) _calculate();
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('等额本金'),
                          subtitle: const Text('月供递减'),
                          value: '等额本金',
                          groupValue: _paymentType,
                          onChanged: (value) {
                            setState(() {
                              _paymentType = value!;
                              if (_hasCalculated) _calculate();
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
          
          // 计算按钮
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _calculate,
              icon: const Icon(Icons.calculate),
              label: const Text('开始计算'),
            ),
          ),
          const SizedBox(height: 16),
          
          // 计算结果
          if (_hasCalculated) ...[
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.assessment,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '计算结果',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // 等额本息结果
                    if (_paymentType == '等额本息') ...[
                      _buildResultRow(
                        theme,
                        '月供',
                        '¥${_monthlyPayment.toStringAsFixed(2)}',
                        isHighlight: true,
                      ),
                    ] else ...[
                      // 等额本金结果
                      _buildResultRow(
                        theme,
                        '首月月供',
                        '¥${_firstMonthPayment.toStringAsFixed(2)}',
                        isHighlight: true,
                      ),
                      const SizedBox(height: 8),
                      _buildResultRow(
                        theme,
                        '末月月供',
                        '¥${_lastMonthPayment.toStringAsFixed(2)}',
                      ),
                      const SizedBox(height: 8),
                      _buildResultRow(
                        theme,
                        '平均月供',
                        '¥${_monthlyPayment.toStringAsFixed(2)}',
                      ),
                    ],
                    const SizedBox(height: 8),
                    _buildResultRow(
                      theme,
                      '还款总额',
                      '¥${_totalPayment.toStringAsFixed(2)}',
                    ),
                    const SizedBox(height: 8),
                    _buildResultRow(
                      theme,
                      '支付利息',
                      '¥${_totalInterest.toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // 详细信息
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('贷款详情', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 12),
                    _buildDetailRow(theme, '贷款本金', '¥${_loanAmountController.text}'),
                    _buildDetailRow(theme, '贷款年限', '${_yearController.text} 年'),
                    _buildDetailRow(theme, '还款月数', '${int.parse(_yearController.text) * 12} 月'),
                    _buildDetailRow(theme, '年利率', '${_rateController.text}%'),
                    _buildDetailRow(theme, '月利率', '${(double.parse(_rateController.text) / 12).toStringAsFixed(4)}%'),
                    _buildDetailRow(theme, '还款方式', _paymentType),
                    const Divider(height: 24),
                    _buildDetailRow(
                      theme,
                      '利息占比',
                      '${(_totalInterest / _totalPayment * 100).toStringAsFixed(2)}%',
                      valueColor: theme.colorScheme.error,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // 说明卡片
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline,
                          size: 20,
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '还款方式说明',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• 等额本息：每月还款额固定，前期利息多本金少\n'
                      '• 等额本金：每月还款本金固定，月供逐月递减，总利息较少',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onTertiaryContainer,
                      ),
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

  Widget _buildResultRow(ThemeData theme, String label, String value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.onPrimaryContainer,
            fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
            fontSize: isHighlight ? 24 : 20,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(ThemeData theme, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _loanAmountController.dispose();
    _yearController.dispose();
    _rateController.dispose();
    super.dispose();
  }
}
