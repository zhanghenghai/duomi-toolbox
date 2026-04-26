// Widget Container 管理服务
// 负责启动、管理 C# WidgetContainer.exe 进程并与之通信
// 替代原有的 widget_host_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;

/// Widget Container 管理服务
/// 通过 TCP Socket 与 C# WidgetContainer.exe 通信
class WidgetContainerService {
  static final WidgetContainerService _instance = WidgetContainerService._internal();
  static WidgetContainerService get instance => _instance;
  WidgetContainerService._internal();
  
  /// IPC 通信端口
  static const int _port = 19528;
  
  /// 重连间隔（毫秒）
  static const int _reconnectIntervalMs = 3000;
  
  /// 最大重连次数
  static const int _maxReconnectAttempts = 5;
  
  Process? _process;
  Socket? _socket;
  bool _isConnected = false;
  bool _isStarting = false;
  int _reconnectAttempts = 0;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  DateTime? _lastHeartbeat;
  
  final _responseController = StreamController<Map<String, dynamic>>.broadcast();
  final _connectionStateController = StreamController<bool>.broadcast();
  final _boundsChangedController = StreamController<Map<String, dynamic>>.broadcast();
  
  /// 是否已连接
  bool get isConnected => _isConnected;
  
  /// 响应流
  Stream<Map<String, dynamic>> get responses => _responseController.stream;
  
  /// 连接状态流
  Stream<bool> get connectionState => _connectionStateController.stream;
  
  /// 边界变化流 - 当小部件位置或大小改变时触发
  Stream<Map<String, dynamic>> get boundsChanged => _boundsChangedController.stream;
  
  /// 最后心跳时间
  DateTime? get lastHeartbeat => _lastHeartbeat;
  
  /// 启动 WidgetContainer
  Future<bool> start() async {
    if (_isStarting) {
      debugPrint('[WidgetContainerService] 正在启动中...');
      return false;
    }
    
    if (_process != null && _isConnected) {
      debugPrint('[WidgetContainerService] 已经在运行中');
      return true;
    }
    
    _isStarting = true;
    
    try {
      // 查找 WidgetContainer.exe
      final exePath = await _findWidgetContainerPath();
      if (exePath == null) {
        debugPrint('[WidgetContainerService] 未找到 WidgetContainer.exe');
        _isStarting = false;
        return false;
      }
      
      debugPrint('[WidgetContainerService] 启动: $exePath');
      
      // 启动进程（不等待，使用 detached 模式让进程在后台运行）
      try {
        _process = await Process.start(
          exePath,
          [],
          mode: ProcessStartMode.detached,
        );
        debugPrint('[WidgetContainerService] 进程启动成功');
      } catch (e) {
        debugPrint('[WidgetContainerService] 进程启动失败: $e');
        _isStarting = false;
        return false;
      }
      
      _isStarting = false;
      
      // 在后台异步尝试连接（不阻塞返回）
      debugPrint('[WidgetContainerService] 进程已启动，后台尝试连接...');
      _connectInBackground();
      
      // 进程启动成功就返回 true，不等待连接结果
      return true;
    } catch (e) {
      debugPrint('[WidgetContainerService] 启动失败: $e');
      _isStarting = false;
      return false;
    }
  }
  
  /// 后台异步连接（不阻塞主流程）
  Future<void> _connectInBackground() async {
    // 等待一小段时间让 IPC 服务器启动
    await Future.delayed(const Duration(seconds: 2));
    
    // 尝试连接
    final connected = await _connect();
    
    if (connected) {
      debugPrint('[WidgetContainerService] 后台连接成功');
      _startHeartbeatMonitor();
    } else {
      debugPrint('[WidgetContainerService] 后台连接失败，将自动重试');
      // 连接失败会触发自动重连机制
    }
  }
  
  /// 查找 WidgetContainer.exe 路径
  /// 开发模式：固定在 tools 目录查找
  /// 生产模式：在主程序同级目录查找
  Future<String?> _findWidgetContainerPath() async {
    // 收集所有可能的路径
    final List<String> possiblePaths = [];

    // 获取主程序所在目录
    String exeDir = '';
    try {
      final exePath = Platform.resolvedExecutable;
      exeDir = path.dirname(exePath);
      debugPrint('[WidgetContainerService] 主程序目录: $exeDir');
    } catch (e) {
      debugPrint('[WidgetContainerService] 获取可执行文件路径失败: $e');
    }

    // 判断是否为开发模式（Debug 构建）
    bool isDebugMode = false;
    try {
      // 如果主程序路径包含 Debug，则认为是开发模式
      isDebugMode = exeDir.contains('Debug') || exeDir.contains('debug');
    } catch (e) {
      debugPrint('[WidgetContainerService] 判断运行模式失败: $e');
    }

    if (isDebugMode) {
      // 【开发模式】只在 tools 目录查找
      debugPrint('[WidgetContainerService] 开发模式：仅在 tools 目录查找');
      possiblePaths.add('tools\\WidgetContainer.exe');
      possiblePaths.add('tools/WidgetContainer.exe');
    } else {
      // 【生产模式】按优先级查找
      debugPrint('[WidgetContainerService] 生产模式：按优先级查找');
      
      // 优先级1：主程序同级目录（打包后的标准位置）
      if (exeDir.isNotEmpty) {
        possiblePaths.add('$exeDir\\WidgetContainer.exe');
        possiblePaths.add('$exeDir/WidgetContainer.exe');
      }

      // 优先级2：相对路径（当前工作目录）
      possiblePaths.add('WidgetContainer.exe');

      // 优先级3：主程序的 tools 子目录
      if (exeDir.isNotEmpty) {
        possiblePaths.add('$exeDir\\tools\\WidgetContainer.exe');
        possiblePaths.add('$exeDir/tools/WidgetContainer.exe');
      }
      possiblePaths.add('tools\\WidgetContainer.exe');
      possiblePaths.add('tools/WidgetContainer.exe');
    }
    
    debugPrint('[WidgetContainerService] 查找 WidgetContainer.exe:');
    for (int i = 0; i < possiblePaths.length; i++) {
      debugPrint('  ${i + 1}. ${possiblePaths[i]}');
    }
    
    // 按顺序检查每个路径
    for (final checkPath in possiblePaths) {
      if (await File(checkPath).exists()) {
        debugPrint('[WidgetContainerService] ✓ 找到 WidgetContainer.exe: $checkPath');
        return checkPath;
      }
    }
    
    debugPrint('[WidgetContainerService] ✗ 未找到 WidgetContainer.exe');
    return null;
  }
  
  /// 连接到 WidgetContainer
  Future<bool> _connect() async {
    // 尝试多次连接（减少单次超时时间，增加重试次数）
    for (int attempt = 1; attempt <= 5; attempt++) {
      try {
        debugPrint('[WidgetContainerService] 尝试连接 (${attempt}/5): localhost:$_port...');
        _socket = await Socket.connect(
          InternetAddress.loopbackIPv4, 
          _port,
          timeout: const Duration(seconds: 2),  // 减少单次超时到2秒
        );
        _isConnected = true;
        _reconnectAttempts = 0;
        _connectionStateController.add(true);
        
        debugPrint('[WidgetContainerService] 连接成功');
        
        // 设置消息监听
        _setupSocketListener();
        
        return true;
      } catch (e) {
        debugPrint('[WidgetContainerService] 连接尝试 $attempt 失败: $e');
        
        if (attempt < 5) {
          // 等待后重试（逐渐增加等待时间）
          await Future.delayed(Duration(milliseconds: 300 * attempt));
        }
      }
    }
    
    debugPrint('[WidgetContainerService] 连接失败: 已达到最大重试次数');
    _isConnected = false;
    _connectionStateController.add(false);
    
    // 连接失败后触发自动重连
    _scheduleReconnect();
    
    return false;
  }
  
  /// 设置 Socket 监听器
  void _setupSocketListener() {
    // 消息缓冲区
    final buffer = StringBuffer();
    
    _socket!.listen(
      (data) {
        try {
          final message = utf8.decode(data);
          buffer.write(message);
          
          // 处理完整的 JSON 消息（以换行符分隔）
          final content = buffer.toString();
          final lines = content.split('\n');
          buffer.clear();
          
          for (int i = 0; i < lines.length; i++) {
            final line = lines[i].trim();
            if (line.isEmpty) continue;
            
            // 最后一行可能不完整
            if (i == lines.length - 1 && !content.endsWith('\n')) {
              buffer.write(line);
              continue;
            }
            
            try {
              final json = jsonDecode(line) as Map<String, dynamic>;
              _handleResponse(json);
            } catch (e) {
              debugPrint('[WidgetContainerService] 解析 JSON 失败: $e');
            }
          }
        } catch (e) {
          debugPrint('[WidgetContainerService] 解析响应失败: $e');
        }
      },
      onError: (e) {
        debugPrint('[WidgetContainerService] 连接错误: $e');
        _handleDisconnect();
      },
      onDone: () {
        debugPrint('[WidgetContainerService] 连接断开');
        _handleDisconnect();
      },
    );
  }
  
  /// 处理响应
  void _handleResponse(Map<String, dynamic> response) {
    final action = response['action'] as String?;
    
    // 处理心跳
    if (action == 'heartbeat') {
      _lastHeartbeat = DateTime.now();
      debugPrint('[WidgetContainerService] 收到心跳');
      return;
    }
    
    // 处理边界变化通知
    if (action == 'bounds_changed') {
      final id = response['id'] as String?;
      final x = (response['x'] as num?)?.toDouble();
      final y = (response['y'] as num?)?.toDouble();
      final width = (response['width'] as num?)?.toDouble();
      final height = (response['height'] as num?)?.toDouble();
      
      if (id != null && x != null && y != null && width != null && height != null) {
        debugPrint('[WidgetContainerService] 小部件边界变化: $id -> ($x, $y, $width, $height)');
        _boundsChangedController.add({
          'id': id,
          'x': x,
          'y': y,
          'width': width,
          'height': height,
        });
      }
      return;
    }
    
    // 转发其他响应
    _responseController.add(response);
  }
  
  /// 处理断开连接
  void _handleDisconnect() {
    _isConnected = false;
    _socket = null;
    _connectionStateController.add(false);
    
    // 尝试重连
    _scheduleReconnect();
  }
  
  /// 安排重连
  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      debugPrint('[WidgetContainerService] 达到最大重连次数，停止重连');
      return;
    }
    
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: _reconnectIntervalMs), () async {
      _reconnectAttempts++;
      debugPrint('[WidgetContainerService] 尝试重连 ($_reconnectAttempts/$_maxReconnectAttempts)...');
      
      // 先尝试直接连接
      if (await _connect()) {
        return;
      }
      
      // 如果连接失败，尝试重新启动进程
      if (_reconnectAttempts >= 2) {
        debugPrint('[WidgetContainerService] 尝试重新启动进程...');
        _process?.kill();
        _process = null;
        await start();
      } else {
        _scheduleReconnect();
      }
    });
  }
  
  /// 启动心跳监控
  void _startHeartbeatMonitor() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_lastHeartbeat != null) {
        final elapsed = DateTime.now().difference(_lastHeartbeat!);
        if (elapsed.inSeconds > 15) {
          debugPrint('[WidgetContainerService] 心跳超时，连接可能已断开');
          _handleDisconnect();
        }
      }
    });
  }
  
  /// 发送命令
  Future<bool> _sendCommand(Map<String, dynamic> command) async {
    // 如果未连接，先尝试启动
    if (!_isConnected || _socket == null) {
      debugPrint('[WidgetContainerService] 未连接，尝试启动服务...');
      if (!await start()) {
        debugPrint('[WidgetContainerService] 启动服务失败');
        return false;
      }
      
      // 启动成功后，等待连接建立（最多等待10秒）
      debugPrint('[WidgetContainerService] 等待连接建立...');
      final startTime = DateTime.now();
      while (!_isConnected && DateTime.now().difference(startTime).inSeconds < 10) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
      
      if (!_isConnected) {
        debugPrint('[WidgetContainerService] 等待连接超时');
        return false;
      }
      
      debugPrint('[WidgetContainerService] 连接已建立，准备发送命令');
    }
    
    try {
      final data = '${jsonEncode(command)}\n';
      _socket!.write(data);
      debugPrint('[WidgetContainerService] 发送命令: ${command['action']}');
      return true;
    } catch (e) {
      debugPrint('[WidgetContainerService] 发送命令失败: $e');
      return false;
    }
  }
  
  /// 添加小部件
  Future<bool> addWidget({
    required String type,
    String? id,
    double x = 100,
    double y = 100,
    double width = 320,
    double height = 200,
    double opacity = 0.9,
    bool alwaysOnTop = false,  // 默认不置顶
    Map<String, dynamic>? config,
  }) {
    return _sendCommand({
      'action': 'add',
      'id': id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      'type': type,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'opacity': opacity,
      'alwaysOnTop': alwaysOnTop,
      'config': config ?? {},
    });
  }
  
  /// 移除小部件
  Future<bool> removeWidget(String id) {
    return _sendCommand({
      'action': 'remove',
      'id': id,
    });
  }
  
  /// 移动小部件
  Future<bool> moveWidget(String id, double x, double y) {
    return _sendCommand({
      'action': 'move',
      'id': id,
      'x': x,
      'y': y,
    });
  }
  
  /// 调整小部件大小
  Future<bool> resizeWidget(String id, double width, double height) {
    return _sendCommand({
      'action': 'resize',
      'id': id,
      'width': width,
      'height': height,
    });
  }
  
  /// 更新小部件配置
  Future<bool> updateWidget(String id, {double? opacity, bool? alwaysOnTop, Map<String, dynamic>? config}) {
    final command = <String, dynamic>{
      'action': 'update',
      'id': id,
    };
    if (opacity != null) command['opacity'] = opacity;
    if (alwaysOnTop != null) command['alwaysOnTop'] = alwaysOnTop;
    if (config != null) command['config'] = config;
    return _sendCommand(command);
  }
  
  /// 设置小部件置顶状态
  Future<bool> setWidgetAlwaysOnTop(String id, bool alwaysOnTop) {
    return updateWidget(id, alwaysOnTop: alwaysOnTop);
  }
  
  /// 锁定/解锁单个小部件的位置
  Future<bool> setWidgetPositionLocked(String id, bool locked) {
    return _sendCommand({
      'action': 'lock',
      'id': id,
      'locked': locked,
    });
  }
  
  /// 锁定/解锁所有小部件的位置
  Future<bool> setAllWidgetsPositionLocked(bool locked) {
    return _sendCommand({
      'action': 'lockAll',
      'locked': locked,
    });
  }
  
  /// 获取小部件列表
  Future<bool> listWidgets() {
    return _sendCommand({'action': 'list'});
  }
  
  /// 获取当前小部件列表（同步方法，等待响应）
  Future<List<String>> getActiveWidgetIds() async {
    final completer = Completer<List<String>>();
    
    // 监听响应
    late StreamSubscription<Map<String, dynamic>> subscription;
    subscription = responses.listen((response) {
      if (response['action'] == 'list' && response['status'] == 'ok') {
        final widgets = response['widgets'] as List<dynamic>? ?? [];
        debugPrint('[WidgetContainerService] 收到小部件列表: $widgets');
        // 兼容大小写：尝试 'Id' 和 'id'
        final ids = widgets.map((w) {
          final map = w as Map<String, dynamic>;
          return (map['Id'] ?? map['id'] ?? '') as String;
        }).where((id) => id.isNotEmpty).toList();
        debugPrint('[WidgetContainerService] 解析的小部件 ID: $ids');
        completer.complete(ids);
        subscription.cancel();
      }
    });
    
    // 发送 list 命令
    final sent = await listWidgets();
    if (!sent) {
      subscription.cancel();
      return [];
    }
    
    // 等待响应（最多 2 秒）
    try {
      return await completer.future.timeout(const Duration(seconds: 2));
    } catch (e) {
      debugPrint('[WidgetContainerService] 获取小部件列表超时: $e');
      subscription.cancel();
      return [];
    }
  }
  
  /// 退出 WidgetContainer
  Future<bool> exit() {
    return _sendCommand({'action': 'exit'});
  }
  
  /// 停止服务
  Future<void> stop() async {
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    
    await exit();
    await Future.delayed(const Duration(milliseconds: 500));
    
    await _socket?.close();
    _socket = null;
    _isConnected = false;
    _connectionStateController.add(false);
    
    _process?.kill();
    _process = null;
  }
  
  /// 释放资源
  Future<void> dispose() async {
    await stop();
    await _responseController.close();
    await _connectionStateController.close();
    await _boundsChangedController.close();
  }
}
