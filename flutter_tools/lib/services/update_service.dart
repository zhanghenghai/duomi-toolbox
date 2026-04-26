import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tools/models/update_info.dart';
import 'package:flutter_tools/services/app_config.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 软件更新服务
class UpdateService {
  static final UpdateService instance = UpdateService._();
  UpdateService._();

  // 更新检查 API 地址，通过 --dart-define=DUOMI_UPDATE_URL 注入
  static const String _updateApiUrl = AppConfig.updateUrl;

  // 稍后提醒的时间间隔（小时）
  static const int _remindLaterHours = 24;

  /// 检查更新
  Future<UpdateInfo?> checkForUpdate() async {
    try {
      if (_updateApiUrl.trim().isEmpty) {
        debugPrint('[UpdateService] 更新接口未配置，跳过检查');
        return null;
      }

      // 获取当前版本号
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      debugPrint('[UpdateService] ========== 开始检查更新 ==========');
      debugPrint('[UpdateService] 当前版本: $currentVersion');
      debugPrint('[UpdateService] 请求地址: $_updateApiUrl');
      debugPrint('[UpdateService] 请求方法: GET');

      // 使用 GET 请求获取更新信息
      final response = await http
          .get(
            Uri.parse(_updateApiUrl),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[UpdateService] 响应状态码: ${response.statusCode}');
      debugPrint('[UpdateService] 响应内容: ${response.body}');

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;

        if (jsonData['code'] == 200) {
          final data = jsonData['data'] as Map<String, dynamic>;

          // 手动设置当前版本号（因为静态 JSON 不知道客户端版本）
          data['currentVersion'] = currentVersion;

          // 比较版本号判断是否有更新
          final latestVersion = data['latestVersion'] as String;
          final hasUpdate = _compareVersions(currentVersion, latestVersion) < 0;
          data['hasUpdate'] = hasUpdate;

          final updateInfo = UpdateInfo.fromJson(jsonData);
          debugPrint(
              '[UpdateService] 解析成功 - 最新版本: ${updateInfo.latestVersion}');
          debugPrint('[UpdateService] 当前版本: $currentVersion');
          debugPrint('[UpdateService] 是否有更新: ${updateInfo.hasUpdate}');
          if (updateInfo.hasUpdate) {
            debugPrint('[UpdateService] 下载地址: ${updateInfo.downloadUrl}');
            debugPrint('[UpdateService] 文件大小: ${updateInfo.fileSizeFormatted}');
            debugPrint('[UpdateService] 发布时间: ${updateInfo.releaseDate}');
          }
          return updateInfo;
        } else {
          debugPrint('[UpdateService] 响应 code 不是 200: ${jsonData['code']}');
        }
      } else {
        debugPrint('[UpdateService] HTTP 状态码错误: ${response.statusCode}');
      }

      return null;
    } catch (e, stackTrace) {
      debugPrint('[UpdateService] 检查更新失败: $e');
      debugPrint('[UpdateService] 堆栈跟踪: $stackTrace');
      return null;
    }
  }

  /// 比较版本号
  /// 返回值: -1 表示 v1 < v2, 0 表示相等, 1 表示 v1 > v2
  int _compareVersions(String v1, String v2) {
    final parts1 = v1.split('.').map(int.parse).toList();
    final parts2 = v2.split('.').map(int.parse).toList();

    for (int i = 0; i < 3; i++) {
      final p1 = i < parts1.length ? parts1[i] : 0;
      final p2 = i < parts2.length ? parts2[i] : 0;

      if (p1 < p2) return -1;
      if (p1 > p2) return 1;
    }

    return 0;
  }

  /// 下载更新文件
  Future<String?> downloadUpdate(
    String downloadUrl,
    void Function(double progress) onProgress,
  ) async {
    HttpClient? httpClient;
    try {
      debugPrint('[UpdateService] ========== 开始下载更新 ==========');
      debugPrint('[UpdateService] 下载地址: $downloadUrl');

      final tempDir = await getTemporaryDirectory();
      final fileName = Uri.decodeComponent(downloadUrl.split('/').last);
      final filePath = '${tempDir.path}/$fileName';
      final file = File(filePath);

      debugPrint('[UpdateService] 保存路径: $filePath');

      // 如果文件已存在，先删除
      if (await file.exists()) {
        await file.delete();
        debugPrint('[UpdateService] 已删除旧文件');
      }

      // 创建自定义 HttpClient，配置 SSL 证书验证
      httpClient = HttpClient()
        ..badCertificateCallback = (cert, host, port) {
          // 在生产环境中，应该验证证书
          // 这里为了兼容性，暂时允许所有证书
          debugPrint('[UpdateService] SSL 证书验证跳过: $host:$port');
          return true;
        }
        ..connectionTimeout = const Duration(seconds: 30)
        ..idleTimeout = const Duration(seconds: 30);

      // 下载文件
      var uri = Uri.parse(downloadUrl);
      debugPrint('[UpdateService] 尝试使用 HTTPS 下载...');

      HttpClientRequest request;
      HttpClientResponse response;

      try {
        request = await httpClient.getUrl(uri);
        response = await request.close();
      } catch (e) {
        // 如果 HTTPS 失败，尝试使用 HTTP
        if (uri.scheme == 'https') {
          debugPrint('[UpdateService] HTTPS 失败，尝试使用 HTTP: $e');
          uri = uri.replace(scheme: 'http');
          debugPrint('[UpdateService] 新地址: $uri');
          httpClient.close();
          httpClient = HttpClient()
            ..connectionTimeout = const Duration(seconds: 30)
            ..idleTimeout = const Duration(seconds: 30);
          request = await httpClient.getUrl(uri);
          response = await request.close();
        } else {
          rethrow;
        }
      }

      if (response.statusCode != 200) {
        debugPrint('[UpdateService] 下载失败，状态码: ${response.statusCode}');
        throw Exception('下载失败: ${response.statusCode}');
      }

      final contentLength = response.contentLength;
      debugPrint('[UpdateService] 文件大小: $contentLength 字节');

      int downloadedBytes = 0;

      final sink = file.openWrite();
      await for (final chunk in response) {
        sink.add(chunk);
        downloadedBytes += chunk.length;

        if (contentLength > 0) {
          final progress = downloadedBytes / contentLength;
          onProgress(progress);

          // 每 10% 打印一次进度
          if ((progress * 100).toInt() % 10 == 0) {
            debugPrint(
                '[UpdateService] 下载进度: ${(progress * 100).toStringAsFixed(1)}%');
          }
        }
      }
      await sink.close();

      debugPrint('[UpdateService] 下载完成: $filePath');
      return filePath;
    } catch (e, stackTrace) {
      debugPrint('[UpdateService] 下载更新失败: $e');
      debugPrint('[UpdateService] 堆栈跟踪: $stackTrace');
      return null;
    } finally {
      httpClient?.close();
    }
  }

  /// 安装更新
  Future<bool> installUpdate(String filePath) async {
    try {
      debugPrint('[UpdateService] ========== 开始安装更新 ==========');
      debugPrint('[UpdateService] 安装文件路径: $filePath');

      if (!Platform.isWindows) {
        debugPrint('[UpdateService] 当前平台不支持自动安装: ${Platform.operatingSystem}');
        return false;
      }

      final file = File(filePath);
      if (!await file.exists()) {
        debugPrint('[UpdateService] 安装文件不存在: $filePath');
        return false;
      }

      debugPrint('[UpdateService] 启动安装程序...');
      // 启动安装程序
      await Process.start(filePath, [], mode: ProcessStartMode.detached);

      debugPrint('[UpdateService] 安装程序已启动，准备退出当前应用');
      // 退出当前应用
      exit(0);
    } catch (e, stackTrace) {
      debugPrint('[UpdateService] 安装更新失败: $e');
      debugPrint('[UpdateService] 堆栈跟踪: $stackTrace');
      return false;
    }
  }

  /// 检查是否应该显示更新提示
  /// 如果用户选择了"稍后提醒"，则在指定时间内不再提示
  Future<bool> shouldShowUpdatePrompt(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final remindLaterTime = prefs.getInt('update_remind_later_$version');

      if (remindLaterTime == null) {
        return true;
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final elapsed = now - remindLaterTime;
      final hours = elapsed / (1000 * 60 * 60);

      return hours >= _remindLaterHours;
    } catch (e) {
      debugPrint('[UpdateService] 检查提示状态失败: $e');
      return true;
    }
  }

  /// 设置稍后提醒
  Future<void> setRemindLater(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt('update_remind_later_$version', now);
    } catch (e) {
      debugPrint('[UpdateService] 设置稍后提醒失败: $e');
    }
  }

  /// 清除稍后提醒标记
  Future<void> clearRemindLater(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('update_remind_later_$version');
    } catch (e) {
      debugPrint('[UpdateService] 清除提醒标记失败: $e');
    }
  }

  /// 启动时自动检查更新
  Future<UpdateInfo?> checkUpdateOnStartup() async {
    try {
      debugPrint('[UpdateService] ========== 启动时检查更新 ==========');
      final updateInfo = await checkForUpdate();

      if (updateInfo != null && updateInfo.hasUpdate) {
        debugPrint('[UpdateService] 发现新版本: ${updateInfo.latestVersion}');
        final shouldShow =
            await shouldShowUpdatePrompt(updateInfo.latestVersion);
        debugPrint('[UpdateService] 是否显示更新提示: $shouldShow');
        if (shouldShow) {
          return updateInfo;
        } else {
          debugPrint('[UpdateService] 用户选择了稍后提醒，暂不显示');
        }
      } else {
        debugPrint('[UpdateService] 当前已是最新版本或检查失败');
      }

      return null;
    } catch (e, stackTrace) {
      debugPrint('[UpdateService] 启动检查更新失败: $e');
      debugPrint('[UpdateService] 堆栈跟踪: $stackTrace');
      return null;
    }
  }
}
