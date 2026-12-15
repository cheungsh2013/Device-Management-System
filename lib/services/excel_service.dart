import 'dart:io';
import 'dart:math';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/device.dart';
import '../models/form_field_config.dart';
import 'device_export.dart';

/// 一次 Excel 匯入嘅結果統計。
///
/// [added] 新增、[updated] 以 SN 對應到現有設備而更新（唔會重覆建立）、
/// [skipped] 空白行、[failed] 有資料但匯入唔到嘅行（原因見 [errors]，
/// 每項已註明工作表同行號）。
class ImportSummary {
  final int added;
  final int updated;
  final int skipped;
  final int failed;
  final List<String> errors;

  const ImportSummary({
    this.added = 0,
    this.updated = 0,
    this.skipped = 0,
    this.failed = 0,
    this.errors = const [],
  });

  /// 成功寫入（新增 + 更新）嘅設備數。
  int get imported => added + updated;

  /// 俾 UI 直接顯示嘅一行摘要。
  String get message => '新增 $added 個、更新 $updated 個、跳過 $skipped 行、失敗 $failed 行';

  @override
  String toString() => 'ImportSummary($message)';
}

class ExcelService {
  static ImportSummary? _lastImportSummary;

  /// 最近一次匯入（[importDevices] / [importDevicesFromExcel]）嘅統計，
  /// 俾 UI 顯示準確數字；未匯入過或者用戶取消揀檔時為 null。
  static ImportSummary? get lastImportSummary => _lastImportSummary;

  static const _xlsxOnlyMessage = '只支援 .xlsx 檔案；.xls 請先用 Excel 另存為 .xlsx 再匯入';

  /// 導出設備數據到 Excel（欄位完全跟表單設置，見 device_export.dart）
  static Future<Result<File>> exportDevicesToExcel(List<Device> devices,
      {String? fileName}) async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(devices, config: config);

      sheet.appendRow(
        columns.map((c) => TextCellValue(c.header)).toList(),
      );
      for (var i = 0; i < columns.length; i++) {
        sheet.setColumnWidth(i, 18);
      }
      for (var device in devices) {
        sheet.appendRow(
          deviceToExportRow(device, columns)
              .map((v) => TextCellValue(v))
              .toList(),
        );
      }

      final directory = await getApplicationDocumentsDirectory();
      final baseName = sanitizeExportFileName(
          fileName ?? 'devices_${DateTime.now().millisecondsSinceEpoch}');
      final file = File('${directory.path}/$baseName.xlsx');
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        return Result.success(file);
      } else {
        return Result.error('生成 Excel 文件失敗');
      }
    } catch (e) {
      return Result.error('導出 Excel 失敗: $e');
    }
  }

  /// 獲取 Excel 模板（欄位完全跟表單設置）
  static Future<Result<File>> exportExcelTemplate() async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(const [], config: config);
      sheet.appendRow(columns.map((c) => TextCellValue(c.header)).toList());
      for (var i = 0; i < columns.length; i++) {
        sheet.setColumnWidth(i, 18);
      }
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/device_template.xlsx');
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        return Result.success(file);
      } else {
        return Result.error('生成 Excel 模板失敗');
      }
    } catch (e) {
      return Result.error('導出 Excel 模板失敗: $e');
    }
  }

  /// 選擇 Excel 文件。解碼器只支援 .xlsx，所以揀檔器只俾揀 .xlsx。
  static Future<Result<File>> _pickExcelFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (result.isEmpty) {
        return Result.error('未選擇文件或操作被取消');
      }

      final filePath = result.single.path;
      if (filePath == null) {
        return Result.error('無法獲取文件路徑');
      }
      if (!filePath.toLowerCase().endsWith('.xlsx')) {
        return Result.error(_xlsxOnlyMessage);
      }

      return Result.success(File(filePath));
    } catch (e) {
      return Result.error('選擇文件失敗: $e');
    }
  }

  /// 從 Excel 導入設備數據（彈揀檔器）。
  ///
  /// 匯入咗嘅設備會直接 await 寫入 Hive，SN 已存在嘅會更新現有設備
  /// 而唔係建立重覆設備；回傳嘅 list 係已寫入嘅設備（更新嘅沿用現有 id，
  /// caller 再 put 一次都唔會重覆）。統計見 [lastImportSummary]。
  static Future<Result<List<Device>>> importDevices({String? projectId}) async {
    _lastImportSummary = null;
    try {
      // 系統檔案選擇器唔需要任何權限，直接開選檔器
      final fileResult = await _pickExcelFile();
      if (!fileResult.isSuccess || fileResult.data == null) {
        return Result.error(fileResult.error ?? '選擇文件失敗');
      }

      final devices = await _importFromFile(fileResult.data!, projectId: projectId);
      if (devices.isEmpty) {
        final summary = _lastImportSummary;
        return Result.error(summary == null
            ? '未能從 Excel 檔案匯入任何設備'
            : '未能匯入任何設備（${summary.message}）'
                '${summary.errors.isEmpty ? '' : '\n${summary.errors.first}'}');
      }
      return Result.success(devices);
    } on FormatException catch (e) {
      return Result.error(e.message);
    } catch (e) {
      return Result.error('Excel 導入失敗: $e');
    }
  }

  /// 從指定 Excel 檔案導入設備（例如範本匯入流程自己揀咗檔）。
  ///
  /// 行為同 [importDevices] 一致：寫入 Hive、SN 去重更新、
  /// 統計放喺 [lastImportSummary]。檔案格式唔啱（例如 .xls）會 throw
  /// [FormatException]，message 可以直接顯示俾用戶。
  static Future<List<Device>> importDevicesFromExcel(File file,
      {String? projectId}) async {
    _lastImportSummary = null;
    return _importFromFile(file, projectId: projectId);
  }

  static Future<List<Device>> _importFromFile(File file,
      {String? projectId}) async {
    if (!file.path.toLowerCase().endsWith('.xlsx')) {
      _lastImportSummary = const ImportSummary(errors: [_xlsxOnlyMessage]);
      throw const FormatException(_xlsxOnlyMessage);
    }

    final List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (e) {
      throw FormatException('無法讀取檔案: $e');
    }
    // .xlsx 係 zip（PK 開頭）；.xls 係 OLE 格式，就算改咗副檔名都解唔到，
    // 俾返清楚訊息而唔係解碼器嘅原始錯誤。
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
      _lastImportSummary = const ImportSummary(errors: [_xlsxOnlyMessage]);
      throw const FormatException(_xlsxOnlyMessage);
    }

    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (e) {
      const message = '無法讀取 Excel 檔案，檔案可能已損壞或唔係有效嘅 .xlsx';
      _lastImportSummary = const ImportSummary(errors: [message]);
      throw const FormatException(message);
    }
    if (excel.tables.isEmpty) {
      const message = 'Excel 檔案無效：未找到工作表';
      _lastImportSummary = const ImportSummary(errors: [message]);
      throw const FormatException(message);
    }

    final config = _configForImport(await loadFormConfigurationForExport() ??
        FormConfiguration.createDefault());

    // 現有設備（以 SN 對應），用嚟去重更新。開唔到 Hive（例如測試環境
    // 未初始化）就退而求其次：只做檔案內去重，照樣回傳設備俾 caller 寫入。
    Box<Device>? box;
    final bySerial = <String, Device>{};
    try {
      box = Hive.isBoxOpen('devices')
          ? Hive.box<Device>('devices')
          : await Hive.openBox<Device>('devices');
      for (final device in box.values) {
        // 去重只限同一 Project：唔同舖頭可以有相同 SN，唔好互相覆寫
        if (projectId != null && device.projectId != projectId) continue;
        final key = _serialKey(device.serialNumber);
        if (key.isNotEmpty) bySerial.putIfAbsent(key, () => device);
      }
    } catch (_) {
      box = null;
    }

    var added = 0;
    var updated = 0;
    var skipped = 0;
    var failed = 0;
    final errors = <String>[];
    // 已處理設備（id -> 設備），保持首次出現次序；同 SN 之後嘅行會更新佢。
    final resultById = <String, Device>{};
    // 邊啲 id 係更新現有設備（寫入失敗時扣數用）。
    final updatedIds = <String>{};
    var foundHeader = false;

    for (final sheet in excel.tables.entries) {
      final rows = sheet.value.rows;
      final headerIndex = _findHeaderRow(rows, config);
      if (headerIndex == null) {
        // 冇設備名稱欄嘅工作表（例如說明頁）唔當失敗，記低俾 UI 參考。
        if (rows.any((row) => !_isBlankRow(row))) {
          errors.add('工作表「${sheet.key}」找不到設備名稱欄，已跳過');
        }
        continue;
      }
      foundHeader = true;
      final headers = rows[headerIndex]
          .map((cell) => _normalizeHeader(_cellText(cell)))
          .toList();

      // 最後一行有資料嘅行之後嘅空白行唔計（避免格式造成嘅尾隨空行灌水）。
      var lastDataRow = headerIndex;
      for (var i = rows.length - 1; i > headerIndex; i--) {
        if (!_isBlankRow(rows[i])) {
          lastDataRow = i;
          break;
        }
      }

      for (var i = headerIndex + 1; i <= lastDataRow; i++) {
        final row = rows[i];
        final excelRowNumber = i + 1; // Excel 顯示嘅行號（1 起）
        if (_isBlankRow(row)) {
          skipped++;
          continue;
        }
        try {
          final map = _rowToHeaderMap(headers, row, config);
          final parsed = deviceFromImportRow(
            map,
            config: config,
            id: const Uuid().v4(),
            projectId: projectId,
          );
          if (parsed == null) {
            failed++;
            errors.add('工作表「${sheet.key}」第 $excelRowNumber 行：缺少設備名稱，已跳過');
            continue;
          }

          final key = _serialKey(parsed.serialNumber);
          final existing = key.isEmpty ? null : bySerial[key];
          final Device toSave;
          if (existing != null) {
            toSave = _mergeForUpdate(existing, parsed, map, config);
            updated++;
            updatedIds.add(toSave.id);
          } else {
            toSave = parsed;
            added++;
          }
          if (key.isNotEmpty) bySerial[key] = toSave;
          resultById[toSave.id] = toSave;
        } catch (e) {
          // 單行出錯唔好拖垮成批，記低行號繼續。
          failed++;
          errors.add('工作表「${sheet.key}」第 $excelRowNumber 行：$e');
        }
      }
    }

    if (!foundHeader) {
      const message = '找不到設備名稱欄，請用匯出檔案或範本格式（標題行要有「設備名稱」）';
      _lastImportSummary = ImportSummary(errors: [message, ...errors]);
      throw const FormatException(message);
    }

    // await 寫入 Hive；寫唔到嘅逐個計失敗，唔會扮成功。
    final saved = <Device>[];
    if (box != null) {
      for (final device in resultById.values) {
        try {
          await box.put(device.id, device);
          saved.add(device);
        } catch (e) {
          failed++;
          // 之前已按新增/更新計咗，寫唔到要扣返，數字先準確。
          if (updatedIds.contains(device.id)) {
            if (updated > 0) updated--;
          } else if (added > 0) {
            added--;
          }
          errors.add('設備「${device.name}」寫入失敗: $e');
        }
      }
    } else {
      saved.addAll(resultById.values);
    }

    _lastImportSummary = ImportSummary(
      added: added,
      updated: updated,
      skipped: skipped,
      failed: failed,
      errors: errors,
    );
    return saved;
  }

  /// 表單設置可能俾用戶刪走咗 core 欄（名稱/SN 等）；匯入解析時補返，
  /// 檔案入面有嗰啲欄先對應得到、SN 先去到重。唔影響匯出欄位。
  static FormConfiguration _configForImport(FormConfiguration config) {
    const coreDefaults = {
      'name': '設備名稱',
      'model': '型號',
      'serialNumber': 'SN碼',
      'deviceType': '設備類型',
      'deviceStatus': '設備狀態',
      'photo': '照片',
    };
    final existingIds = config.fields.map((f) => f.id).toSet();
    final missing = <FormFieldConfig>[];
    var order = 1000;
    for (final entry in coreDefaults.entries) {
      if (!existingIds.contains(entry.key)) {
        missing.add(FormFieldConfig(
          id: entry.key,
          name: entry.value,
          order: order++,
        ));
      }
    }
    if (missing.isEmpty) return config;
    return FormConfiguration(fields: [...config.fields, ...missing]);
  }

  /// Core 欄嘅常見別名（正規化後比較：細楷、去空白/底線/連字號/斜線）。
  static const _coreAliases = <String, List<String>>{
    'name': ['設備名稱', '名稱', '設備名', 'name', 'devicename', 'device'],
    'model': ['設備型號', '型號', 'model', 'devicemodel'],
    'serialNumber': [
      '序列號',
      '序號',
      'sn碼',
      'sn',
      'serialnumber',
      'serialno',
      'serial',
    ],
    'deviceType': ['設備類型', '類型', '種類', '類別', 'type', 'devicetype'],
    'deviceStatus': ['狀態', '設備狀態', 'status', 'devicestatus'],
    'photo': ['照片', '相片', '圖片', 'photo', 'photopath'],
    'createdAt': ['建立時間', '建立日期', 'createdat'],
    'lastUpdated': ['最後更新', '更新時間', 'lastupdated', 'updatedat'],
  };

  /// device_export.dart 入面 deviceFromImportRow 認得嘅別名 key，
  /// 注入呢啲 key 令唔同寫法嘅標題都對應到同一 core 欄。
  static const _canonicalKeys = <String, List<String>>{
    'name': ['設備名稱', '名稱', 'name', 'Name'],
    'model': ['設備型號', '型號', 'model', 'Model'],
    'serialNumber': [
      '序列號',
      'SN碼',
      'sn',
      'SN',
      'serial number',
      'Serial Number'
    ],
    'deviceType': ['設備類型', '類型', 'type', 'Type'],
    'deviceStatus': ['狀態', '設備狀態', 'status', 'Status'],
    'photo': ['照片', '相片', 'photo', 'Photo'],
    'createdAt': ['建立時間', 'createdAt'],
    'lastUpdated': ['最後更新', 'lastUpdated'],
  };

  static String _normalizeHeader(String header) => header
      .replaceAll('\uFEFF', '')
      .replaceAll('\u3000', ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static String _aliasKey(String header) => _normalizeHeader(header)
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_\-/]'), '');

  /// 搵標題行：頭 10 行入面第一行有設備名稱欄（或表單設置名稱欄）嘅行，
  /// 容許標題上面有標題文字/空白行，欄位次序任意。
  static int? _findHeaderRow(List<List<Data?>> rows, FormConfiguration config) {
    final nameFieldNames = {
      for (final f in config.fields)
        if (f.id == 'name') _aliasKey(f.name),
    };
    final limit = min(rows.length, 10);
    for (var i = 0; i < limit; i++) {
      for (final cell in rows[i]) {
        final key = _aliasKey(_cellText(cell));
        if (key.isEmpty) continue;
        if (_coreAliases['name']!.contains(key) ||
            nameFieldNames.contains(key)) {
          return i;
        }
      }
    }
    return null;
  }

  /// 一行資料 -> header 對應嘅 map。短行（格數少過標題）當後面係空，
  /// 長行多出嘅格忽略；重覆標題以第一個有值嘅為準。
  static Map<String, String> _rowToHeaderMap(
    List<String> headers,
    List<Data?> row,
    FormConfiguration config,
  ) {
    final map = <String, String>{};
    final injections = <String, String>{};

    for (var j = 0; j < headers.length; j++) {
      final header = headers[j];
      if (header.isEmpty) continue;
      final value = j < row.length ? _cellText(row[j]).trim() : '';
      final existing = map[header];
      if (existing == null || (existing.isEmpty && value.isNotEmpty)) {
        map[header] = value;
      }
      if (value.isEmpty) continue;

      // 表單設置欄名只差空白/大小楷都對應返設置入面嘅寫法。
      for (final field in config.fields) {
        if (_aliasKey(field.name) == _aliasKey(header)) {
          injections.putIfAbsent(field.name, () => value);
        }
      }
      // Core 欄別名：注入 deviceFromImportRow 認得嘅 key。
      for (final entry in _coreAliases.entries) {
        if (entry.value.contains(_aliasKey(header))) {
          for (final key in _canonicalKeys[entry.key] ?? const <String>[]) {
            injections.putIfAbsent(key, () => value);
          }
          for (final field in config.fields) {
            if (field.id == entry.key) {
              injections.putIfAbsent(field.name, () => value);
            }
          }
        }
      }
    }

    injections.forEach((key, value) {
      final existing = map[key];
      if (existing == null || existing.isEmpty) map[key] = value;
    });
    return map;
  }

  /// 檔案入面某 core 欄有冇實際俾值（決定更新時覆唔覆蓋現有資料）。
  static bool _rowHasValue(
      Map<String, String> map, String fieldId, FormConfiguration config) {
    final keys = <String>{
      ...?_canonicalKeys[fieldId],
      for (final f in config.fields)
        if (f.id == fieldId) f.name,
    };
    return keys.any((k) => (map[k]?.trim().isNotEmpty ?? false));
  }

  /// SN 已存在：用匯入資料更新現有設備，保留現有 id 同檔案冇俾嘅資料
  /// （位置、自訂欄、相片、建立時間等），唔會因為欄位缺失而洗走舊資料。
  static Device _mergeForUpdate(
    Device existing,
    Device parsed,
    Map<String, String> map,
    FormConfiguration config,
  ) {
    final mergedDynamic = <String, String>{
      ...?existing.dynamicFields,
      ...?parsed.dynamicFields,
    };
    return Device(
      id: existing.id,
      name: parsed.name,
      deviceModel: _rowHasValue(map, 'model', config)
          ? parsed.deviceModel
          : existing.deviceModel,
      serialNumber: parsed.serialNumber,
      type:
          _rowHasValue(map, 'deviceType', config) ? parsed.type : existing.type,
      status: _rowHasValue(map, 'deviceStatus', config)
          ? parsed.status
          : existing.status,
      buildingName: existing.buildingName,
      floor: existing.floor,
      room: existing.room,
      customFields: existing.customFields,
      photoPath: parsed.photoPath ?? existing.photoPath,
      dynamicFields: mergedDynamic.isEmpty ? null : mergedDynamic,
      createdAt: existing.createdAt ?? parsed.createdAt,
      lastUpdated: DateTime.now(),
      projectId: existing.projectId ?? parsed.projectId,
    );
  }

  static String _serialKey(String serialNumber) =>
      serialNumber.trim().toUpperCase();

  static bool _isBlankRow(List<Data?> row) =>
      row.every((cell) => _cellText(cell).trim().isEmpty);

  /// 格仔轉文字：數字 SN 唔好變「12345.0」，日期轉返可解析嘅格式。
  static String _cellText(Data? cell) {
    final value = cell?.value;
    return switch (value) {
      null => '',
      TextCellValue v => v.value.toString(),
      IntCellValue v => v.value.toString(),
      DoubleCellValue v =>
        v.value == v.value.truncateToDouble() && v.value.abs() < 1e15
            ? v.value.toInt().toString()
            : v.value.toString(),
      BoolCellValue v => v.value.toString(),
      DateCellValue v =>
        '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}',
      DateTimeCellValue v => v.asDateTimeLocal().toString(),
      TimeCellValue v => v.toString(),
      FormulaCellValue _ => '',
    };
  }

  /// 生成唯一ID
  static String generateUniqueId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = Random().nextInt(10000);
    return 'dev_${timestamp}_$random';
  }
}
