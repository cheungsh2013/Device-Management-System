import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 一次 QR code / 條碼掃描記錄。
class ScanHistoryEntry {
  final String content;
  final DateTime scannedAt;

  const ScanHistoryEntry({required this.content, required this.scannedAt});

  Map<String, dynamic> toJson() => {
        'content': content,
        'scannedAt': scannedAt.toIso8601String(),
      };

  factory ScanHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ScanHistoryEntry(
      content: json['content'] as String? ?? '',
      scannedAt:
          DateTime.tryParse(json['scannedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// 掃描歷史：最近 20 次，存 JSON 喺 documents 目錄。
/// 純掃描功能，同設備資料 / Project 無關。
class ScanHistoryService {
  static const maxEntries = 20;
  static const _fileName = 'scan_history.json';

  Future<File> get _file async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<List<ScanHistoryEntry>> load() async {
    try {
      final file = await _file;
      if (!await file.exists()) return [];
      final decoded = json.decode(await file.readAsString());
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ScanHistoryEntry.fromJson)
          .where((e) => e.content.isNotEmpty)
          .take(maxEntries)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<ScanHistoryEntry> entries) async {
    final file = await _file;
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      json.encode(entries.take(maxEntries).map((e) => e.toJson()).toList()),
      flush: true,
    );
    await tmp.rename(file.path);
  }

  /// 加一條去最前，超過 20 條截走最舊。回傳更新後列表。
  Future<List<ScanHistoryEntry>> add(String content) async {
    final entries = await load();
    entries.insert(
      0,
      ScanHistoryEntry(content: content, scannedAt: DateTime.now()),
    );
    final trimmed = entries.take(maxEntries).toList();
    await _save(trimmed);
    return trimmed;
  }

  Future<List<ScanHistoryEntry>> removeAt(int index) async {
    final entries = await load();
    if (index >= 0 && index < entries.length) {
      entries.removeAt(index);
      await _save(entries);
    }
    return entries;
  }

  Future<void> clear() async {
    await _save([]);
  }
}
