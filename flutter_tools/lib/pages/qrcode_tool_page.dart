import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';

class QRCodeToolPage extends StatefulWidget {
  const QRCodeToolPage({super.key});

  @override
  State<QRCodeToolPage> createState() => _QRCodeToolPageState();
}

class _QRCodeToolPageState extends State<QRCodeToolPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _textController = TextEditingController(text: 'Hello, QR Code!');
  final TextEditingController _urlController = TextEditingController(text: 'https://flutter.dev');
  final TextEditingController _wifiSsidController = TextEditingController();
  final TextEditingController _wifiPasswordController = TextEditingController();
  
  String _qrData = 'Hello, QR Code!';
  QRCodeType _selectedType = QRCodeType.text;
  WifiEncryptionType _wifiEncryption = WifiEncryptionType.wpa;
  Color _foregroundColor = Colors.black;
  Color _backgroundColor = Colors.white;
  double _size = 280;
  final bool _hasLogo = false;

  final GlobalKey _qrKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _textController.dispose();
    _urlController.dispose();
    _wifiSsidController.dispose();
    _wifiPasswordController.dispose();
    super.dispose();
  }

  void _updateQRCode() {
    String data = '';
    switch (_selectedType) {
      case QRCodeType.text:
        data = _textController.text;
        break;
      case QRCodeType.url:
        data = _urlController.text;
        break;
      case QRCodeType.wifi:
        data = 'WIFI:T:${_wifiEncryption.name.toUpperCase()};S:${_wifiSsidController.text};P:${_wifiPasswordController.text};;';
        break;
    }
    
    setState(() {
      _qrData = data.isEmpty ? ' ' : data;
    });
  }

  Future<void> _saveQRCode() async {
    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: '保存二维码',
        fileName: 'qrcode_${DateTime.now().millisecondsSinceEpoch}.png',
        type: FileType.custom,
        allowedExtensions: ['png'],
      );

      if (outputPath == null) return;

      // 使用 RenderRepaintBoundary 来捕获二维码
      final boundary = _qrKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final file = File(outputPath);
      await file.writeAsBytes(byteData.buffer.asUint8List());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('二维码已保存到: $outputPath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    }
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _qrData));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('内容已复制到剪贴板'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('二维码工具'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '生成二维码', icon: Icon(Icons.qr_code_2)),
            Tab(text: '扫描二维码', icon: Icon(Icons.qr_code_scanner)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildGeneratorTab(theme),
          _buildScannerTab(theme),
        ],
      ),
    );
  }

  Widget _buildGeneratorTab(ThemeData theme) {
    return Row(
      children: [
        // 左侧配置区
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 二维码类型选择
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('二维码类型', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        SegmentedButton<QRCodeType>(
                          segments: const [
                            ButtonSegment(
                              value: QRCodeType.text,
                              label: Text('文本'),
                              icon: Icon(Icons.text_fields),
                            ),
                            ButtonSegment(
                              value: QRCodeType.url,
                              label: Text('链接'),
                              icon: Icon(Icons.link),
                            ),
                            ButtonSegment(
                              value: QRCodeType.wifi,
                              label: Text('WiFi'),
                              icon: Icon(Icons.wifi),
                            ),
                          ],
                          selected: {_selectedType},
                          onSelectionChanged: (Set<QRCodeType> newSelection) {
                            setState(() {
                              _selectedType = newSelection.first;
                            });
                            _updateQRCode();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 内容输入区
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('内容', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        _buildContentInput(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 样式设置
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('样式设置', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 12),
                        
                        // 大小设置
                        Row(
                          children: [
                            const Text('大小: '),
                            Expanded(
                              child: Slider(
                                value: _size,
                                min: 150,
                                max: 500,
                                divisions: 35,
                                label: _size.toInt().toString(),
                                onChanged: (value) {
                                  setState(() {
                                    _size = value;
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: Text(_size.toInt().toString()),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 颜色设置
                        Row(
                          children: [
                            Expanded(
                              child: _buildColorPicker(
                                '前景色',
                                _foregroundColor,
                                (color) {
                                  setState(() {
                                    _foregroundColor = color;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildColorPicker(
                                '背景色',
                                _backgroundColor,
                                (color) {
                                  setState(() {
                                    _backgroundColor = color;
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

                // 操作按钮
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saveQRCode,
                        icon: const Icon(Icons.download),
                        label: const Text('保存图片'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _copyToClipboard,
                        icon: const Icon(Icons.copy),
                        label: const Text('复制内容'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // 右侧预览区
        Container(
          width: 400,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('预览', style: theme.textTheme.titleLarge),
              const SizedBox(height: 24),
              RepaintBoundary(
                key: _qrKey,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    data: _qrData,
                    version: QrVersions.auto,
                    size: _size,
                    foregroundColor: _foregroundColor,
                    backgroundColor: _backgroundColor,
                    errorCorrectionLevel: QrErrorCorrectLevel.H,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  '内容: $_qrData',
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContentInput() {
    switch (_selectedType) {
      case QRCodeType.text:
        return TextField(
          controller: _textController,
          decoration: const InputDecoration(
            hintText: '输入文本内容',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          onChanged: (value) => _updateQRCode(),
        );
      case QRCodeType.url:
        return TextField(
          controller: _urlController,
          decoration: const InputDecoration(
            hintText: 'https://example.com',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.link),
          ),
          onChanged: (value) => _updateQRCode(),
        );
      case QRCodeType.wifi:
        return Column(
          children: [
            TextField(
              controller: _wifiSsidController,
              decoration: const InputDecoration(
                labelText: 'WiFi 名称 (SSID)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.wifi),
              ),
              onChanged: (value) => _updateQRCode(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _wifiPasswordController,
              decoration: const InputDecoration(
                labelText: 'WiFi 密码',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              obscureText: true,
              onChanged: (value) => _updateQRCode(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<WifiEncryptionType>(
              initialValue: _wifiEncryption,
              decoration: const InputDecoration(
                labelText: '加密类型',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.security),
              ),
              items: WifiEncryptionType.values.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Text(type.displayName),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _wifiEncryption = value;
                  });
                  _updateQRCode();
                }
              },
            ),
          ],
        );
    }
  }

  Widget _buildColorPicker(String label, Color currentColor, Function(Color) onColorChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            final color = await showDialog<Color>(
              context: context,
              builder: (context) => _ColorPickerDialog(initialColor: currentColor),
            );
            if (color != null) {
              onColorChanged(color);
            }
          },
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: currentColor,
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScannerTab(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: 100,
            color: theme.colorScheme.primary.withOpacity(0.5),
          ),
          const SizedBox(height: 24),
          Text(
            '二维码扫描功能',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: Text(
              'Windows 桌面应用暂不支持摄像头扫描\n您可以使用"从文件识别"功能来识别二维码图片',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              // 选择图片文件进行识别
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('图片识别功能需要额外的图像处理库支持'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(Icons.folder_open),
            label: const Text('从文件识别 (开发中)'),
          ),
        ],
      ),
    );
  }
}

enum QRCodeType {
  text,
  url,
  wifi,
}

enum WifiEncryptionType {
  wpa('WPA/WPA2'),
  wep('WEP'),
  nopass('无密码');

  final String displayName;
  const WifiEncryptionType(this.displayName);
}

class _ColorPickerDialog extends StatefulWidget {
  final Color initialColor;

  const _ColorPickerDialog({required this.initialColor});

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late Color _selectedColor;

  final List<Color> _presetColors = [
    Colors.black,
    Colors.white,
    Colors.red,
    Colors.pink,
    Colors.purple,
    Colors.deepPurple,
    Colors.indigo,
    Colors.blue,
    Colors.lightBlue,
    Colors.cyan,
    Colors.teal,
    Colors.green,
    Colors.lightGreen,
    Colors.lime,
    Colors.yellow,
    Colors.amber,
    Colors.orange,
    Colors.deepOrange,
    Colors.brown,
    Colors.grey,
  ];

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('选择颜色'),
      content: SizedBox(
        width: 300,
        child: GridView.builder(
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: _presetColors.length,
          itemBuilder: (context, index) {
            final color = _presetColors[index];
            final isSelected = color.value == _selectedColor.value;
            return InkWell(
              onTap: () {
                setState(() {
                  _selectedColor = color;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(
                    color: isSelected ? Colors.blue : Colors.grey,
                    width: isSelected ? 3 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: isSelected
                    ? const Icon(Icons.check, color: Colors.white)
                    : null,
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selectedColor),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
