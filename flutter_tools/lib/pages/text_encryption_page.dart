import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart' as enc;

class TextEncryptionPage extends StatefulWidget {
  const TextEncryptionPage({super.key});

  @override
  State<TextEncryptionPage> createState() => _TextEncryptionPageState();
}

class _TextEncryptionPageState extends State<TextEncryptionPage> {
  final TextEditingController _inputController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _ivController = TextEditingController();
  final TextEditingController _outputController = TextEditingController();

  String _selectedAlgorithm = 'AES-256';
  String _selectedMode = 'CBC';
  String _selectedOutputFormat = 'Base64';
  String _errorMessage = '';

  final List<String> _algorithms = ['AES-128', 'AES-256'];
  final List<String> _modes = ['ECB', 'CBC'];
  final List<String> _outputFormats = ['Base64', 'Hex'];

  @override
  void dispose() {
    _inputController.dispose();
    _keyController.dispose();
    _ivController.dispose();
    _outputController.dispose();
    super.dispose();
  }

  int _getKeyLength() {
    switch (_selectedAlgorithm) {
      case 'AES-128':
        return 16;
      case 'AES-256':
        return 32;
      default:
        return 32;
    }
  }

  String _getKeyLengthHint() {
    int length = _getKeyLength();
    return '密钥长度: $length 字节 (${length * 8} 位)';
  }

  void _generateRandomKey() {
    final keyLength = _getKeyLength();
    final key = enc.Key.fromSecureRandom(keyLength);
    
    setState(() {
      _keyController.text = base64.encode(key.bytes);
    });
  }

  void _generateRandomIV() {
    final iv = enc.IV.fromSecureRandom(16);
    
    setState(() {
      _ivController.text = base64.encode(iv.bytes);
    });
  }

  enc.Key _prepareKey(String keyStr) {
    try {
      // 尝试Base64解码
      final decoded = base64.decode(keyStr);
      final keyLength = _getKeyLength();
      
      if (decoded.length == keyLength) {
        return enc.Key(Uint8List.fromList(decoded));
      } else if (decoded.length < keyLength) {
        // 填充到所需长度
        return enc.Key(Uint8List.fromList([...decoded, ...List.filled(keyLength - decoded.length, 0)]));
      } else {
        // 截取到所需长度
        return enc.Key(Uint8List.fromList(decoded.sublist(0, keyLength)));
      }
    } catch (e) {
      // 如果不是Base64，使用UTF-8编码
      final keyBytes = utf8.encode(keyStr);
      final keyLength = _getKeyLength();
      
      if (keyBytes.length == keyLength) {
        return enc.Key(Uint8List.fromList(keyBytes));
      } else if (keyBytes.length < keyLength) {
        return enc.Key(Uint8List.fromList([...keyBytes, ...List.filled(keyLength - keyBytes.length, 0)]));
      } else {
        return enc.Key(Uint8List.fromList(keyBytes.sublist(0, keyLength)));
      }
    }
  }

  enc.IV _prepareIV(String ivStr) {
    try {
      final decoded = base64.decode(ivStr);
      if (decoded.length == 16) {
        return enc.IV(Uint8List.fromList(decoded));
      } else if (decoded.length < 16) {
        return enc.IV(Uint8List.fromList([...decoded, ...List.filled(16 - decoded.length, 0)]));
      } else {
        return enc.IV(Uint8List.fromList(decoded.sublist(0, 16)));
      }
    } catch (e) {
      final ivBytes = utf8.encode(ivStr);
      if (ivBytes.length == 16) {
        return enc.IV(Uint8List.fromList(ivBytes));
      } else if (ivBytes.length < 16) {
        return enc.IV(Uint8List.fromList([...ivBytes, ...List.filled(16 - ivBytes.length, 0)]));
      } else {
        return enc.IV(Uint8List.fromList(ivBytes.sublist(0, 16)));
      }
    }
  }

  void _performEncryption() {
    setState(() {
      _errorMessage = '';
    });

    if (_inputController.text.isEmpty) {
      setState(() {
        _errorMessage = '请输入要加密的文本';
      });
      return;
    }

    if (_keyController.text.isEmpty) {
      setState(() {
        _errorMessage = '请输入密钥';
      });
      return;
    }

    if (_selectedMode == 'CBC' && _ivController.text.isEmpty) {
      setState(() {
        _errorMessage = 'CBC模式需要IV向量';
      });
      return;
    }

    try {
      final key = _prepareKey(_keyController.text);
      final iv = _selectedMode == 'CBC' ? _prepareIV(_ivController.text) : enc.IV.fromLength(16);
      
      final encrypter = _selectedMode == 'ECB'
          ? enc.Encrypter(enc.AES(key, mode: enc.AESMode.ecb))
          : enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

      final encrypted = encrypter.encrypt(_inputController.text, iv: iv);

      String output;
      if (_selectedOutputFormat == 'Base64') {
        output = encrypted.base64;
      } else {
        output = encrypted.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join('');
      }

      setState(() {
        _outputController.text = output;
      });
    } catch (e) {
      setState(() {
        _errorMessage = '加密失败: $e';
      });
    }
  }

  void _performDecryption() {
    setState(() {
      _errorMessage = '';
    });

    if (_inputController.text.isEmpty) {
      setState(() {
        _errorMessage = '请输入要解密的文本';
      });
      return;
    }

    if (_keyController.text.isEmpty) {
      setState(() {
        _errorMessage = '请输入密钥';
      });
      return;
    }

    if (_selectedMode == 'CBC' && _ivController.text.isEmpty) {
      setState(() {
        _errorMessage = 'CBC模式需要IV向量';
      });
      return;
    }

    try {
      final key = _prepareKey(_keyController.text);
      final iv = _selectedMode == 'CBC' ? _prepareIV(_ivController.text) : enc.IV.fromLength(16);
      
      final encrypter = _selectedMode == 'ECB'
          ? enc.Encrypter(enc.AES(key, mode: enc.AESMode.ecb))
          : enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

      enc.Encrypted encrypted;
      if (_selectedOutputFormat == 'Base64') {
        encrypted = enc.Encrypted.fromBase64(_inputController.text);
      } else {
        final bytes = <int>[];
        final hexStr = _inputController.text.replaceAll(' ', '');
        for (int i = 0; i < hexStr.length; i += 2) {
          bytes.add(int.parse(hexStr.substring(i, i + 2), radix: 16));
        }
        encrypted = enc.Encrypted(Uint8List.fromList(bytes));
      }

      final decrypted = encrypter.decrypt(encrypted, iv: iv);

      setState(() {
        _outputController.text = decrypted;
      });
    } catch (e) {
      setState(() {
        _errorMessage = '解密失败: $e';
      });
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  void _swapInputOutput() {
    setState(() {
      final temp = _inputController.text;
      _inputController.text = _outputController.text;
      _outputController.text = temp;
    });
  }

  void _clearAll() {
    setState(() {
      _inputController.clear();
      _outputController.clear();
      _errorMessage = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('文本加密/解密'),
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
                  content: const SingleChildScrollView(
                    child: Text(
                      '1. 选择加密算法和模式\n'
                      '2. 输入或生成密钥\n'
                      '3. CBC模式需要输入IV向量\n'
                      '4. 输入要加密/解密的文本\n'
                      '5. 点击加密或解密按钮\n\n'
                      '注意事项:\n'
                      '- 密钥可以是Base64编码或普通文本\n'
                      '- 密钥长度必须符合算法要求\n'
                      '- CBC模式比ECB模式更安全\n'
                      '- 请妥善保管密钥,丢失后无法解密',
                    ),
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
            flex: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 算法选择
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('加密算法', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _selectedAlgorithm,
                            decoration: const InputDecoration(
                              labelText: '算法',
                              border: OutlineInputBorder(),
                            ),
                            items: _algorithms.map((algo) {
                              return DropdownMenuItem(
                                value: algo,
                                child: Text(algo),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedAlgorithm = value!;
                                _keyController.clear();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _selectedMode,
                            decoration: const InputDecoration(
                              labelText: '加密模式',
                              border: OutlineInputBorder(),
                            ),
                            items: _modes.map((mode) {
                              return DropdownMenuItem(
                                value: mode,
                                child: Text(mode),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedMode = value!;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _selectedOutputFormat,
                            decoration: const InputDecoration(
                              labelText: '输出格式',
                              border: OutlineInputBorder(),
                            ),
                            items: _outputFormats.map((format) {
                              return DropdownMenuItem(
                                value: format,
                                child: Text(format),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedOutputFormat = value!;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 密钥设置
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('密钥设置', style: theme.textTheme.titleMedium),
                              TextButton.icon(
                                onPressed: _generateRandomKey,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('生成'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _getKeyLengthHint(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _keyController,
                            decoration: const InputDecoration(
                              labelText: '密钥 (Key)',
                              hintText: '输入密钥或点击生成',
                              border: OutlineInputBorder(),
                            ),
                            maxLines: 2,
                          ),
                          if (_selectedMode == 'CBC') ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'IV向量 (CBC模式必需)',
                                  style: theme.textTheme.bodyMedium,
                                ),
                                TextButton.icon(
                                  onPressed: _generateRandomIV,
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: const Text('生成'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _ivController,
                              decoration: const InputDecoration(
                                labelText: 'IV向量',
                                hintText: '输入IV或点击生成',
                                border: OutlineInputBorder(),
                              ),
                              maxLines: 2,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 操作按钮
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _performEncryption,
                          icon: const Icon(Icons.lock),
                          label: const Text('加密'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _performDecryption,
                          icon: const Icon(Icons.lock_open),
                          label: const Text('解密'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _swapInputOutput,
                          icon: const Icon(Icons.swap_vert),
                          label: const Text('交换输入输出'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _clearAll,
                          icon: const Icon(Icons.clear),
                          label: const Text('清空'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 右侧输入输出区
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: Column(
                children: [
                  // 输入区
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('输入文本', style: theme.textTheme.titleMedium),
                              IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () => _inputController.clear(),
                                tooltip: '清空',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              decoration: const InputDecoration(
                                hintText: '在此输入要加密或解密的文本...',
                                border: OutlineInputBorder(),
                              ),
                              maxLines: null,
                              expands: true,
                              textAlignVertical: TextAlignVertical.top,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 错误提示
                  if (_errorMessage.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      color: theme.colorScheme.errorContainer,
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: theme.colorScheme.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ],
                      ),
                    ),

                  Divider(height: 1, color: theme.colorScheme.outlineVariant),

                  // 输出区
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('输出结果', style: theme.textTheme.titleMedium),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.copy),
                                    onPressed: _outputController.text.isEmpty
                                        ? null
                                        : () => _copyToClipboard(_outputController.text),
                                    tooltip: '复制',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () => _outputController.clear(),
                                    tooltip: '清空',
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: TextField(
                              controller: _outputController,
                              decoration: const InputDecoration(
                                hintText: '加密或解密结果将显示在这里...',
                                border: OutlineInputBorder(),
                              ),
                              maxLines: null,
                              expands: true,
                              readOnly: true,
                              textAlignVertical: TextAlignVertical.top,
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                          ),
                        ],
                      ),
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
