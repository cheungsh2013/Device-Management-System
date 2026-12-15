import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';

/// 一個小時嘅預報
class HourlyForecast {
  final DateTime time;
  final double temp;
  final int code;
  final int? precipProb;

  const HourlyForecast({
    required this.time,
    required this.temp,
    required this.code,
    this.precipProb,
  });

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'temp': temp,
        'code': code,
        'precipProb': precipProb,
      };

  factory HourlyForecast.fromJson(Map<String, dynamic> json) =>
      HourlyForecast(
        time: DateTime.parse(json['time'] as String),
        temp: (json['temp'] as num).toDouble(),
        code: (json['code'] as num).toInt(),
        precipProb: (json['precipProb'] as num?)?.toInt(),
      );
}

/// 一日嘅預報
class DailyForecast {
  final DateTime date;
  final double minTemp;
  final double maxTemp;
  final int code;
  final int? precipProbMax;

  const DailyForecast({
    required this.date,
    required this.minTemp,
    required this.maxTemp,
    required this.code,
    this.precipProbMax,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'minTemp': minTemp,
        'maxTemp': maxTemp,
        'code': code,
        'precipProbMax': precipProbMax,
      };

  factory DailyForecast.fromJson(Map<String, dynamic> json) => DailyForecast(
        date: DateTime.parse(json['date'] as String),
        minTemp: (json['minTemp'] as num).toDouble(),
        maxTemp: (json['maxTemp'] as num).toDouble(),
        code: (json['code'] as num).toInt(),
        precipProbMax: (json['precipProbMax'] as num?)?.toInt(),
      );
}

/// 首頁天氣資料
class WeatherInfo {
  final String district;
  final double latitude;
  final double longitude;
  final double temp;
  final double apparentTemp;
  final int humidity;
  final int code;
  final bool isDay;

  /// 未來 6 小時最高落雨機會（%），攞唔到就 null
  final int? precipProbNextHours;
  final List<HourlyForecast> hourly;
  final List<DailyForecast> daily;
  final DateTime fetchedAt;

  /// true = 攞唔到定位，用緊預設香港位置
  final bool isFallbackLocation;

  const WeatherInfo({
    required this.district,
    required this.latitude,
    required this.longitude,
    required this.temp,
    required this.apparentTemp,
    required this.humidity,
    required this.code,
    required this.isDay,
    required this.precipProbNextHours,
    required this.hourly,
    required this.daily,
    required this.fetchedAt,
    this.isFallbackLocation = false,
  });

  String get conditionLabel => weatherCodeLabel(code);

  /// 帶唔帶遮提示
  String get rainHint => rainHintFor(
        code: code,
        precipProbNextHours: precipProbNextHours,
      );

  Map<String, dynamic> toJson() => {
        'district': district,
        'latitude': latitude,
        'longitude': longitude,
        'temp': temp,
        'apparentTemp': apparentTemp,
        'humidity': humidity,
        'code': code,
        'isDay': isDay,
        'precipProbNextHours': precipProbNextHours,
        'hourly': hourly.map((h) => h.toJson()).toList(),
        'daily': daily.map((d) => d.toJson()).toList(),
        'fetchedAt': fetchedAt.toIso8601String(),
        'isFallbackLocation': isFallbackLocation,
      };

  factory WeatherInfo.fromJson(Map<String, dynamic> json) => WeatherInfo(
        district: json['district'] as String? ?? '香港',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        temp: (json['temp'] as num).toDouble(),
        apparentTemp: (json['apparentTemp'] as num).toDouble(),
        humidity: (json['humidity'] as num).toInt(),
        code: (json['code'] as num).toInt(),
        isDay: json['isDay'] as bool? ?? true,
        precipProbNextHours: (json['precipProbNextHours'] as num?)?.toInt(),
        hourly: ((json['hourly'] as List?) ?? [])
            .map((e) =>
                HourlyForecast.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        daily: ((json['daily'] as List?) ?? [])
            .map((e) =>
                DailyForecast.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        fetchedAt: DateTime.parse(json['fetchedAt'] as String),
        isFallbackLocation: json['isFallbackLocation'] as bool? ?? false,
      );
}

/// WMO 天氣代碼 -> 中文狀況（Open-Meteo 用呢套代碼）
String weatherCodeLabel(int code) {
  switch (code) {
    case 0:
      return '晴天';
    case 1:
      return '大致天晴';
    case 2:
      return '部分時間有陽光';
    case 3:
      return '多雲';
    case 45:
    case 48:
      return '有霧';
    case 51:
    case 53:
    case 55:
      return '毛毛雨';
    case 56:
    case 57:
      return '凍毛毛雨';
    case 61:
      return '小雨';
    case 63:
      return '中雨';
    case 65:
      return '大雨';
    case 66:
    case 67:
      return '凍雨';
    case 71:
    case 73:
    case 75:
    case 77:
      return '落雪';
    case 80:
    case 81:
    case 82:
      return '驟雨';
    case 85:
    case 86:
      return '雪驟雨';
    case 95:
      return '雷暴';
    case 96:
    case 99:
      return '雷暴夾雹';
    default:
      return '天氣不明';
  }
}

/// 呢個代碼係咪落緊雨/雪/雷暴
bool isWetCode(int code) =>
    (code >= 51 && code <= 67) ||
    (code >= 71 && code <= 77) ||
    (code >= 80 && code <= 86) ||
    code >= 95;

/// 帶唔帶遮提示：落緊雨或者未來幾小時落雨機會高就叫帶遮
String rainHintFor({required int code, int? precipProbNextHours}) {
  if (isWetCode(code)) return '落緊雨，記得帶遮';
  final prob = precipProbNextHours;
  if (prob == null) return '出門前留意天氣';
  if (prob >= 60) return '好大機會落雨，記得帶遮';
  if (prob >= 30) return '可能落雨，帶遮穩陣啲';
  return '唔使帶遮';
}

/// 自動定位 + Open-Meteo 天氣（免費、唔使 key）。
/// 任何一步失敗都唔會 throw 俾首頁：定位失敗用香港預設位置，
/// 網絡失敗就用上次 cache，冇 cache 先 throw 俾 UI 顯示 placeholder。
class WeatherService {
  static const double _hkLat = 22.3193;
  static const double _hkLng = 114.1694;
  static const String _cacheFileName = 'weather_cache.json';
  static const Duration _cacheTtl = Duration(minutes: 30);

  final Dio _dio;

  WeatherService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ));

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_cacheFileName');
  }

  /// 讀上次 cache（冇就 null），俾首頁即刻有嘢顯示
  Future<WeatherInfo?> loadCache() async {
    try {
      final file = await _cacheFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.isNotEmpty) {
          return WeatherInfo.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map));
        }
      }
    } catch (_) {
      // cache 壞咗當冇
    }
    return null;
  }

  Future<void> _saveCache(WeatherInfo info) async {
    try {
      final file = await _cacheFile();
      await file.writeAsString(jsonEncode(info.toJson()), flush: true);
    } catch (_) {
      // 存唔到 cache 唔影響顯示
    }
  }

  /// 攞天氣：cache 未過期直接用；過期就重新定位+fetch，
  /// fetch 失敗就退返舊 cache（幾舊都好過冇）。
  Future<WeatherInfo> getWeather({bool forceRefresh = false}) async {
    final cached = await loadCache();
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached;
    }
    try {
      final info = await _fetchFresh();
      await _saveCache(info);
      return info;
    } catch (_) {
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<WeatherInfo> _fetchFresh() async {
    final pos = await _resolvePosition();
    final district = pos.isFallback
        ? '香港'
        : await _resolveDistrict(pos.latitude, pos.longitude);
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.open-meteo.com/v1/forecast',
      queryParameters: {
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code',
        'hourly': 'temperature_2m,weather_code,precipitation_probability',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
        'timezone': 'auto',
        'forecast_days': 4,
      },
    );
    final data = response.data;
    if (data == null) throw Exception('天氣服務冇回應');
    return parseOpenMeteo(
      data,
      district: district,
      latitude: pos.latitude,
      longitude: pos.longitude,
      isFallbackLocation: pos.isFallback,
    );
  }

  /// 解析 Open-Meteo 回應（抽出嚟方便測試）
  static WeatherInfo parseOpenMeteo(
    Map<String, dynamic> data, {
    required String district,
    required double latitude,
    required double longitude,
    bool isFallbackLocation = false,
    DateTime? now,
  }) {
    final current = Map<String, dynamic>.from(data['current'] as Map);
    final hourlyRaw = Map<String, dynamic>.from(data['hourly'] as Map);
    final dailyRaw = Map<String, dynamic>.from(data['daily'] as Map);
    final currentTime = DateTime.parse(current['time'] as String);
    final reference = now ?? currentTime;

    final hTimes = (hourlyRaw['time'] as List).cast<String>();
    final hTemps = (hourlyRaw['temperature_2m'] as List);
    final hCodes = (hourlyRaw['weather_code'] as List);
    final hProbs = (hourlyRaw['precipitation_probability'] as List?) ?? [];

    final hourly = <HourlyForecast>[];
    int? precipProbNextHours;
    for (var i = 0; i < hTimes.length; i++) {
      final t = DateTime.parse(hTimes[i]);
      // 只留而家打後 24 小時
      if (t.isBefore(reference.subtract(const Duration(hours: 1)))) continue;
      if (t.isAfter(reference.add(const Duration(hours: 24)))) break;
      final prob = i < hProbs.length ? (hProbs[i] as num?)?.toInt() : null;
      hourly.add(HourlyForecast(
        time: t,
        temp: (hTemps[i] as num).toDouble(),
        code: (hCodes[i] as num).toInt(),
        precipProb: prob,
      ));
      // 未來 6 小時最高落雨機會
      if (prob != null &&
          !t.isAfter(reference.add(const Duration(hours: 6)))) {
        if (precipProbNextHours == null || prob > precipProbNextHours) {
          precipProbNextHours = prob;
        }
      }
    }

    final dTimes = (dailyRaw['time'] as List).cast<String>();
    final dCodes = dailyRaw['weather_code'] as List;
    final dMax = dailyRaw['temperature_2m_max'] as List;
    final dMin = dailyRaw['temperature_2m_min'] as List;
    final dProbs =
        (dailyRaw['precipitation_probability_max'] as List?) ?? [];
    final daily = <DailyForecast>[
      for (var i = 0; i < dTimes.length; i++)
        DailyForecast(
          date: DateTime.parse(dTimes[i]),
          minTemp: (dMin[i] as num).toDouble(),
          maxTemp: (dMax[i] as num).toDouble(),
          code: (dCodes[i] as num).toInt(),
          precipProbMax:
              i < dProbs.length ? (dProbs[i] as num?)?.toInt() : null,
        ),
    ];

    return WeatherInfo(
      district: district,
      latitude: latitude,
      longitude: longitude,
      temp: (current['temperature_2m'] as num).toDouble(),
      apparentTemp: (current['apparent_temperature'] as num).toDouble(),
      humidity: (current['relative_humidity_2m'] as num).toInt(),
      code: (current['weather_code'] as num).toInt(),
      isDay: (current['is_day'] as num?)?.toInt() == 1,
      precipProbNextHours: precipProbNextHours,
      hourly: hourly,
      daily: daily,
      fetchedAt: DateTime.now(),
      isFallbackLocation: isFallbackLocation,
    );
  }

  /// 定位：冇權限/冇 GPS/逾時全部退返香港預設位置，唔阻首頁
  Future<({double latitude, double longitude, bool isFallback})>
      _resolvePosition() async {
    const fallback = (latitude: _hkLat, longitude: _hkLng, isFallback: true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return fallback;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return fallback;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return (
        latitude: position.latitude,
        longitude: position.longitude,
        isFallback: false,
      );
    } catch (_) {
      // 攞唔到即時位置，試下上次已知位置
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return (
            latitude: last.latitude,
            longitude: last.longitude,
            isFallback: false,
          );
        }
      } catch (_) {}
      return fallback;
    }
  }

  /// 反向地理編碼攞區名（例如「沙田區」），失敗就顯示「香港」
  Future<String> _resolveDistrict(double lat, double lng) async {
    try {
      final placemarks = await Geocoding(locale: const Locale('zh', 'HK'))
          .placemarkFromCoordinates(lat, lng)
          .timeout(const Duration(seconds: 5));
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        for (final candidate in [
          p.subAdministrativeArea,
          p.subLocality,
          p.locality,
          p.administrativeArea,
        ]) {
          if (candidate != null && candidate.trim().isNotEmpty) {
            return candidate.trim();
          }
        }
      }
    } catch (_) {
      // 反查失敗唔緊要
    }
    return '香港';
  }
}
