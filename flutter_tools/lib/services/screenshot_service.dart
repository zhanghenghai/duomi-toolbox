import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';
import 'package:path/path.dart' as path;

/// 截图模式
enum ScreenshotMode {
  fullscreen, // 全屏截图
  drag, // 拖拽区域截图
  region, // 指定区域截图
}

/// 截图选项
class ScreenshotOptions {
  final ScreenshotMode mode;
  final int delay;
  final Rectangle? region;
  final String? outputPath;
  final bool useBase64;

  ScreenshotOptions({
    required this.mode,
    this.delay = 0,
    this.region,
    this.outputPath,
    this.useBase64 = true,
  });

  ScreenshotOptions copyWith({
    ScreenshotMode? mode,
    int? delay,
    Rectangle? region,
    String? outputPath,
    bool? useBase64,
  }) {
    return ScreenshotOptions(
      mode: mode ?? this.mode,
      delay: delay ?? this.delay,
      region: region ?? this.region,
      outputPath: outputPath ?? this.outputPath,
      useBase64: useBase64 ?? this.useBase64,
    );
  }
}

/// 矩形区域
class Rectangle {
  final int x;
  final int y;
  final int width;
  final int height;

  Rectangle(this.x, this.y, this.width, this.height);

  @override
  String toString() => 'Rectangle($x, $y, $width, $height)';
}

/// 截图异常
class ScreenshotException implements Exception {
  final String message;
  final int errorCode;
  final String? details;

  ScreenshotException(
    this.message, {
    required this.errorCode,
    this.details,
  });

  String get userMessage {
    switch (errorCode) {
      case 1:
        return '权限不足，请检查系统权限设置';
      case 2:
        return '文件保存失败，请检查路径和权限';
      case 3:
        return '参数错误，请检查输入';
      case -1:
        return '操作超时，请重试';
      default:
        return '未知错误: $message';
    }
  }

  @override
  String toString() {
    if (details != null) {
      return '$userMessage\n详情: $details';
    }
    return userMessage;
  }
}

/// 截图服务
class ScreenshotService {
  static const String _toolName = 'ScreenCaptureTool.exe';
  static const Duration _timeout = Duration(seconds: 10);

  late final String _toolPath;

  ScreenshotService() {
    _toolPath = _getToolPath();
  }

  /// 获取工具路径
  String _getToolPath() {
    // 开发环境
    final devPath = path.join('tools', _toolName);
    if (File(devPath).existsSync()) {
      return path.absolute(devPath);
    }

    // 生产环境（打包后）
    final exePath = Platform.resolvedExecutable;
    final exeDir = path.dirname(exePath);
    final prodPath =
        path.join(exeDir, 'data', 'flutter_assets', 'tools', _toolName);
    if (File(prodPath).existsSync()) {
      return prodPath;
    }

    throw Exception('找不到截图工具: $_toolName');
  }

  /// 验证工具是否存在
  bool isToolAvailable() {
    try {
      return File(_toolPath).existsSync();
    } catch (e) {
      return false;
    }
  }

  /// 执行截图
  Future<Uint8List> capture(ScreenshotOptions options) async {
    if (!isToolAvailable()) {
      throw ScreenshotException(
        '截图工具不可用',
        errorCode: -1,
        details: '工具路径: $_toolPath',
      );
    }

    final args = _buildArguments(options);

    try {
      final result = await Process.run(
        _toolPath,
        args,
        stdoutEncoding: null, // 二进制输出
      ).timeout(_timeout);

      if (result.exitCode != 0) {
        final error = result.stderr.toString();
        throw ScreenshotException(
          '截图失败',
          errorCode: result.exitCode,
          details: error,
        );
      }

      // 如果保存到文件，从文件读取
      if (options.outputPath != null) {
        final file = File(options.outputPath!);
        if (!file.existsSync()) {
          throw ScreenshotException(
            '截图文件未生成',
            errorCode: 2,
            details: '文件路径: ${options.outputPath}',
          );
        }
        return await file.readAsBytes();
      }

      // 如果使用 Base64，解码标准输出
      if (options.useBase64) {
        final stdout = result.stdout;
        if (stdout is List<int>) {
          final base64String = utf8.decode(stdout).trim();
          if (base64String.isEmpty) {
            throw ScreenshotException(
              '截图数据为空',
              errorCode: -1,
              details: '工具未返回任何数据',
            );
          }
          try {
            return base64Decode(base64String);
          } catch (e) {
            throw ScreenshotException(
              'Base64 解码失败',
              errorCode: -1,
              details: e.toString(),
            );
          }
        }
      }

      throw ScreenshotException(
        '无效的输出配置',
        errorCode: -1,
      );
    } on TimeoutException {
      throw ScreenshotException(
        '截图超时',
        errorCode: -1,
        details: '操作超过 ${_timeout.inSeconds} 秒',
      );
    } catch (e) {
      if (e is ScreenshotException) rethrow;
      throw ScreenshotException(
        '截图失败',
        errorCode: -1,
        details: e.toString(),
      );
    }
  }

  /// 构建命令行参数
  List<String> _buildArguments(ScreenshotOptions options) {
    final args = <String>[];

    // 模式
    switch (options.mode) {
      case ScreenshotMode.fullscreen:
        args.add('--mode=fullscreen');
        break;
      case ScreenshotMode.drag:
        args.add('--mode=drag');
        break;
      case ScreenshotMode.region:
        args.add('--mode=region');
        if (options.region != null) {
          args.add('--x=${options.region!.x}');
          args.add('--y=${options.region!.y}');
          args.add('--width=${options.region!.width}');
          args.add('--height=${options.region!.height}');
        }
        break;
    }

    // 延时
    if (options.delay > 0) {
      args.add('--delay=${options.delay}');
    }

    // 输出
    if (options.outputPath != null) {
      args.add('--output=${options.outputPath}');
    }
    if (options.useBase64) {
      args.add('--base64');
    }

    return args;
  }

  /// 全屏截图
  Future<Uint8List> captureFullscreen({int delay = 0}) {
    return capture(ScreenshotOptions(
      mode: ScreenshotMode.fullscreen,
      delay: delay,
    ));
  }

  /// 拖拽区域截图
  Future<Uint8List> captureDrag({int delay = 0}) {
    return capture(ScreenshotOptions(
      mode: ScreenshotMode.drag,
      delay: delay,
    ));
  }

  /// 指定区域截图
  Future<Uint8List> captureRegion(
    Rectangle region, {
    int delay = 0,
  }) {
    return capture(ScreenshotOptions(
      mode: ScreenshotMode.region,
      region: region,
      delay: delay,
    ));
  }

  /// 保存截图到文件
  Future<void> captureToFile(
    String outputPath,
    ScreenshotOptions options,
  ) async {
    await capture(options.copyWith(
      outputPath: outputPath,
      useBase64: false,
    ));
  }
}
