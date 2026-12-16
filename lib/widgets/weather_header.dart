import 'package:flutter/material.dart';

import '../services/weather_service.dart';

/// 首頁天氣卡：地區、狀況、溫度、體感、濕度、帶遮提示。
/// 撳入去睇逐小時 + 未來幾日預報。攞唔到天氣都唔阻首頁。
class WeatherHeader extends StatefulWidget {
  const WeatherHeader({super.key});

  @override
  State<WeatherHeader> createState() => _WeatherHeaderState();
}

class _WeatherHeaderState extends State<WeatherHeader> {
  final WeatherService _service = WeatherService();
  WeatherInfo? _info;
  List<HkoWarning> _warnings = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    // 先出 cache，唔使等網絡
    if (_info == null) {
      final cached = await _service.loadCache();
      if (mounted && cached != null) {
        setState(() {
          _info = cached;
          _loading = false;
        });
      }
    }
    // 天文台警告獨立攞，失敗靜靜地冇 chips，唔阻天氣
    _service.fetchWarnings().then((warnings) {
      if (mounted) setState(() => _warnings = warnings);
    });
    try {
      final info = await _service.getWeather(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _info == null;
      });
    }
  }

  IconData _iconFor(int code, bool isDay) {
    if (code == 0 || code == 1) {
      return isDay ? Icons.wb_sunny : Icons.nightlight_round;
    }
    if (code == 2) return Icons.wb_cloudy_outlined;
    if (code == 3) return Icons.cloud;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 95) return Icons.thunderstorm;
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
      return Icons.ac_unit;
    }
    if (isWetCode(code)) return Icons.umbrella;
    return Icons.cloud_outlined;
  }

  Color _colorFor(int code) {
    if (code == 0 || code == 1) return Colors.orange;
    if (code >= 95) return Colors.deepPurple;
    if (isWetCode(code)) return Colors.blue;
    return Colors.blueGrey;
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: info == null
            ? () => _load(forceRefresh: true)
            : () => _showDetail(info),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: info == null ? _buildPlaceholder() : _buildWeather(info),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Row(
      children: [
        Icon(
          _failed ? Icons.cloud_off_outlined : Icons.cloud_outlined,
          color: Colors.blueGrey,
          size: 32,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _failed ? '天氣暫時攞唔到，撳吓重試' : '取得天氣中…',
            style: TextStyle(fontSize: 15, color: Colors.grey[700]),
          ),
        ),
        if (_loading && !_failed)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }

  Widget _buildWeather(WeatherInfo info) {
    final color = _colorFor(info.code);
    return Row(
      children: [
        Icon(_iconFor(info.code, info.isDay), color: color, size: 44),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${info.district} · ${info.conditionLabel}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '體感 ${info.apparentTemp.round()}°C · 濕度 ${info.humidity}%'
                '${info.precipProbNextHours != null ? ' · 落雨機會 ${info.precipProbNextHours}%' : ''}',
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                maxLines: 2,
                softWrap: true,
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    info.rainHint.contains('帶遮') &&
                            !info.rainHint.startsWith('唔使')
                        ? Icons.umbrella
                        : Icons.check_circle_outline,
                    size: 15,
                    color: info.rainHint.startsWith('唔使')
                        ? Colors.green
                        : Colors.blue,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      info.rainHint,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: info.rainHint.startsWith('唔使')
                            ? Colors.green[700]
                            : Colors.blue[700],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (_warnings.isNotEmpty) ...[
                const SizedBox(height: 6),
                _warningChips(),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${info.temp.round()}°C',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }


  ({Color bg, Color fg, IconData icon}) _warningStyle(HkoWarning w) {
    switch (w.code) {
      case 'WRAINA':
        return (bg: Colors.amber, fg: Colors.black87, icon: Icons.umbrella);
      case 'WRAINR':
        return (bg: Colors.red, fg: Colors.white, icon: Icons.umbrella);
      case 'WRAINB':
        return (bg: Colors.black, fg: Colors.white, icon: Icons.umbrella);
      case 'TC1':
        return (bg: Colors.teal, fg: Colors.white, icon: Icons.air);
      case 'TC3':
        return (bg: Colors.orange, fg: Colors.white, icon: Icons.air);
      case 'TC8NE':
      case 'TC8NW':
      case 'TC8SE':
      case 'TC8SW':
      case 'TC9':
      case 'TC10':
        return (bg: Colors.deepOrange, fg: Colors.white, icon: Icons.air);
      case 'WTS':
        return (bg: Colors.deepPurple, fg: Colors.white, icon: Icons.thunderstorm);
      case 'WL':
        return (bg: Colors.brown, fg: Colors.white, icon: Icons.landscape);
      case 'WFIREY':
        return (bg: Colors.amber, fg: Colors.black87, icon: Icons.local_fire_department);
      case 'WFIRER':
        return (bg: Colors.red, fg: Colors.white, icon: Icons.local_fire_department);
      case 'WCOLD':
        return (bg: Colors.blue, fg: Colors.white, icon: Icons.ac_unit);
      case 'WHOT':
        return (bg: Colors.deepOrange, fg: Colors.white, icon: Icons.wb_sunny);
      default:
        return (bg: Colors.blueGrey, fg: Colors.white, icon: Icons.warning_amber);
    }
  }

  Widget _warningChips({bool detailed = false}) {
    if (_warnings.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final w in _warnings)
          Builder(builder: (_) {
            final style = _warningStyle(w);
            final suffix = detailed && w.issueTime != null
                ? '（${_hhmm(w.issueTime!)} 發出）'
                : '';
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: style.bg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(style.icon, size: 14, color: style.fg),
                  const SizedBox(width: 4),
                  Text(
                    '${w.label}$suffix',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: style.fg,
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  void _showDetail(WeatherInfo info) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${info.district}天氣'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${info.conditionLabel} ${info.temp.round()}°C'
                  '（體感 ${info.apparentTemp.round()}°C）· 濕度 ${info.humidity}%',
                  style: const TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  info.rainHint,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: info.rainHint.startsWith('唔使')
                        ? Colors.green[700]
                        : Colors.blue[700],
                  ),
                ),
                if (_warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '天文台警告',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  _warningChips(detailed: true),
                ],
                if (info.isFallbackLocation) ...[
                  const SizedBox(height: 4),
                  Text(
                    '未開定位，而家顯示香港天氣',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  '未來 12 小時',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: info.hourly.take(12).length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (_, i) {
                      final h = info.hourly[i];
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${h.time.hour.toString().padLeft(2, '0')}:00',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 4),
                          Icon(_iconFor(h.code, true),
                              size: 24, color: _colorFor(h.code)),
                          const SizedBox(height: 4),
                          Text('${h.temp.round()}°C',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            h.precipProb != null ? '💧${h.precipProb}%' : '',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.blue),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '未來幾日',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                for (final d in info.daily)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 86,
                          child: Text(_dayLabel(d.date)),
                        ),
                        Icon(_iconFor(d.code, true),
                            size: 20, color: _colorFor(d.code)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(weatherCodeLabel(d.code))),
                        Text(
                          '${d.minTemp.round()}° ~ ${d.maxTemp.round()}°C',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (d.precipProbMax != null)
                          SizedBox(
                            width: 52,
                            child: Text(
                              '💧${d.precipProbMax}%',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.blue),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  '更新時間 ${_hhmm(info.fetchedAt)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _load(forceRefresh: true);
            },
            child: const Text('重新整理'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('關閉'),
          ),
        ],
      ),
    );
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return '今日';
    if (diff == 1) return '聽日';
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '${date.month}月${date.day}日（${weekdays[date.weekday - 1]}）';
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
