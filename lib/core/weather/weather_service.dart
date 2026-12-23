import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather_models.dart';

/// Free weather client based on Open-Meteo. Open-Meteo needs no API key and
/// no payment card; it is an independent module that can be disabled in
/// Settings. When the network or the API fails, callers keep using the
/// cached snapshot and the rest of the app is not affected.
class WeatherService {
  WeatherService({
    http.Client? client,
    this.forecastBaseUrl = 'https://api.open-meteo.com/v1/forecast',
    this.geocodingBaseUrl = 'https://geocoding-api.open-meteo.com/v1/search',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String forecastBaseUrl;
  final String geocodingBaseUrl;

  /// Cache is considered stale after 3 hours.
  static const Duration staleAfter = Duration(hours: 3);

  Future<List<GeoLocation>> searchLocations(String query) async {
    final uri = Uri.parse(geocodingBaseUrl).replace(queryParameters: {
      'name': query,
      'count': '8',
      'language': 'vi',
      'format': 'json',
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw WeatherException('Không tìm được vị trí (HTTP ${response.statusCode})');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final results = body['results'] as List<dynamic>? ?? const [];
    return results.whereType<Map>().map((e) {
      final name = e['name'] as String? ?? '';
      final admin = e['admin1'] as String? ?? '';
      final country = e['country'] as String? ?? '';
      final label = [name, admin, country].where((s) => s.isNotEmpty).join(', ');
      return GeoLocation(
        (e['latitude'] as num).toDouble(),
        (e['longitude'] as num).toDouble(),
        label,
      );
    }).toList();
  }

  /// Fetch current weather and a 3-day forecast.
  Future<WeatherSnapshot> fetchWeather({
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    final uri = Uri.parse(forecastBaseUrl).replace(queryParameters: {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'current':
          'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m',
      'daily':
          'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '3',
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw WeatherException('Không tải được thời tiết (HTTP ${response.statusCode})');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final current = body['current'] as Map<String, dynamic>?;
    if (current == null) {
      throw const WeatherException('Dữ liệu thời tiết không hợp lệ');
    }
    final dailyRaw = body['daily'] as Map<String, dynamic>? ?? const {};
    final times = (dailyRaw['time'] as List<dynamic>? ?? const []);
    final codes = (dailyRaw['weather_code'] as List<dynamic>? ?? const []);
    final maxT = (dailyRaw['temperature_2m_max'] as List<dynamic>? ?? const []);
    final minT = (dailyRaw['temperature_2m_min'] as List<dynamic>? ?? const []);
    final pop =
        (dailyRaw['precipitation_probability_max'] as List<dynamic>? ?? const []);
    final daily = <DailyForecast>[];
    for (var i = 0; i < times.length; i++) {
      daily.add(DailyForecast(
        date: DateTime.parse(times[i] as String),
        tempMaxC: (maxT[i] as num).toDouble(),
        tempMinC: (minT[i] as num).toDouble(),
        weatherCode: (codes[i] as num).toInt(),
        precipitationChance: (pop.length > i ? pop[i] as num? : null)?.toInt() ?? 0,
      ));
    }
    return WeatherSnapshot(
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
      temperatureC: (current['temperature_2m'] as num).toDouble(),
      apparentTemperatureC: (current['apparent_temperature'] as num).toDouble(),
      humidityPercent: (current['relative_humidity_2m'] as num).toInt(),
      windSpeedKmh: (current['wind_speed_10m'] as num).toDouble(),
      weatherCode: (current['weather_code'] as num).toInt(),
      daily: daily,
      fetchedAt: DateTime.now(),
    );
  }

  /// Default location: Hà Nội.
  static const GeoLocation defaultLocation = GeoLocation(21.0285, 105.8542, 'Hà Nội');

  static bool isStale(DateTime fetchedAt, {DateTime? now}) =>
      (now ?? DateTime.now()).difference(fetchedAt) > staleAfter;

  void dispose() => _client.close();
}

class WeatherException implements Exception {
  final String message;
  const WeatherException(this.message);
  @override
  String toString() => message;
}
