import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_tools/services/app_config.dart';

class ProxyApiConfig {
  const ProxyApiConfig({
    required this.translateUrl,
    required this.weatherUrl,
    required this.sourceDescription,
  });

  final Uri? translateUrl;
  final Uri? weatherUrl;
  final String sourceDescription;

  static const String defaultTranslateUrl = AppConfig.translateUrl;
  static const String defaultWeatherUrl = AppConfig.weatherUrl;

  static ProxyApiConfig? _cached;

  static Future<ProxyApiConfig> load({bool forceRefresh = false}) async {
    if (!forceRefresh && _cached != null) {
      return _cached!;
    }

    _cached = ProxyApiConfig(
      translateUrl: _parseOptionalUrl(defaultTranslateUrl),
      weatherUrl: _parseOptionalUrl(defaultWeatherUrl),
      sourceDescription: 'dart-define',
    );
    return _cached!;
  }

  static Uri? _parseOptionalUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return Uri.parse(trimmed);
  }
}

class ProxyApiException implements Exception {
  ProxyApiException(this.message, {this.statusCode, this.errorCode});

  final String message;
  final int? statusCode;
  final String? errorCode;

  @override
  String toString() {
    final parts = <String>[message];
    if (errorCode != null && errorCode!.isNotEmpty) {
      parts.add('code=$errorCode');
    }
    if (statusCode != null) {
      parts.add('status=$statusCode');
    }
    return parts.join(', ');
  }
}

class ProxyTranslateResponse {
  ProxyTranslateResponse({
    required this.from,
    required this.to,
    required this.result,
    required this.transResult,
  });

  final String from;
  final String to;
  final String result;
  final List<Map<String, dynamic>> transResult;

  factory ProxyTranslateResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = (json['transResult'] as List<dynamic>? ?? const []);
    return ProxyTranslateResponse(
      from: (json['from'] ?? '').toString(),
      to: (json['to'] ?? '').toString(),
      result: (json['result'] ?? '').toString(),
      transResult: rawResults
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
    );
  }
}

class ProxyWeatherResponse {
  ProxyWeatherResponse({
    required this.cityId,
    required this.cityName,
    required this.updateTime,
    required this.daily,
  });

  final String cityId;
  final String cityName;
  final String updateTime;
  final List<Map<String, dynamic>> daily;

  factory ProxyWeatherResponse.fromJson(Map<String, dynamic> json) {
    final rawDaily = (json['daily'] as List<dynamic>? ?? const []);
    return ProxyWeatherResponse(
      cityId: (json['cityId'] ?? '').toString(),
      cityName: (json['cityName'] ?? '').toString(),
      updateTime: (json['updateTime'] ?? '').toString(),
      daily: rawDaily
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
    );
  }
}

class ProxyApiService {
  ProxyApiService._();

  static final ProxyApiService instance = ProxyApiService._();

  Future<ProxyApiConfig> loadConfig({bool forceRefresh = false}) {
    return ProxyApiConfig.load(forceRefresh: forceRefresh);
  }

  Future<ProxyTranslateResponse> translate({
    required String query,
    required String from,
    required String to,
  }) async {
    final config = await loadConfig();
    final translateUrl = config.translateUrl;
    if (translateUrl == null) {
      throw ProxyApiException(
        '翻译接口未配置，请通过 DUOMI_TRANSLATE_URL 配置代理地址',
        errorCode: 'CONFIG_MISSING',
      );
    }

    final response = await http
        .post(
          translateUrl,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'q': query,
            'from': from,
            'to': to,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final data = _decodeResponse(response);
    _throwIfNeeded(data, response.statusCode, fallbackMessage: '缈昏瘧浠ｇ悊璋冪敤澶辫触');
    return ProxyTranslateResponse.fromJson(data);
  }

  Future<ProxyWeatherResponse> fetchWeather({
    String? cityId,
    String? cityName,
    double? latitude,
    double? longitude,
    int days = 3,
  }) async {
    final config = await loadConfig();
    final weatherUrl = config.weatherUrl;
    if (weatherUrl == null) {
      throw ProxyApiException(
        '天气接口未配置，请通过 DUOMI_WEATHER_URL 配置代理地址',
        errorCode: 'CONFIG_MISSING',
      );
    }

    final payload = <String, dynamic>{'days': days};

    if (_hasText(cityId)) {
      payload['cityId'] = cityId;
    }
    if (_hasText(cityName)) {
      payload['cityName'] = cityName;
    }
    if (latitude != null && longitude != null) {
      payload['latitude'] = latitude;
      payload['longitude'] = longitude;
    }

    final response = await http
        .post(
          weatherUrl,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));

    final data = _decodeResponse(response);
    _throwIfNeeded(data, response.statusCode, fallbackMessage: '澶╂皵浠ｇ悊璋冪敤澶辫触');
    return ProxyWeatherResponse.fromJson(data);
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Fall through and report a friendlier error below.
    }

    throw ProxyApiException(
      '浠ｇ悊鏈嶅姟杩斿洖浜嗘棤娉曡В鏋愮殑鍝嶅簲鍐呭',
      statusCode: response.statusCode,
    );
  }

  void _throwIfNeeded(
    Map<String, dynamic> json,
    int statusCode, {
    required String fallbackMessage,
  }) {
    final success = json['success'] == true;
    if (success && statusCode >= 200 && statusCode < 300) {
      return;
    }

    throw ProxyApiException(
      (json['error'] ?? fallbackMessage).toString(),
      statusCode: statusCode,
      errorCode: json['errorCode']?.toString(),
    );
  }

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;
}
