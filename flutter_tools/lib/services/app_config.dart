class AppConfig {
  const AppConfig._();

  static const String translateUrl =
      String.fromEnvironment('DUOMI_TRANSLATE_URL');
  static const String weatherUrl = String.fromEnvironment('DUOMI_WEATHER_URL');
  static const String updateUrl = String.fromEnvironment('DUOMI_UPDATE_URL');
  static const String notificationUrl =
      String.fromEnvironment('DUOMI_NOTIFICATION_URL');
  static const String appStatusUrl =
      String.fromEnvironment('DUOMI_APP_STATUS_URL');

  static const bool baiduAnalyticsEnabled = bool.fromEnvironment(
    'DUOMI_BAIDU_ANALYTICS_ENABLED',
    defaultValue: false,
  );
  static const String baiduAnalyticsSiteId =
      String.fromEnvironment('DUOMI_BAIDU_ANALYTICS_SITE_ID');
  static const String baiduAnalyticsUrl = String.fromEnvironment(
    'DUOMI_BAIDU_ANALYTICS_URL',
    defaultValue: 'https://hm.baidu.com/hm.gif',
  );
}
