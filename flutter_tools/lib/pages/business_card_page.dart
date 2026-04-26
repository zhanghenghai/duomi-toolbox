import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

class BusinessCardPage extends StatefulWidget {
  const BusinessCardPage({super.key});

  @override
  State<BusinessCardPage> createState() => _BusinessCardPageState();
}

class _BusinessCardPageState extends State<BusinessCardPage> {
  // 名片数据
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _websiteController = TextEditingController();
  
  // 名片样式
  int _selectedStyle = 0;
  
  @override
  void dispose() {
    _nameController.dispose();
    _titleController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  // 生成 vCard 格式
  String _generateVCard() {
    return '''BEGIN:VCARD
VERSION:3.0
FN:${_nameController.text}
TITLE:${_titleController.text}
ORG:${_companyController.text}
TEL:${_phoneController.text}
EMAIL:${_emailController.text}
ADR:${_addressController.text}
URL:${_websiteController.text}
END:VCARD''';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('名片生成器'),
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
                      '名片生成器\n\n'
                      '功能说明：\n\n'
                      '1. 电子名片\n'
                      '   • 填写个人信息\n'
                      '   • 实时预览效果\n'
                      '   • 多种样式选择\n'
                      '   • 专业排版设计\n\n'
                      '2. 二维码名片\n'
                      '   • 自动生成 vCard 格式\n'
                      '   • 扫码保存联系人\n'
                      '   • 跨平台兼容\n'
                      '   • 一键复制 vCard\n\n'
                      '使用场景：\n'
                      '• 商务交流\n'
                      '• 社交活动\n'
                      '• 会议展示\n'
                      '• 个人品牌',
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 输入表单
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.edit, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('名片信息', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '姓名 *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: '职位',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.work),
                      ),
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _companyController,
                      decoration: const InputDecoration(
                        labelText: '公司',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.business),
                      ),
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneController,
                      decoration: const InputDecoration(
                        labelText: '电话',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.phone),
                      ),
                      keyboardType: TextInputType.phone,
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: '邮箱',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.email),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressController,
                      decoration: const InputDecoration(
                        labelText: '地址',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on),
                      ),
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _websiteController,
                      decoration: const InputDecoration(
                        labelText: '网站',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.language),
                      ),
                      keyboardType: TextInputType.url,
                      onChanged: (value) => setState(() {}),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // 样式选择
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('名片样式', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('经典蓝'), icon: Icon(Icons.style)),
                        ButtonSegment(value: 1, label: Text('商务黑'), icon: Icon(Icons.style)),
                        ButtonSegment(value: 2, label: Text('活力橙'), icon: Icon(Icons.style)),
                      ],
                      selected: {_selectedStyle},
                      onSelectionChanged: (Set<int> newSelection) {
                        setState(() {
                          _selectedStyle = newSelection.first;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // 电子名片预览
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.credit_card, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('电子名片预览', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildBusinessCard(),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // 二维码名片
            if (_nameController.text.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.qr_code_2, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text('二维码名片', style: theme.textTheme.titleMedium),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: QrImageView(
                          data: _generateVCard(),
                          version: QrVersions.auto,
                          size: 200,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '扫描二维码保存联系人',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _generateVCard()));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('vCard 已复制到剪贴板')),
                              );
                            },
                            icon: const Icon(Icons.copy),
                            label: const Text('复制 vCard'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBusinessCard() {
    final gradients = [
      // 经典蓝
      [Colors.blue.shade700, Colors.blue.shade900],
      // 商务黑
      [Colors.grey.shade800, Colors.black],
      // 活力橙
      [Colors.orange.shade600, Colors.deepOrange.shade800],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradients[_selectedStyle],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _nameController.text.isEmpty ? '姓名' : _nameController.text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (_titleController.text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _titleController.text,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 18,
              ),
            ),
          ],
          if (_companyController.text.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _companyController.text,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 16,
              ),
            ),
          ],
          const SizedBox(height: 20),
          const Divider(color: Colors.white30, thickness: 1),
          const SizedBox(height: 16),
          if (_phoneController.text.isNotEmpty)
            _buildContactRow(Icons.phone, _phoneController.text),
          if (_emailController.text.isNotEmpty)
            _buildContactRow(Icons.email, _emailController.text),
          if (_addressController.text.isNotEmpty)
            _buildContactRow(Icons.location_on, _addressController.text),
          if (_websiteController.text.isNotEmpty)
            _buildContactRow(Icons.language, _websiteController.text),
        ],
      ),
    );
  }

  Widget _buildContactRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
