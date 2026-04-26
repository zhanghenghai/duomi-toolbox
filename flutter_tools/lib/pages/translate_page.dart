import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_tools/services/proxy_api_service.dart';

class TranslatePage extends StatefulWidget {
  const TranslatePage({super.key});

  @override
  State<TranslatePage> createState() => _TranslatePageState();
}

class _TranslatePageState extends State<TranslatePage> {
  final TextEditingController _inputController = TextEditingController();

  final Map<String, String> _commonLanguages = const {
    'auto': '自动检测',
    'zh': '中文',
    'en': '英语',
    'jp': '日语',
    'kor': '韩语',
    'fra': '法语',
    'spa': '西班牙语',
    'ru': '俄语',
    'de': '德语',
    'it': '意大利语',
    'cht': '繁体中文',
  };

  late final FlutterTts _flutterTts;

  String _result = '';
  String _fromLang = 'auto';
  String _toLang = 'zh';
  bool _isLoading = false;
  bool _showApiInfo = false;
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  void _initTts() {
    _flutterTts = FlutterTts();
    _flutterTts.setStartHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = true);
      }
    });
    _flutterTts.setCompletionHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    });
    _flutterTts.setErrorHandler((message) {
      if (!mounted) {
        return;
      }

      setState(() => _isSpeaking = false);
      _showError('语音播放失败: $message');
    });
  }

  Future<void> _translate() async {
    final query = _inputController.text.trim();
    if (query.isEmpty) {
      _showError('请输入要翻译的文本');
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

      setState(() {
        _result = response.result;
      });
    } catch (error) {
      _showError('翻译失败: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }

    setState(() => _result = '错误: $message');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _swapLanguages() {
    if (_fromLang == 'auto') {
      return;
    }

    setState(() {
      final currentFrom = _fromLang;
      _fromLang = _toLang;
      _toLang = currentFrom;
    });
  }

  Future<void> _copyResult() async {
    if (_result.isEmpty || _result.startsWith('错误:')) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: _result));
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
  }

  String _getTtsLanguage(String langCode) {
    const langMap = {
      'zh': 'zh-CN',
      'cht': 'zh-TW',
      'en': 'en-US',
      'jp': 'ja-JP',
      'kor': 'ko-KR',
      'fra': 'fr-FR',
      'spa': 'es-ES',
      'ru': 'ru-RU',
      'de': 'de-DE',
      'it': 'it-IT',
    };
    return langMap[langCode] ?? 'en-US';
  }

  Future<void> _speak() async {
    if (_result.isEmpty || _result.startsWith('错误:')) {
      _showError('没有可播放的译文');
      return;
    }

    try {
      await _flutterTts.setLanguage(_getTtsLanguage(_toLang));
      await _flutterTts.setPitch(1.0);
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.speak(_result);
    } catch (error) {
      _showError('播放失败: $error');
    }
  }

  Future<void> _stop() async {
    await _flutterTts.stop();
    if (mounted) {
      setState(() => _isSpeaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('翻译工具'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_showApiInfo ? Icons.close : Icons.settings_outlined),
            onPressed: () => setState(() => _showApiInfo = !_showApiInfo),
            tooltip: '接口配置',
          ),
        ],
      ),
      body: Column(
        children: [
          if (_showApiInfo) _buildApiInfoCard(theme),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _fromLang,
                            decoration: const InputDecoration(
                              labelText: '源语言',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _commonLanguages.entries
                                .map(
                                  (entry) => DropdownMenuItem<String>(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _fromLang = value);
                              }
                            },
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.swap_horiz),
                          onPressed: _swapLanguages,
                          tooltip: '交换语言',
                        ),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _toLang,
                            decoration: const InputDecoration(
                              labelText: '目标语言',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _commonLanguages.entries
                                .where((entry) => entry.key != 'auto')
                                .map(
                                  (entry) => DropdownMenuItem<String>(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _toLang = value);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('原文', style: theme.textTheme.titleSmall),
                            TextButton.icon(
                              onPressed: () => _inputController.clear(),
                              icon: const Icon(Icons.clear, size: 16),
                              label: const Text('清空'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _inputController,
                          maxLines: 6,
                          maxLength: 6000,
                          decoration: const InputDecoration(
                            hintText: '请输入要翻译的文本（最多 6000 字符）',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _isLoading ? null : _translate,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.translate),
                    label: Text(_isLoading ? '翻译中...' : '翻译'),
                  ),
                ),
                const SizedBox(height: 16),
                if (_result.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('译文', style: theme.textTheme.titleSmall),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_isSpeaking)
                                    IconButton(
                                      icon: const Icon(Icons.stop, size: 20),
                                      onPressed: _stop,
                                      tooltip: '停止播放',
                                      color: theme.colorScheme.error,
                                    )
                                  else
                                    IconButton(
                                      icon:
                                          const Icon(Icons.volume_up, size: 20),
                                      onPressed: _speak,
                                      tooltip: '播放译文',
                                      color: theme.colorScheme.primary,
                                    ),
                                  IconButton(
                                    icon: const Icon(Icons.copy, size: 20),
                                    onPressed: _copyResult,
                                    tooltip: '复制',
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SelectableText(
                              _result,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiInfoCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('接口配置', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(
            '翻译和天气代理接口通过构建配置注入；开源默认构建不包含私有服务地址。',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          const _ProxyInfoLine(
            label: '翻译接口',
            value: ProxyApiConfig.defaultTranslateUrl,
          ),
          const _ProxyInfoLine(
            label: '天气接口',
            value: ProxyApiConfig.defaultWeatherUrl,
          ),
          const _ProxyInfoLine(
            label: '接入方式',
            value: 'dart-define',
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    _flutterTts.stop();
    super.dispose();
  }
}

class _ProxyInfoLine extends StatelessWidget {
  const _ProxyInfoLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(value),
        ],
      ),
    );
  }
}
