import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tools/services/proxy_api_service.dart';

class TranslateWidget extends StatefulWidget {
  final double opacity;

  const TranslateWidget({
    super.key,
    this.opacity = 0.9,
  });

  @override
  State<TranslateWidget> createState() => _TranslateWidgetState();
}

class _TranslateWidgetState extends State<TranslateWidget> {
  final TextEditingController _inputController = TextEditingController();

  final Map<String, String> _commonLanguages = const {
    'auto': '自动',
    'zh': '中文',
    'en': '英语',
    'jp': '日语',
    'kor': '韩语',
    'fra': '法语',
    'spa': '西语',
    'ru': '俄语',
    'de': '德语',
    'it': '意语',
  };

  String _result = '';
  String _fromLang = 'auto';
  String _toLang = 'zh';
  bool _isLoading = false;

  Future<void> _translate() async {
    final query = _inputController.text.trim();
    if (query.isEmpty) {
      setState(() => _result = '请输入要翻译的文本');
      return;
    }

    setState(() {
      _isLoading = true;
      _result = '';
    });

    try {
      final response = await ProxyApiService.instance.translate(
        query: query,
        from: _fromLang,
        to: _toLang,
      );

      if (!mounted) {
        return;
      }

      setState(() => _result = response.result);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() => _result = '翻译失败: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _swapLanguages() {
    if (_fromLang == 'auto') {
      return;
    }

    setState(() {
      final temp = _fromLang;
      _fromLang = _toLang;
      _toLang = temp;
    });
  }

  Future<void> _copyResult() async {
    if (_result.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: _result));
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已复制到剪贴板'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(widget.opacity * 0.69),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.purple.withOpacity(0.1),
                  Colors.blue.withOpacity(0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.translate,
                        color: Colors.purple.shade300,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '翻译',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildLanguageDropdown(
                          value: _fromLang,
                          options: _commonLanguages,
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _fromLang = value);
                            }
                          },
                        ),
                      ),
                      IconButton(
                        onPressed: _swapLanguages,
                        icon:
                            const Icon(Icons.swap_horiz, color: Colors.white70),
                      ),
                      Expanded(
                        child: _buildLanguageDropdown(
                          value: _toLang,
                          options: Map.fromEntries(
                            _commonLanguages.entries.where(
                              (entry) => entry.key != 'auto',
                            ),
                          ),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _toLang = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: TextField(
                      controller: _inputController,
                      maxLines: 4,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: '输入要翻译的文本...',
                        hintStyle: TextStyle(color: Colors.white54),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isLoading ? null : _translate,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.translate),
                      label: Text(_isLoading ? '翻译中...' : '翻译'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '结果',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            IconButton(
                              onPressed: _copyResult,
                              icon:
                                  const Icon(Icons.copy, color: Colors.white70),
                              tooltip: '复制',
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          _result.isEmpty ? '翻译结果将显示在这里' : _result,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageDropdown({
    required String value,
    required Map<String, String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          isDense: true,
          dropdownColor: Colors.grey.shade900,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          items: options.entries
              .map(
                (entry) => DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }
}
