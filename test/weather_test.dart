import 'package:device_management_new/services/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('weatherCodeLabel', () {
    test('常見代碼對應中文狀況', () {
      expect(weatherCodeLabel(0), '晴天');
      expect(weatherCodeLabel(1), '大致天晴');
      expect(weatherCodeLabel(2), '部分時間有陽光');
      expect(weatherCodeLabel(3), '多雲');
      expect(weatherCodeLabel(45), '有霧');
      expect(weatherCodeLabel(61), '小雨');
      expect(weatherCodeLabel(65), '大雨');
      expect(weatherCodeLabel(80), '驟雨');
      expect(weatherCodeLabel(95), '雷暴');
      expect(weatherCodeLabel(999), '天氣不明');
    });

    test('isWetCode 分辨落雨代碼', () {
      expect(isWetCode(0), isFalse);
      expect(isWetCode(3), isFalse);
      expect(isWetCode(61), isTrue);
      expect(isWetCode(82), isTrue);
      expect(isWetCode(95), isTrue);
    });
  });

  group('rainHintFor', () {
    test('落緊雨叫帶遮', () {
      expect(rainHintFor(code: 61, precipProbNextHours: 0), contains('帶遮'));
    });
    test('落雨機會高叫帶遮', () {
      expect(rainHintFor(code: 3, precipProbNextHours: 80), contains('帶遮'));
      expect(rainHintFor(code: 3, precipProbNextHours: 45), contains('帶遮'));
    });
    test('落雨機會低唔使帶遮', () {
      expect(rainHintFor(code: 0, precipProbNextHours: 10), '唔使帶遮');
    });
    test('冇落雨機會資料都有提示', () {
      expect(rainHintFor(code: 2), isNotEmpty);
    });
  });

  group('parseOpenMeteo', () {
    final sample = <String, dynamic>{
      'current': {
        'time': '2026-12-16T09:00',
        'temperature_2m': 21.4,
        'relative_humidity_2m': 68,
        'apparent_temperature': 20.1,
        'is_day': 1,
        'weather_code': 3,
      },
      'hourly': {
        'time': [
          '2026-12-16T08:00',
          '2026-12-16T09:00',
          '2026-12-16T10:00',
          '2026-12-16T11:00',
          '2026-12-16T12:00',
          '2026-12-16T13:00',
          '2026-12-16T14:00',
          '2026-12-16T15:00',
          '2026-12-16T20:00',
        ],
        'temperature_2m': [20.0, 21.4, 22.0, 23.0, 24.0, 24.5, 24.0, 23.5, 21.0],
        'weather_code': [3, 3, 2, 61, 61, 3, 3, 3, 3],
        'precipitation_probability': [10, 20, 30, 70, 65, 40, 20, 10, 90],
      },
      'daily': {
        'time': ['2026-12-16', '2026-12-17'],
        'weather_code': [61, 0],
        'temperature_2m_max': [25.0, 26.0],
        'temperature_2m_min': [19.0, 20.0],
        'precipitation_probability_max': [70, 10],
      },
    };

    test('解析現時天氣、逐小時、每日同落雨機會', () {
      final info = WeatherService.parseOpenMeteo(
        sample,
        district: '沙田區',
        latitude: 22.38,
        longitude: 114.19,
      );
      expect(info.district, '沙田區');
      expect(info.temp, 21.4);
      expect(info.apparentTemp, 20.1);
      expect(info.humidity, 68);
      expect(info.conditionLabel, '多雲');
      expect(info.isDay, isTrue);
      // 08:00 已過（容許 1 小時內），20:00 喺 6 小時外唔計入最高機會
      expect(info.precipProbNextHours, 70);
      expect(info.rainHint, contains('帶遮'));
      expect(info.daily.length, 2);
      expect(info.daily.first.maxTemp, 25.0);
      expect(info.daily.last.code, 0);
    });

    test('cache JSON round-trip 唔唔見資料', () {
      final info = WeatherService.parseOpenMeteo(
        sample,
        district: '沙田區',
        latitude: 22.38,
        longitude: 114.19,
      );
      final restored = WeatherInfo.fromJson(info.toJson());
      expect(restored.district, info.district);
      expect(restored.temp, info.temp);
      expect(restored.precipProbNextHours, info.precipProbNextHours);
      expect(restored.hourly.length, info.hourly.length);
      expect(restored.daily.length, info.daily.length);
      expect(restored.isFallbackLocation, isFalse);
    });
  });

  group('parseWarnsum 天文台警告', () {
    test('黃雨+三號風球解析同排序', () {
      final warnings = WeatherService.parseWarnsum({
        'WTS': {
          'name': '雷暴警告',
          'code': 'WTS',
          'actionCode': 'ISSUE',
          'issueTime': '2026-12-16T20:00:00+08:00',
          'expireTime': '2026-12-16T22:00:00+08:00',
        },
        'WRAIN': {
          'name': '暴雨警告信號',
          'code': 'WRAINA',
          'actionCode': 'ISSUE',
          'issueTime': '2026-12-16T19:00:00+08:00',
        },
        'TC': {
          'name': '熱帶氣旋警告信號',
          'code': 'TC3',
          'actionCode': 'ISSUE',
          'issueTime': '2026-12-16T18:00:00+08:00',
        },
      });
      expect(warnings.length, 3);
      expect(warnings.first.label, '黃色暴雨警告');
      expect(warnings.map((w) => w.label),
          containsAll(['三號強風信號', '雷暴警告']));
      expect(warnings.first.issueTime, isNotNull);
    });

    test('黑雨紅雨八號波顯示名', () {
      expect(hkoWarningLabel('WRAIN', 'WRAINB', '暴雨警告信號'), '黑色暴雨警告');
      expect(hkoWarningLabel('WRAIN', 'WRAINR', '暴雨警告信號'), '紅色暴雨警告');
      expect(hkoWarningLabel('TC', 'TC8NE', '熱帶氣旋警告信號'),
          '八號東北烈風或暴風信號');
      expect(hkoWarningLabel('TC', 'TC10', '熱帶氣旋警告信號'), '十號颶風信號');
    });

    test('冇警告/取消/壞格式回空清單', () {
      expect(WeatherService.parseWarnsum({}), isEmpty);
      expect(WeatherService.parseWarnsum(null), isEmpty);
      expect(WeatherService.parseWarnsum('garbage'), isEmpty);
      expect(
        WeatherService.parseWarnsum({
          'WRAIN': {'name': '暴雨警告信號', 'code': 'WRAINA', 'actionCode': 'CANCEL'},
        }),
        isEmpty,
      );
    });
  });
}
