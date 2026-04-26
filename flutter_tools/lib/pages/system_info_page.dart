import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class SystemInfoPage extends StatefulWidget {
  const SystemInfoPage({super.key});

  @override
  State<SystemInfoPage> createState() => _SystemInfoPageState();
}

class _SystemInfoPageState extends State<SystemInfoPage> {
  Map<String, String> _systemInfo = {};
  Map<String, String> _cpuInfo = {};
  Map<String, String> _memoryInfo = {};
  Map<String, String> _diskInfo = {};
  Map<String, String> _gpuInfo = {};
  Map<String, String> _motherboardInfo = {};
  List<Map<String, String>> _ramModules = [];
  Map<String, String> _envVars = {};
  bool _isLoading = true;
  bool _showAllEnvVars = false;

  @override
  void initState() {
    super.initState();
    _loadAllInfo();
  }

  Future<void> _loadAllInfo() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadSystemInfo(),
      _loadCpuInfo(),
      _loadMemoryInfo(),
      _loadDiskInfo(),
      _loadGpuInfo(),
      _loadMotherboardInfo(),
      _loadRamModules(),
      _loadEnvVars(),
    ]);
    setState(() => _isLoading = false);
  }

  Future<void> _loadSystemInfo() async {
    final info = <String, String>{};
    
    info['操作系统'] = Platform.operatingSystem;
    info['系统版本'] = Platform.operatingSystemVersion;
    info['主机名'] = Platform.localHostname;
    info['Dart版本'] = Platform.version.split(' ').first;
    info['处理器数量'] = Platform.numberOfProcessors.toString();
    info['路径分隔符'] = Platform.pathSeparator;
    info['用户目录'] = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '未知';
    
    // 获取系统启动时间 (Windows)
    if (Platform.isWindows) {
      try {
        final result = await Process.run('wmic', ['os', 'get', 'LastBootUpTime'], runInShell: true);
        if (result.exitCode == 0) {
          final output = result.stdout.toString().trim().split('\n');
          if (output.length > 1) {
            final bootTime = output[1].trim();
            if (bootTime.length >= 14) {
              final year = bootTime.substring(0, 4);
              final month = bootTime.substring(4, 6);
              final day = bootTime.substring(6, 8);
              final hour = bootTime.substring(8, 10);
              final minute = bootTime.substring(10, 12);
              info['上次启动'] = '$year-$month-$day $hour:$minute';
            }
          }
        }
      } catch (_) {}
    }
    
    setState(() => _systemInfo = info);
  }

  Future<void> _loadCpuInfo() async {
    final info = <String, String>{};
    
    if (Platform.isWindows) {
      try {
        // 获取CPU名称
        final nameResult = await Process.run('wmic', ['cpu', 'get', 'Name'], runInShell: true);
        if (nameResult.exitCode == 0) {
          final lines = nameResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            info['CPU型号'] = lines[1].trim();
          }
        }
        
        // 获取CPU核心数
        final coreResult = await Process.run('wmic', ['cpu', 'get', 'NumberOfCores'], runInShell: true);
        if (coreResult.exitCode == 0) {
          final lines = coreResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            info['物理核心'] = lines[1].trim();
          }
        }
        
        // 获取逻辑处理器数
        info['逻辑处理器'] = Platform.numberOfProcessors.toString();
        
        // 获取CPU使用率
        final loadResult = await Process.run('wmic', ['cpu', 'get', 'LoadPercentage'], runInShell: true);
        if (loadResult.exitCode == 0) {
          final lines = loadResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            info['CPU使用率'] = '${lines[1].trim()}%';
          }
        }
      } catch (_) {}
    }
    
    setState(() => _cpuInfo = info);
  }

  Future<void> _loadMemoryInfo() async {
    final info = <String, String>{};
    
    if (Platform.isWindows) {
      try {
        // 获取总内存
        final totalResult = await Process.run('wmic', ['ComputerSystem', 'get', 'TotalPhysicalMemory'], runInShell: true);
        if (totalResult.exitCode == 0) {
          final lines = totalResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            final totalBytes = int.tryParse(lines[1].trim()) ?? 0;
            info['总内存'] = _formatBytes(totalBytes);
          }
        }
        
        // 获取可用内存
        final freeResult = await Process.run('wmic', ['OS', 'get', 'FreePhysicalMemory'], runInShell: true);
        if (freeResult.exitCode == 0) {
          final lines = freeResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            final freeKB = int.tryParse(lines[1].trim()) ?? 0;
            info['可用内存'] = _formatBytes(freeKB * 1024);
          }
        }
        
        // 计算已用内存
        if (info.containsKey('总内存') && info.containsKey('可用内存')) {
          final totalResult2 = await Process.run('wmic', ['ComputerSystem', 'get', 'TotalPhysicalMemory'], runInShell: true);
          final freeResult2 = await Process.run('wmic', ['OS', 'get', 'FreePhysicalMemory'], runInShell: true);
          
          final totalBytes = int.tryParse(totalResult2.stdout.toString().trim().split('\n')[1].trim()) ?? 0;
          final freeKB = int.tryParse(freeResult2.stdout.toString().trim().split('\n')[1].trim()) ?? 0;
          final usedBytes = totalBytes - (freeKB * 1024);
          final usagePercent = totalBytes > 0 ? (usedBytes / totalBytes * 100).toStringAsFixed(1) : '0';
          
          info['已用内存'] = _formatBytes(usedBytes);
          info['内存使用率'] = '$usagePercent%';
        }
      } catch (_) {}
    }
    
    setState(() => _memoryInfo = info);
  }

  Future<void> _loadDiskInfo() async {
    final info = <String, String>{};
    
    if (Platform.isWindows) {
      try {
        final result = await Process.run('wmic', ['logicaldisk', 'get', 'DeviceID,Size,FreeSpace'], runInShell: true);
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().trim().split('\n');
          for (int i = 1; i < lines.length; i++) {
            final parts = lines[i].trim().split(RegExp(r'\s+'));
            if (parts.length >= 3) {
              final drive = parts[0];
              final freeSpace = int.tryParse(parts[1]) ?? 0;
              final totalSize = int.tryParse(parts[2]) ?? 0;
              if (totalSize > 0) {
                final usedSpace = totalSize - freeSpace;
                final usagePercent = (usedSpace / totalSize * 100).toStringAsFixed(1);
                info['$drive 总容量'] = _formatBytes(totalSize);
                info['$drive 可用'] = _formatBytes(freeSpace);
                info['$drive 使用率'] = '$usagePercent%';
              }
            }
          }
        }
      } catch (_) {}
    }
    
    setState(() => _diskInfo = info);
  }

  Future<void> _loadEnvVars() async {
    setState(() => _envVars = Map.from(Platform.environment));
  }

  Future<void> _loadGpuInfo() async {
    final info = <String, String>{};
    
    if (Platform.isWindows) {
      try {
        final result = await Process.run(
          'wmic', 
          ['path', 'win32_videocontroller', 'get', 'Name,AdapterRAM,DriverVersion,VideoProcessor'],
          runInShell: true,
        );
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            // 解析表头
            final header = lines[0].trim();
            final adapterRamIdx = header.indexOf('AdapterRAM');
            final driverVersionIdx = header.indexOf('DriverVersion');
            final nameIdx = header.indexOf('Name');
            final videoProcessorIdx = header.indexOf('VideoProcessor');
            
            for (int i = 1; i < lines.length; i++) {
              final line = lines[i];
              if (line.trim().isEmpty) continue;
              
              // 按位置提取数据
              String extractField(int start, int? end) {
                if (start < 0 || start >= line.length) return '';
                final endIdx = end ?? line.length;
                if (endIdx > line.length) return line.substring(start).trim();
                return line.substring(start, endIdx).trim();
              }
              
              final prefix = i > 1 ? ' #$i' : '';
              
              if (nameIdx >= 0) {
                final name = extractField(nameIdx, videoProcessorIdx > nameIdx ? videoProcessorIdx : null);
                if (name.isNotEmpty) info['显卡型号$prefix'] = name;
              }
              
              if (adapterRamIdx >= 0) {
                final ramStr = extractField(adapterRamIdx, driverVersionIdx > adapterRamIdx ? driverVersionIdx : null);
                final ram = int.tryParse(ramStr) ?? 0;
                if (ram > 0) info['显存$prefix'] = _formatBytes(ram);
              }
              
              if (driverVersionIdx >= 0) {
                final driver = extractField(driverVersionIdx, nameIdx > driverVersionIdx ? nameIdx : null);
                if (driver.isNotEmpty) info['驱动版本$prefix'] = driver;
              }
            }
          }
        }
      } catch (_) {}
    }
    
    setState(() => _gpuInfo = info);
  }

  Future<void> _loadMotherboardInfo() async {
    final info = <String, String>{};
    
    if (Platform.isWindows) {
      try {
        // 获取主板信息
        final result = await Process.run(
          'wmic', 
          ['baseboard', 'get', 'Manufacturer,Product,SerialNumber'],
          runInShell: true,
        );
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            final parts = lines[1].trim().split(RegExp(r'\s{2,}'));
            if (parts.isNotEmpty) info['制造商'] = parts[0];
            if (parts.length > 1) info['型号'] = parts[1];
            if (parts.length > 2 && parts[2].isNotEmpty) info['序列号'] = parts[2];
          }
        }
        
        // 获取BIOS信息
        final biosResult = await Process.run(
          'wmic', 
          ['bios', 'get', 'Manufacturer,SMBIOSBIOSVersion,ReleaseDate'],
          runInShell: true,
        );
        if (biosResult.exitCode == 0) {
          final lines = biosResult.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            final parts = lines[1].trim().split(RegExp(r'\s{2,}'));
            if (parts.isNotEmpty) info['BIOS厂商'] = parts[0];
            if (parts.length > 1) {
              final dateStr = parts[1];
              if (dateStr.length >= 8) {
                final year = dateStr.substring(0, 4);
                final month = dateStr.substring(4, 6);
                final day = dateStr.substring(6, 8);
                info['BIOS日期'] = '$year-$month-$day';
              }
            }
            if (parts.length > 2) info['BIOS版本'] = parts[2];
          }
        }
      } catch (_) {}
    }
    
    setState(() => _motherboardInfo = info);
  }

  Future<void> _loadRamModules() async {
    final modules = <Map<String, String>>[];
    
    if (Platform.isWindows) {
      try {
        final result = await Process.run(
          'wmic', 
          ['memorychip', 'get', 'Manufacturer,PartNumber,Capacity,Speed,ConfiguredClockSpeed,DeviceLocator'],
          runInShell: true,
        );
        if (result.exitCode == 0) {
          final lines = result.stdout.toString().trim().split('\n');
          if (lines.length > 1) {
            for (int i = 1; i < lines.length; i++) {
              final line = lines[i].trim();
              if (line.isEmpty) continue;
              
              final parts = line.split(RegExp(r'\s{2,}'));
              if (parts.length >= 4) {
                final module = <String, String>{};
                
                // Capacity
                final capacity = int.tryParse(parts[0]) ?? 0;
                if (capacity > 0) module['容量'] = _formatBytes(capacity);
                
                // ConfiguredClockSpeed
                if (parts.length > 1 && parts[1].isNotEmpty) {
                  module['实际频率'] = '${parts[1]} MHz';
                }
                
                // DeviceLocator
                if (parts.length > 2 && parts[2].isNotEmpty) {
                  module['插槽'] = parts[2];
                }
                
                // Manufacturer
                if (parts.length > 3 && parts[3].isNotEmpty) {
                  module['制造商'] = _convertManufacturerCode(parts[3]);
                }
                
                // PartNumber
                if (parts.length > 4 && parts[4].isNotEmpty) {
                  module['型号'] = parts[4].trim();
                }
                
                // Speed
                if (parts.length > 5 && parts[5].isNotEmpty) {
                  module['标称频率'] = '${parts[5]} MHz';
                }
                
                if (module.isNotEmpty) modules.add(module);
              }
            }
          }
        }
      } catch (_) {}
    }
    
    setState(() => _ramModules = modules);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  // 内存条制造商代码转换
  String _convertManufacturerCode(String code) {
    final manufacturers = {
      '0x80AD': 'SK Hynix',
      '0x80CE': 'Samsung',
      '0x802C': 'Micron',
      '0x80BA': 'ADATA',
      '0x8551': 'Qimonda',
      '0x8001': 'AMD',
      '0x8089': 'Intel',
      '0x80CB': 'A-DATA',
      '0x8304': 'Ramaxel',
      '0x830B': 'Nanya',
      '0x80A8': 'ASint',
      '0x859B': 'Crucial',
      '0x014F': 'Transcend',
      '0x00CE': 'Samsung',
      '0x00AD': 'SK Hynix',
      '0x002C': 'Micron',
      'Samsung': 'Samsung',
      'SK Hynix': 'SK Hynix',
      'Micron': 'Micron',
      'Kingston': 'Kingston',
      'Corsair': 'Corsair',
      'G.Skill': 'G.Skill',
      'Crucial': 'Crucial',
      'ADATA': 'ADATA',
      'Team': 'Team',
      'Patriot': 'Patriot',
    };
    
    // 先检查完全匹配
    if (manufacturers.containsKey(code)) {
      return manufacturers[code]!;
    }
    
    // 检查包含关系
    for (final entry in manufacturers.entries) {
      if (code.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }
    
    // 如果是 0x 开头但未识别，标注为未知
    if (code.startsWith('0x')) {
      return '$code (未知)';
    }
    
    return code;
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
        title: const Text('系统信息'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllInfo,
            tooltip: '刷新',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildInfoCard(theme, '系统信息', Icons.computer, _systemInfo),
                  const SizedBox(height: 16),
                  _buildInfoCard(theme, 'CPU信息', Icons.memory, _cpuInfo),
                  const SizedBox(height: 16),
                  _buildInfoCard(theme, '显卡信息', Icons.tv, _gpuInfo),
                  const SizedBox(height: 16),
                  _buildInfoCard(theme, '主板信息', Icons.developer_board, _motherboardInfo),
                  const SizedBox(height: 16),
                  _buildRamModulesCard(theme),
                  const SizedBox(height: 16),
                  _buildInfoCard(theme, '内存使用', Icons.storage, _memoryInfo),
                  const SizedBox(height: 16),
                  _buildInfoCard(theme, '磁盘信息', Icons.disc_full, _diskInfo),
                  const SizedBox(height: 16),
                  _buildEnvVarsCard(theme),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoCard(ThemeData theme, String title, IconData icon, Map<String, String> info) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const Divider(),
            if (info.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('加载中...'),
              )
            else
              ...info.entries.map((entry) => _buildInfoRow(theme, entry.key, entry.value)),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(ThemeData theme, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () => _copyToClipboard(value),
            tooltip: '复制',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildRamModulesCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.memory_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('内存条', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_ramModules.isNotEmpty)
                  Text('${_ramModules.length} 条', style: theme.textTheme.bodySmall),
              ],
            ),
            const Divider(),
            if (_ramModules.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('未检测到内存条信息'),
              )
            else
              ..._ramModules.asMap().entries.map((entry) {
                final index = entry.key;
                final module = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.colorScheme.outline.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '内存条 #${index + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (module['插槽'] != null) ...[
                            const SizedBox(width: 8),
                            Text(module['插槽']!, style: theme.textTheme.bodySmall),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          if (module['容量'] != null)
                            _buildRamInfoChip(theme, '容量', module['容量']!),
                          if (module['制造商'] != null)
                            _buildRamInfoChip(theme, '制造商', module['制造商']!),
                          if (module['型号'] != null)
                            _buildRamInfoChip(theme, '型号', module['型号']!),
                          if (module['实际频率'] != null)
                            _buildRamInfoChip(theme, '频率', module['实际频率']!),
                          if (module['标称频率'] != null && module['标称频率'] != module['实际频率'])
                            _buildRamInfoChip(theme, '标称', module['标称频率']!),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildRamInfoChip(ThemeData theme, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 12,
            color: theme.textTheme.bodySmall?.color,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildEnvVarsCard(ThemeData theme) {
    final displayVars = _showAllEnvVars 
        ? _envVars 
        : Map.fromEntries(_envVars.entries.take(10));
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('环境变量', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() => _showAllEnvVars = !_showAllEnvVars),
                  icon: Icon(_showAllEnvVars ? Icons.expand_less : Icons.expand_more),
                  label: Text(_showAllEnvVars ? '收起' : '显示全部 (${_envVars.length})'),
                ),
              ],
            ),
            const Divider(),
            ...displayVars.entries.map((entry) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.key,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 16),
                            onPressed: () => _copyToClipboard('${entry.key}=${entry.value}'),
                            tooltip: '复制',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        entry.value,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
