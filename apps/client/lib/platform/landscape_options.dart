import 'dart:convert';

import 'package:nex_core/nex_core.dart' show nexPersianDate;

enum Season { spring, summer, autumn, winter }

enum Weather { clear, scattered, cloudy, rain, snow, windy, fog, storm }

/// The last manual choices survive a return to the device clock.
class LandscapeOptions {
  const LandscapeOptions({
    required this.minutes,
    required this.season,
    required this.weather,
    this.wind = .24,
    this.speed = 1,
    this.custom = false,
  });

  final int minutes;
  final Season season;
  final Weather weather;
  final double wind, speed;
  final bool custom;
  double get hour => minutes / 60;

  factory LandscapeOptions.automatic(DateTime local) {
    final month = nexPersianDate(local).month;
    return LandscapeOptions(
      minutes: local.hour * 60 + local.minute,
      season: Season.values[(month - 1) ~/ 3],
      weather: (local.day + month) % 3 == 0 ? Weather.scattered : Weather.clear,
    );
  }

  LandscapeOptions copyWith({
    int? minutes,
    Season? season,
    Weather? weather,
    double? wind,
    double? speed,
    bool? custom,
  }) => LandscapeOptions(
    minutes: minutes ?? this.minutes,
    season: season ?? this.season,
    weather: weather ?? this.weather,
    wind: wind ?? this.wind,
    speed: speed ?? this.speed,
    custom: custom ?? this.custom,
  );

  String encode() => jsonEncode({
    'custom': custom,
    'minutes': minutes,
    'season': season.name,
    'weather': weather.name,
    'wind': wind,
    'speed': speed,
  });

  static LandscapeOptions? decode(Object? raw) {
    if (raw is! String) return null;
    try {
      if (jsonDecode(raw) case {
        'custom': bool custom,
        'minutes': int minutes,
        'season': String season,
        'weather': String weather,
        'wind': num wind,
        'speed': num speed,
      }) {
        return LandscapeOptions(
          custom: custom,
          minutes: minutes.clamp(0, 1439),
          season: Season.values.byName(season),
          weather: Weather.values.byName(weather),
          wind: wind.clamp(0, 1).toDouble(),
          speed: speed.clamp(0, 2).toDouble(),
        );
      }
    } on FormatException {
      return null;
    } on ArgumentError {
      // An unknown season or weather from another version.
      return null;
    }
    return null;
  }
}
