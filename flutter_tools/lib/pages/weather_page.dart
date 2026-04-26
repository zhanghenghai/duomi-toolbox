import 'package:flutter/material.dart';
import 'package:flutter_tools/services/proxy_api_service.dart';

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  static const String _defaultLocation = '101010100';
  static const String _defaultCityName = '北京';

  ProxyWeatherResponse? _weatherResponse;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await ProxyApiService.instance.fetchWeather(
        cityId: _defaultLocation,
        cityName: _defaultCityName,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _weatherResponse = response;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = '获取天气失败: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  IconData _getWeatherIcon(String? text) {
    if (text == null || text.isEmpty) {
      return Icons.wb_sunny;
    }

    if (text.contains('晴')) {
      return Icons.wb_sunny;
    }
    if (text.contains('云') || text.contains('阴')) {
      return Icons.cloud;
    }
    if (text.contains('雷')) {
      return Icons.flash_on;
    }
    if (text.contains('雪')) {
      return Icons.ac_unit;
    }
    if (text.contains('雨') || text.contains('雾')) {
      return Icons.umbrella;
    }
    if (text.contains('风')) {
      return Icons.air;
    }
    return Icons.wb_cloudy;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('天气预报'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadWeather,
            ),
          ],
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 60, color: Colors.red.shade300),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _loadWeather,
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    final weatherResponse = _weatherResponse;
    if (weatherResponse == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final theme = Theme.of(context);
    final cityName = weatherResponse.cityName.isEmpty
        ? _defaultCityName
        : weatherResponse.cityName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('天气预报'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadWeather,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.wb_sunny,
                    color: theme.colorScheme.primary, size: 32),
                const SizedBox(width: 12),
                Text(
                  '3 天天气预报',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$cityName (location: ${weatherResponse.cityId})',
              style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: weatherResponse.daily.length,
              separatorBuilder: (context, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final day = weatherResponse.daily[index];
                return _buildDayWeatherCard(day, index == 0);
              },
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.access_time, color: Colors.blue.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '更新时间',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade700,
                          ),
                        ),
                        Text(
                          weatherResponse.updateTime.isEmpty
                              ? '未知'
                              : weatherResponse.updateTime,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayWeatherCard(Map<String, dynamic> day, bool isToday) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:
            isToday ? theme.colorScheme.primaryContainer : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: isToday
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (day['fxDate'] ?? '').toString(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (isToday)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '今天',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  Icon(
                    _getWeatherIcon(day['textDay']?.toString()),
                    size: 40,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        (day['textDay'] ?? '').toString(),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '${day['tempMax']}° / ${day['tempMin']}°',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildInfoChip(Icons.wb_sunny_outlined, '日出', day['sunrise']),
              _buildInfoChip(Icons.nightlight, '日落', day['sunset']),
              _buildInfoChip(Icons.water_drop, '湿度', '${day['humidity']}%'),
              _buildInfoChip(Icons.air, '风向', day['windDirDay']),
              _buildInfoChip(Icons.speed, '风速', '${day['windSpeedDay']} km/h'),
              _buildInfoChip(Icons.compress, '气压', '${day['pressure']} hPa'),
              _buildInfoChip(Icons.visibility, '能见度', '${day['vis']} km'),
              _buildInfoChip(Icons.umbrella, '降水', '${day['precip']} mm'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Object? value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade700),
          const SizedBox(width: 6),
          Text(
            '$label: ${value ?? ''}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
          ),
        ],
      ),
    );
  }
}
