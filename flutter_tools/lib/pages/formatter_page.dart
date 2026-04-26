import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:xml/xml.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:flutter_highlight/themes/vs2015.dart';

class FormatterPage extends StatefulWidget {
  const FormatterPage({super.key});

  @override
  State<FormatterPage> createState() => _FormatterPageState();
}

class _FormatterPageState extends State<FormatterPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _jsonInputController = TextEditingController();
  final TextEditingController _xmlInputController = TextEditingController();
  
  String _jsonOutput = '';
  String _xmlOutput = '';
  String _jsonError = '';
  String _xmlError = '';
  
  int _jsonIndent = 2;
  int _xmlIndent = 2;
  bool _sortJsonKeys = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    // 设置示例数据
    _jsonInputController.text = '{"name":"多秘工具箱","version":"1.0.0","features":["密码生成器","二维码工具","JSON格式化"],"config":{"theme":"light","language":"zh-CN"}}';
    _xmlInputController.text = '<?xml version="1.0"?><root><name>多秘工具箱</name><version>1.0.0</version><features><feature>密码生成器</feature><feature>二维码工具</feature><feature>XML格式化</feature></features></root>';
  }

  @override
  void dispose() {
    _tabController.dispose();
    _jsonInputController.dispose();
    _xmlInputController.dispose();
    super.dispose();
  }

  void _formatJson() {
    setState(() {
      _jsonError = '';
      _jsonOutput = '';
    });

    try {
      final String input = _jsonInputController.text.trim();
      if (input.isEmpty) {
        setState(() {
          _jsonError = '请输入 JSON 内容';
        });
        return;
      }

      dynamic jsonObj = json.decode(input);
      
      if (_sortJsonKeys && jsonObj is Map) {
        jsonObj = _sortMapKeys(Map<String, dynamic>.from(jsonObj));
      }

      final encoder = JsonEncoder.withIndent(' ' * _jsonIndent);
      setState(() {
        _jsonOutput = encoder.convert(jsonObj);
      });
    } catch (e) {
      setState(() {
        _jsonError = '解析错误: ${e.toString()}';
      });
    }
  }

  Map<String, dynamic> _sortMapKeys(Map<String, dynamic> map) {
    final sortedMap = <String, dynamic>{};
    final keys = map.keys.toList()..sort();
    for (var key in keys) {
      final value = map[key];
      if (value is Map<String, dynamic>) {
        sortedMap[key] = _sortMapKeys(value);
      } else if (value is List) {
        sortedMap[key] = value.map((e) {
          if (e is Map<String, dynamic>) {
            return _sortMapKeys(e);
          }
          return e;
        }).toList();
      } else {
        sortedMap[key] = value;
      }
    }
    return sortedMap;
  }

  void _compressJson() {
    setState(() {
      _jsonError = '';
      _jsonOutput = '';
    });

    try {
      final String input = _jsonInputController.text.trim();
      if (input.isEmpty) {
        setState(() {
          _jsonError = '请输入 JSON 内容';
        });
        return;
      }

      dynamic jsonObj = json.decode(input);
      setState(() {
        _jsonOutput = json.encode(jsonObj);
      });
    } catch (e) {
      setState(() {
        _jsonError = '解析错误: ${e.toString()}';
      });
    }
  }

  void _formatXml() {
    setState(() {
      _xmlError = '';
      _xmlOutput = '';
    });

    try {
      final String input = _xmlInputController.text.trim();
      if (input.isEmpty) {
        setState(() {
          _xmlError = '请输入 XML 内容';
        });
        return;
      }

      final document = XmlDocument.parse(input);
      setState(() {
        _xmlOutput = document.toXmlString(
          pretty: true,
          indent: ' ' * _xmlIndent,
        );
      });
    } catch (e) {
      setState(() {
        _xmlError = '解析错误: ${e.toString()}';
      });
    }
  }

  void _compressXml() {
    setState(() {
      _xmlError = '';
      _xmlOutput = '';
    });

    try {
      final String input = _xmlInputController.text.trim();
      if (input.isEmpty) {
        setState(() {
          _xmlError = '请输入 XML 内容';
        });
        return;
      }

      final document = XmlDocument.parse(input);
      setState(() {
        _xmlOutput = document.toXmlString(pretty: false);
      });
    } catch (e) {
      setState(() {
        _xmlError = '解析错误: ${e.toString()}';
      });
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  void _clearAll(bool isJson) {
    if (isJson) {
      setState(() {
        _jsonInputController.clear();
        _jsonOutput = '';
        _jsonError = '';
      });
    } else {
      setState(() {
        _xmlInputController.clear();
        _xmlOutput = '';
        _xmlError = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('JSON/XML 格式化工具'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'JSON', icon: Icon(Icons.code)),
            Tab(text: 'XML', icon: Icon(Icons.code_off)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildJsonTab(theme),
          _buildXmlTab(theme),
        ],
      ),
    );
  }

  Widget _buildJsonTab(ThemeData theme) {
    return Row(
      children: [
        // 左侧输入区
        Expanded(
          child: Column(
            children: [
              // 控制栏
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Text('输入', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _clearAll(true),
                      icon: const Icon(Icons.clear, size: 18),
                      label: const Text('清空'),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          _jsonInputController.text = data!.text!;
                        }
                      },
                      icon: const Icon(Icons.paste, size: 18),
                      label: const Text('粘贴'),
                    ),
                  ],
                ),
              ),
              // 输入框
              Expanded(
                child: TextField(
                  controller: _jsonInputController,
                  maxLines: null,
                  expands: true,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: '在此输入 JSON 内容...',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 中间控制区
        Container(
          width: 200,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            border: Border.symmetric(
              vertical: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('设置', style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              
              // 缩进设置
              Text('缩进空格数: $_jsonIndent', style: theme.textTheme.bodySmall),
              Slider(
                value: _jsonIndent.toDouble(),
                min: 2,
                max: 8,
                divisions: 3,
                label: _jsonIndent.toString(),
                onChanged: (value) {
                  setState(() {
                    _jsonIndent = value.toInt();
                  });
                },
              ),
              const SizedBox(height: 8),
              
              // 排序选项
              CheckboxListTile(
                dense: true,
                title: const Text('排序键名', style: TextStyle(fontSize: 13)),
                value: _sortJsonKeys,
                onChanged: (value) {
                  setState(() {
                    _sortJsonKeys = value ?? false;
                  });
                },
              ),
              const SizedBox(height: 24),
              
              // 操作按钮
              FilledButton.icon(
                onPressed: _formatJson,
                icon: const Icon(Icons.auto_fix_high),
                label: const Text('格式化'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _compressJson,
                icon: const Icon(Icons.compress),
                label: const Text('压缩'),
              ),
              const Spacer(),
              
              // 错误提示
              if (_jsonError.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error_outline, 
                            color: theme.colorScheme.onErrorContainer,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '错误',
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _jsonError,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // 右侧输出区
        Expanded(
          child: Column(
            children: [
              // 控制栏
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Text('输出', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _jsonOutput.isEmpty ? null : () => _copyToClipboard(_jsonOutput),
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('复制'),
                    ),
                  ],
                ),
              ),
              // 输出区
              Expanded(
                child: _jsonOutput.isEmpty
                    ? Center(
                        child: Text(
                          '格式化后的结果将显示在这里',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: HighlightView(
                          _jsonOutput,
                          language: 'json',
                          theme: theme.brightness == Brightness.dark ? vs2015Theme : githubTheme,
                          padding: const EdgeInsets.all(12),
                          textStyle: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildXmlTab(ThemeData theme) {
    return Row(
      children: [
        // 左侧输入区
        Expanded(
          child: Column(
            children: [
              // 控制栏
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Text('输入', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _clearAll(false),
                      icon: const Icon(Icons.clear, size: 18),
                      label: const Text('清空'),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          _xmlInputController.text = data!.text!;
                        }
                      },
                      icon: const Icon(Icons.paste, size: 18),
                      label: const Text('粘贴'),
                    ),
                  ],
                ),
              ),
              // 输入框
              Expanded(
                child: TextField(
                  controller: _xmlInputController,
                  maxLines: null,
                  expands: true,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: '在此输入 XML 内容...',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 中间控制区
        Container(
          width: 200,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            border: Border.symmetric(
              vertical: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('设置', style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              
              // 缩进设置
              Text('缩进空格数: $_xmlIndent', style: theme.textTheme.bodySmall),
              Slider(
                value: _xmlIndent.toDouble(),
                min: 2,
                max: 8,
                divisions: 3,
                label: _xmlIndent.toString(),
                onChanged: (value) {
                  setState(() {
                    _xmlIndent = value.toInt();
                  });
                },
              ),
              const SizedBox(height: 24),
              
              // 操作按钮
              FilledButton.icon(
                onPressed: _formatXml,
                icon: const Icon(Icons.auto_fix_high),
                label: const Text('格式化'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _compressXml,
                icon: const Icon(Icons.compress),
                label: const Text('压缩'),
              ),
              const Spacer(),
              
              // 错误提示
              if (_xmlError.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error_outline, 
                            color: theme.colorScheme.onErrorContainer,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '错误',
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _xmlError,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // 右侧输出区
        Expanded(
          child: Column(
            children: [
              // 控制栏
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Text('输出', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _xmlOutput.isEmpty ? null : () => _copyToClipboard(_xmlOutput),
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('复制'),
                    ),
                  ],
                ),
              ),
              // 输出区
              Expanded(
                child: _xmlOutput.isEmpty
                    ? Center(
                        child: Text(
                          '格式化后的结果将显示在这里',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: HighlightView(
                          _xmlOutput,
                          language: 'xml',
                          theme: theme.brightness == Brightness.dark ? vs2015Theme : githubTheme,
                          padding: const EdgeInsets.all(12),
                          textStyle: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
