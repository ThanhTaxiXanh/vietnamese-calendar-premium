/// Current weather data from Open-Meteo (free, no API key).
class WeatherSnapshot {
  final double latitude;
  final double longitude;
  final String locationName;
  final double temperatureC;
  final double apparentTemperatureC;
  final int humidityPercent;
  final double windSpeedKmh;
  final int weatherCode;
  final List<DailyForecast> daily;
  final DateTime fetchedAt;
  final bool fromCache;
  final bool isStale;
  final String? error;

  const WeatherSnapshot({
    required this.latitude,
    required this.longitude,
    required this.locationName,
    required this.temperatureC,
    required this.apparentTemperatureC,
    required this.humidityPercent,
    required this.windSpeedKmh,
    required this.weatherCode,
    required this.daily,
    required this.fetchedAt,
    this.fromCache = false,
    this.isStale = false,
    this.error,
  });

  String get condition => weatherCodeLabel(weatherCode);

  Map<String, dynamic> toCacheMap() => {
        'latitude': latitude,
        'longitude': longitude,
        'location_name': locationName,
        'temperature_c': temperatureC,
        'apparent_temperature_c': apparentTemperatureC,
        'humidity_percent': humidityPercent,
        'wind_speed_kmh': windSpeedKmh,
        'weather_code': weatherCode,
        'daily_json': daily.map((e) => e.toJson()).toList(),
        'fetched_at': fetchedAt.millisecondsSinceEpoch,
      };

  factory WeatherSnapshot.fromCacheMap(
    Map<String, dynamic> map, {
    required bool isStale,
    String? error,
  }) {
    final dailyRaw = map['daily_json'];
    return WeatherSnapshot(
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      locationName: map['location_name'] as String? ?? '',
      temperatureC: (map['temperature_c'] as num).toDouble(),
      apparentTemperatureC: (map['apparent_temperature_c'] as num).toDouble(),
      humidityPercent: (map['humidity_percent'] as num).toInt(),
      windSpeedKmh: (map['wind_speed_kmh'] as num).toDouble(),
      weatherCode: (map['weather_code'] as num).toInt(),
      daily: dailyJsonList(dailyRaw),
      fetchedAt:
          DateTime.fromMillisecondsSinceEpoch(map['fetched_at'] as int? ?? 0),
      fromCache: true,
      isStale: isStale,
      error: error,
    );
  }

  static List<DailyForecast> dailyJsonList(Object? raw) {
    if (raw is String) {
      // Stored as JSON text in SQLite; parsing is done by the caller layer.
      return const [];
    }
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => DailyForecast.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  WeatherSnapshot copyWith({bool? isStale, String? error, bool? fromCache}) =>
      WeatherSnapshot(
        latitude: latitude,
        longitude: longitude,
        locationName: locationName,
        temperatureC: temperatureC,
        apparentTemperatureC: apparentTemperatureC,
        humidityPercent: humidityPercent,
        windSpeedKmh: windSpeedKmh,
        weatherCode: weatherCode,
        daily: daily,
        fetchedAt: fetchedAt,
        fromCache: fromCache ?? this.fromCache,
        isStale: isStale ?? this.isStale,
        error: error ?? this.error,
      );
}

class DailyForecast {
  final DateTime date;
  final double tempMaxC;
  final double tempMinC;
  final int weatherCode;
  final int precipitationChance;

  const DailyForecast({
    required this.date,
    required this.tempMaxC,
    required this.tempMinC,
    required this.weatherCode,
    required this.precipitationChance,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'temp_max_c': tempMaxC,
        'temp_min_c': tempMinC,
        'weather_code': weatherCode,
        'precipitation_chance': precipitationChance,
      };

  factory DailyForecast.fromJson(Map<String, dynamic> json) => DailyForecast(
        date: DateTime.parse(json['date'] as String),
        tempMaxC: (json['temp_max_c'] as num).toDouble(),
        tempMinC: (json['temp_min_c'] as num).toDouble(),
        weatherCode: (json['weather_code'] as num).toInt(),
        precipitationChance: (json['precipitation_chance'] as num?)?.toInt() ?? 0,
      );
}

class GeoLocation {
  final double latitude;
  final double longitude;
  final String name;
  const GeoLocation(this.latitude, this.longitude, this.name);
}

/// WMO weather interpretation codes used by Open-Meteo.
String weatherCodeLabel(int code) {
  if (code == 0) return 'Trời quang';
  if (code <= 2) return 'Ít mây';
  if (code == 3) return 'Nhiều mây';
  if (code == 45 || code == 48) return 'Sương mù';
  if (code >= 51 && code <= 57) return 'Mưa phùn';
  if (code >= 61 && code <= 67) return 'Mưa';
  if (code >= 71 && code <= 77) return 'Tuyết';
  if (code >= 80 && code <= 82) return 'Mưa rào';
  if (code >= 85 && code <= 86) return 'Mưa tuyết';
  if (code >= 95) return 'Giông bão';
  return 'Không xác định';
}
