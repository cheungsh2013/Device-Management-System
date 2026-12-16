import 'package:hive/hive.dart';
import 'package:intl/intl.dart';

import '../models/device.dart';
import '../models/device_status.dart';
import '../models/device_type.dart';
import '../models/form_field_config.dart';

/// 一欄匯出欄位：[key] 係內部識別（core 欄位名或自訂欄位 id），
/// [header] 係匯出檔案入面見到嘅欄名。
class ExportColumn {
  final String key;
  final String header;
  const ExportColumn(this.key, this.header);
}

/// 表單配置入面屬於 core 欄位嘅 id，唔當自訂欄位重覆匯出。
const coreFieldIds = {
  'name',
  'model',
  'serialNumber',
  'deviceType',
  'deviceStatus',
  'photo',
  'createdAt',
  'lastUpdated',
};

final _dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

/// 由 Hive 讀表單配置（攞唔到就回 null，匯出照樣用設備本身嘅資料）。
Future<FormConfiguration?> loadFormConfigurationForExport() async {
  try {
    final box = Hive.isBoxOpen('formConfig')
        ? Hive.box<FormConfiguration>('formConfig')
        : await Hive.openBox<FormConfiguration>('formConfig');
    return box.get('default');
  } catch (_) {
    return null;
  }
}

/// 砌匯出欄位清單：完全跟表單設置（可見欄位、按配置次序），
/// 唔加任何寫死欄位——冇位置（大廈/樓層/房間），
/// 冇建立/更新時間，除非用戶自己喺表單設置加咗嗰啲欄。
/// 攞唔到配置時用預設表單配置。
List<ExportColumn> buildExportColumns(
  List<Device> devices, {
  FormConfiguration? config,
}) {
  final effective = config ?? FormConfiguration.createDefault();
  final seenIds = <String>{};
  return [
    for (final field in effective.getVisibleFields())
      if (seenIds.add(field.id)) ExportColumn(field.id, field.name),
  ];
}

String deviceColumnValue(Device device, ExportColumn column) {
  switch (column.key) {
    case 'name':
      return device.name;
    case 'model':
      return device.deviceModel;
    case 'serialNumber':
      return device.serialNumber;
    case 'deviceType':
      return device.dynamicFields?['deviceType'] ??
          deviceTypeLabel(device.type);
    case 'deviceStatus':
      return device.dynamicFields?['deviceStatus'] ??
          deviceStatusLabel(device.status);
    case 'photo':
      return device.photoPath ?? '';
    case 'createdAt':
      return device.createdAt == null
          ? ''
          : _dateFormat.format(device.createdAt!);
    case 'lastUpdated':
      return device.lastUpdated == null
          ? ''
          : _dateFormat.format(device.lastUpdated!);
    default:
      final dynamic = device.dynamicFields?[column.key];
      if (dynamic != null) return dynamic;
      for (final field in device.customFields ?? const []) {
        if (field.label == column.key || field.label == column.header) {
          return field.value;
        }
      }
      return '';
  }
}

List<String> deviceToExportRow(Device device, List<ExportColumn> columns) =>
    columns.map((c) => deviceColumnValue(device, c)).toList();

String deviceTypeLabel(DeviceType type) {
  switch (type) {
    case DeviceType.computer:
      return '電腦';
    case DeviceType.printer:
      return '打印機';
    case DeviceType.network:
      return '網絡設備';
    case DeviceType.pos:
      return '收銀機';
    case DeviceType.creditCard:
      return '信用咭機';
    case DeviceType.octopus:
      return '八達通機';
    case DeviceType.other:
      return '其他';
  }
}

String deviceStatusLabel(DeviceStatus status) {
  switch (status) {
    case DeviceStatus.active:
      return '使用中';
    case DeviceStatus.keepByBu:
      return 'Keep By BU';
    case DeviceStatus.collectByIt:
      return 'Collect By IT';
    case DeviceStatus.writeOff:
      return 'Write-Off';
    case DeviceStatus.returnToWarehouse:
      return 'Return to warehouse';
    case DeviceStatus.maintenance:
      return '維修中';
    case DeviceStatus.inactive:
      return '未使用';
  }
}

DeviceType parseDeviceType(String value) {
  final v = value.trim().toLowerCase();
  for (final type in DeviceType.values) {
    if (v == type.name.toLowerCase() ||
        v == deviceTypeLabel(type).toLowerCase()) {
      return type;
    }
  }
  if (v.contains('computer') || v.contains('pc') || v.contains('laptop')) {
    return DeviceType.computer;
  }
  if (v.contains('printer') || v.contains('scanner')) {
    return DeviceType.printer;
  }
  if (v.contains('network') || v.contains('router') || v.contains('switch')) {
    return DeviceType.network;
  }
  if (v.contains('pos') || v.contains('cash register')) return DeviceType.pos;
  if (v.contains('credit') || v.contains('card')) {
    return DeviceType.creditCard;
  }
  if (v.contains('octopus')) return DeviceType.octopus;
  if (v.contains('電腦')) return DeviceType.computer;
  if (v.contains('打印') || v.contains('印表')) return DeviceType.printer;
  if (v.contains('網絡') || v.contains('網路')) return DeviceType.network;
  if (v.contains('收銀')) return DeviceType.pos;
  if (v.contains('信用')) return DeviceType.creditCard;
  if (v.contains('八達通')) return DeviceType.octopus;
  return DeviceType.other;
}

/// 解析狀態：匯出寫中文，匯入必須認得返中文（同時兼容英文）。
DeviceStatus parseDeviceStatus(String value) {
  final v = value.trim().toLowerCase();
  for (final status in DeviceStatus.values) {
    if (v == status.name.toLowerCase() ||
        v == deviceStatusLabel(status).toLowerCase()) {
      return status;
    }
  }
  if (v.contains('維修') || v.contains('maintenance') || v.contains('repair')) {
    return DeviceStatus.maintenance;
  }
  if (v.contains('未使用') || v.contains('inactive') || v.contains('unused')) {
    return DeviceStatus.inactive;
  }
  if (v.contains('keep by bu')) return DeviceStatus.keepByBu;
  if (v.contains('collect by it')) return DeviceStatus.collectByIt;
  if (v.contains('write-off') || v.contains('write off') || v.contains('報銷')) {
    return DeviceStatus.writeOff;
  }
  if (v.contains('warehouse') || v.contains('倉')) {
    return DeviceStatus.returnToWarehouse;
  }
  return DeviceStatus.active;
}

/// 將一行匯入資料（header -> 值）轉返做 Device。
/// 只對應表單設置入面嘅欄位：core 欄入返對應屬性，
/// 其餘配置欄入 dynamicFields（用欄位 id 做 key）。
/// 配置以外嘅欄（例如舊檔嘅大廈/樓層/房間/時間）一律忽略。
/// core 欄同時接受常見別名 header（型號/SN碼/狀態等）。
Device? deviceFromImportRow(
  Map<String, String> row, {
  FormConfiguration? config,
  required String id,
  String? projectId,
}) {
  final effective = config ?? FormConfiguration.createDefault();

  const aliases = <String, List<String>>{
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

  // 配置欄位 id -> 匯入值（先用配置欄名，再用 core 別名）
  final values = <String, String>{};
  for (final field in effective.fields) {
    var v = row[field.name]?.trim();
    if (v == null || v.isEmpty) {
      for (final alias in aliases[field.id] ?? const <String>[]) {
        v = row[alias]?.trim();
        if (v != null && v.isNotEmpty) break;
      }
    }
    if (v != null && v.isNotEmpty) values[field.id] = v;
  }

  // 表單設置可以刪走設備名稱欄：冇名稱欄時唔好成行掉棄，
  // 用第一個有值欄或者預設名，資料照入。
  final hasNameField = effective.fields.any((f) => f.id == 'name');
  final name = values['name'] ??
      (hasNameField
          ? null
          : (values.values.isNotEmpty ? values.values.first : '未命名設備'));
  if (name == null) return null;

  final dynamicFields = <String, String>{
    for (final e in values.entries)
      if (!coreFieldIds.contains(e.key)) e.key: e.value,
    // 自訂下拉選項值要原樣保留，唔好俾 enum 解析食走
    if (values['deviceType'] != null) 'deviceType': values['deviceType']!,
    if (values['deviceStatus'] != null)
      'deviceStatus': values['deviceStatus']!,
  };

  DateTime? parseDate(String? v) =>
      v == null ? null : DateTime.tryParse(v.replaceAll('/', '-'));

  final now = DateTime.now();
  return Device(
    id: id,
    name: name,
    deviceModel: values['model'] ?? '未知型號',
    serialNumber: values['serialNumber'] ?? '',
    type: parseDeviceType(values['deviceType'] ?? ''),
    status: parseDeviceStatus(values['deviceStatus'] ?? ''),
    photoPath: values['photo'],
    dynamicFields: dynamicFields.isEmpty ? null : dynamicFields,
    createdAt: parseDate(values['createdAt']) ?? now,
    lastUpdated: parseDate(values['lastUpdated']) ?? now,
    projectId: projectId,
  );
}

/// 清理用戶輸入嘅匯出檔案名：去掉副檔名同唔合法字元，空名用預設。
String sanitizeExportFileName(String input, {String fallback = '設備清單'}) {
  var name = input.trim();
  name =
      name.replaceAll(RegExp(r'\.(xlsx|pdf|html)$', caseSensitive: false), '');
  name = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  name = name.replaceAll(RegExp(r'^\.+'), '').trim();
  return name.isEmpty ? fallback : name;
}
