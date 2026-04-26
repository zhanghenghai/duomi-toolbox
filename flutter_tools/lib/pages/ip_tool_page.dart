import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class IpToolPage extends StatefulWidget {
  const IpToolPage({super.key});

  @override
  State<IpToolPage> createState() => _IpToolPageState();
}

class _IpToolPageState extends State<IpToolPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _cidrController = TextEditingController();
  
  Map<String, String> _localIpInfo = {};
  Map<String, dynamic> _subnetInfo = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _ipController.text = '192.168.1.100';
    _cidrController.text = '24';
    _getLocalIpInfo();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _ipController.dispose();
    _cidrController.dispose();
    super.dispose();
  }

  Future<void> _getLocalIpInfo() async {
    setState(() => _isLoading = true);
    
    try {
      final interfaces = await NetworkInterface.list();
      final info = <String, String>{};
      
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4) {
            info['${interface.name} (IPv4)'] = addr.address;
          } else if (addr.type == InternetAddressType.IPv6) {
            info['${interface.name} (IPv6)'] = addr.address;
          }
        }
      }
      
      setState(() {
        _localIpInfo = info;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _localIpInfo = {'错误': e.toString()};
        _isLoading = false;
      });
    }
  }

  void _calculateSubnet() {
    try {
      final ip = _ipController.text.trim();
      final cidr = int.parse(_cidrController.text.trim());
      
      if (cidr < 0 || cidr > 32) {
        throw Exception('CIDR 必须在 0-32 之间');
      }
      
      final ipParts = ip.split('.').map(int.parse).toList();
      if (ipParts.length != 4 || ipParts.any((p) => p < 0 || p > 255)) {
        throw Exception('无效的 IP 地址');
      }
      
      // 计算子网掩码
      final maskBits = (0xFFFFFFFF << (32 - cidr)) & 0xFFFFFFFF;
      final mask = [
        (maskBits >> 24) & 0xFF,
        (maskBits >> 16) & 0xFF,
        (maskBits >> 8) & 0xFF,
        maskBits & 0xFF,
      ];
      
      // 计算网络地址
      final ipInt = (ipParts[0] << 24) | (ipParts[1] << 16) | (ipParts[2] << 8) | ipParts[3];
      final networkInt = ipInt & maskBits;
      final network = [
        (networkInt >> 24) & 0xFF,
        (networkInt >> 16) & 0xFF,
        (networkInt >> 8) & 0xFF,
        networkInt & 0xFF,
      ];
      
      // 计算广播地址
      final broadcastInt = networkInt | (~maskBits & 0xFFFFFFFF);
      final broadcast = [
        (broadcastInt >> 24) & 0xFF,
        (broadcastInt >> 16) & 0xFF,
        (broadcastInt >> 8) & 0xFF,
        broadcastInt & 0xFF,
      ];
      
      // 计算第一个和最后一个可用IP
      final firstUsableInt = networkInt + 1;
      final firstUsable = [
        (firstUsableInt >> 24) & 0xFF,
        (firstUsableInt >> 16) & 0xFF,
        (firstUsableInt >> 8) & 0xFF,
        firstUsableInt & 0xFF,
      ];
      
      final lastUsableInt = broadcastInt - 1;
      final lastUsable = [
        (lastUsableInt >> 24) & 0xFF,
        (lastUsableInt >> 16) & 0xFF,
        (lastUsableInt >> 8) & 0xFF,
        lastUsableInt & 0xFF,
      ];
      
      final totalHosts = (1 << (32 - cidr)) - 2;
      
      setState(() {
        _subnetInfo = {
          'IP地址': ip,
          'CIDR': '/$cidr',
          '子网掩码': mask.join('.'),
          '通配符掩码': mask.map((m) => 255 - m).join('.'),
          '网络地址': network.join('.'),
          '广播地址': broadcast.join('.'),
          '第一个可用IP': firstUsable.join('.'),
          '最后一个可用IP': lastUsable.join('.'),
          '可用主机数': totalHosts.toString(),
          'IP类型': _getIpClass(ipParts[0]),
          '是否私有': _isPrivateIp(ipParts) ? '是' : '否',
        };
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('计算失败: $e')),
      );
    }
  }

  String _getIpClass(int firstOctet) {
    if (firstOctet >= 1 && firstOctet <= 126) return 'A类';
    if (firstOctet >= 128 && firstOctet <= 191) return 'B类';
    if (firstOctet >= 192 && firstOctet <= 223) return 'C类';
    if (firstOctet >= 224 && firstOctet <= 239) return 'D类 (组播)';
    if (firstOctet >= 240 && firstOctet <= 255) return 'E类 (保留)';
    return '未知';
  }

  bool _isPrivateIp(List<int> parts) {
    if (parts[0] == 10) return true;
    if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
    if (parts[0] == 192 && parts[1] == 168) return true;
    return false;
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('IP 地址工具'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '本机IP', icon: Icon(Icons.computer)),
            Tab(text: '子网计算', icon: Icon(Icons.calculate)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLocalIpTab(theme),
          _buildSubnetTab(theme),
        ],
      ),
    );
  }

  Widget _buildLocalIpTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('本机网络接口', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: _getLocalIpInfo,
                        tooltip: '刷新',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_isLoading)
                    const Center(child: CircularProgressIndicator())
                  else if (_localIpInfo.isEmpty)
                    const Text('未找到网络接口')
                  else
                    ..._localIpInfo.entries.map((entry) => Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: SelectableText(
                                  entry.value,
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => _copyToClipboard(entry.value),
                                tooltip: '复制',
                              ),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('IP 地址类型说明', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _buildInfoRow(theme, 'A类私有', '10.0.0.0 - 10.255.255.255'),
                  _buildInfoRow(theme, 'B类私有', '172.16.0.0 - 172.31.255.255'),
                  _buildInfoRow(theme, 'C类私有', '192.168.0.0 - 192.168.255.255'),
                  _buildInfoRow(theme, '本地回环', '127.0.0.0 - 127.255.255.255'),
                  _buildInfoRow(theme, '链路本地', '169.254.0.0 - 169.254.255.255'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubnetTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('输入 IP 地址', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _ipController,
                          decoration: const InputDecoration(
                            hintText: '192.168.1.100',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.language),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('/', style: TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _cidrController,
                          decoration: const InputDecoration(
                            hintText: '24',
                            border: OutlineInputBorder(),
                            labelText: 'CIDR',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _calculateSubnet,
                    icon: const Icon(Icons.calculate),
                    label: const Text('计算子网'),
                  ),
                ],
              ),
            ),
          ),
          if (_subnetInfo.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('子网信息', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    ..._subnetInfo.entries.map((entry) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 120,
                                child: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SelectableText(
                                  entry.value.toString(),
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => _copyToClipboard(entry.value.toString()),
                                tooltip: '复制',
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('常用 CIDR 对照表', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _buildCidrRow(theme, '/8', '255.0.0.0', '16,777,214'),
                  _buildCidrRow(theme, '/16', '255.255.0.0', '65,534'),
                  _buildCidrRow(theme, '/24', '255.255.255.0', '254'),
                  _buildCidrRow(theme, '/25', '255.255.255.128', '126'),
                  _buildCidrRow(theme, '/26', '255.255.255.192', '62'),
                  _buildCidrRow(theme, '/27', '255.255.255.224', '30'),
                  _buildCidrRow(theme, '/28', '255.255.255.240', '14'),
                  _buildCidrRow(theme, '/29', '255.255.255.248', '6'),
                  _buildCidrRow(theme, '/30', '255.255.255.252', '2'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCidrRow(ThemeData theme, String cidr, String mask, String hosts) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Text(
              cidr,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              mask,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              '$hosts 主机',
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
