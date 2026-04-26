import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:async';

class PortScannerPage extends StatefulWidget {
  const PortScannerPage({super.key});

  @override
  State<PortScannerPage> createState() => _PortScannerPageState();
}

class _PortScannerPageState extends State<PortScannerPage> {
  final TextEditingController _startPortController = TextEditingController();
  final TextEditingController _endPortController = TextEditingController();
  final TextEditingController _timeoutController = TextEditingController();
  
  List<int> _openPorts = [];
  bool _isScanning = false;
  int _scannedCount = 0;
  int _totalPorts = 0;
  String _currentPort = '';
  bool _stopRequested = false;
  
  // 本机地址选项
  final List<String> _localAddresses = ['127.0.0.1', 'localhost'];
  String _selectedHost = '127.0.0.1';

  // 常用端口及其服务
  final Map<int, String> _commonPorts = {
    21: 'FTP',
    22: 'SSH',
    23: 'Telnet',
    25: 'SMTP',
    53: 'DNS',
    80: 'HTTP',
    110: 'POP3',
    143: 'IMAP',
    443: 'HTTPS',
    445: 'SMB',
    993: 'IMAPS',
    995: 'POP3S',
    1433: 'MSSQL',
    1521: 'Oracle',
    3306: 'MySQL',
    3389: 'RDP',
    5432: 'PostgreSQL',
    5900: 'VNC',
    6379: 'Redis',
    8080: 'HTTP-Alt',
    8443: 'HTTPS-Alt',
    27017: 'MongoDB',
  };

  @override
  void initState() {
    super.initState();
    _startPortController.text = '1';
    _endPortController.text = '1024';
    _timeoutController.text = '200';
  }

  @override
  void dispose() {
    _startPortController.dispose();
    _endPortController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    final host = _selectedHost;
    final startPort = int.tryParse(_startPortController.text.trim()) ?? 1;
    final endPort = int.tryParse(_endPortController.text.trim()) ?? 1024;
    final timeout = int.tryParse(_timeoutController.text.trim()) ?? 200;

    if (startPort > endPort || startPort < 1 || endPort > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('端口范围无效 (1-65535)')),
      );
      return;
    }

    setState(() {
      _isScanning = true;
      _openPorts = [];
      _scannedCount = 0;
      _totalPorts = endPort - startPort + 1;
      _stopRequested = false;
    });

    // 并发扫描，每批50个端口
    const batchSize = 50;
    for (int i = startPort; i <= endPort && !_stopRequested; i += batchSize) {
      final batch = <Future<void>>[];
      for (int j = i; j < i + batchSize && j <= endPort && !_stopRequested; j++) {
        batch.add(_scanPort(host, j, timeout));
      }
      await Future.wait(batch);
    }

    setState(() {
      _isScanning = false;
      _currentPort = '';
    });

    if (!_stopRequested) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('扫描完成，发现 ${_openPorts.length} 个开放端口')),
      );
    }
  }

  Future<void> _scanPort(String host, int port, int timeout) async {
    try {
      setState(() => _currentPort = port.toString());
      
      final socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeout),
      );
      
      socket.destroy();
      
      setState(() {
        _openPorts.add(port);
        _openPorts.sort();
        _scannedCount++;
      });
    } on SocketException {
      setState(() => _scannedCount++);
    } catch (_) {
      setState(() => _scannedCount++);
    }
  }

  void _stopScan() {
    setState(() {
      _stopRequested = true;
      _isScanning = false;
    });
  }

  void _scanCommonPorts() {
    _startPortController.text = '1';
    _endPortController.text = '1024';
  }

  void _scanAllPorts() {
    _startPortController.text = '1';
    _endPortController.text = '65535';
  }

  String _getServiceName(int port) {
    return _commonPorts[port] ?? '';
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
    final progress = _totalPorts > 0 ? _scannedCount / _totalPorts : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('端口扫描器'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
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
                    Text('扫描设置', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      '仅支持扫描本机端口',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedHost,
                      decoration: const InputDecoration(
                        labelText: '本机地址',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.computer),
                      ),
                      items: _localAddresses.map((addr) {
                        return DropdownMenuItem(
                          value: addr,
                          child: Text(addr),
                        );
                      }).toList(),
                      onChanged: _isScanning ? null : (value) {
                        if (value != null) {
                          setState(() => _selectedHost = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _startPortController,
                            decoration: const InputDecoration(
                              labelText: '起始端口',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            enabled: !_isScanning,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('-'),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _endPortController,
                            decoration: const InputDecoration(
                              labelText: '结束端口',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            enabled: !_isScanning,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _timeoutController,
                            decoration: const InputDecoration(
                              labelText: '超时(ms)',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            enabled: !_isScanning,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('常用端口 (1-1024)'),
                          onPressed: _isScanning ? null : _scanCommonPorts,
                        ),
                        ActionChip(
                          label: const Text('全部端口 (1-65535)'),
                          onPressed: _isScanning ? null : _scanAllPorts,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _isScanning ? null : _startScan,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('开始扫描'),
                        ),
                        const SizedBox(width: 12),
                        if (_isScanning)
                          OutlinedButton.icon(
                            onPressed: _stopScan,
                            icon: const Icon(Icons.stop),
                            label: const Text('停止'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_isScanning || _scannedCount > 0) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('扫描进度', style: theme.textTheme.titleMedium),
                          const Spacer(),
                          Text(
                            '$_scannedCount / $_totalPorts',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(value: progress),
                      if (_isScanning && _currentPort.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '正在扫描端口: $_currentPort',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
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
                    Row(
                      children: [
                        Text('开放端口', style: theme.textTheme.titleMedium),
                        const Spacer(),
                        Text(
                          '${_openPorts.length} 个',
                          style: TextStyle(
                            color: _openPorts.isNotEmpty ? Colors.green : null,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_openPorts.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            onPressed: () => _copyToClipboard(
                              _openPorts.map((p) => '$p (${_getServiceName(p)})').join('\n'),
                            ),
                            tooltip: '复制全部',
                          ),
                        ],
                      ],
                    ),
                    const Divider(),
                    if (_openPorts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            _isScanning ? '扫描中...' : '未发现开放端口',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _openPorts.map((port) {
                          final service = _getServiceName(port);
                          return Chip(
                            avatar: CircleAvatar(
                              backgroundColor: Colors.green,
                              child: Text(
                                port.toString().length > 3 
                                    ? port.toString().substring(0, 2) 
                                    : port.toString(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            label: Text(
                              service.isNotEmpty ? '$port ($service)' : port.toString(),
                            ),
                          );
                        }).toList(),
                      ),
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
                    Text('常用端口参考', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _commonPorts.entries.take(12).map((e) {
                        return Chip(
                          label: Text('${e.key} ${e.value}'),
                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        );
                      }).toList(),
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
}
