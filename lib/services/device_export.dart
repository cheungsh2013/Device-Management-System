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
};

const _coreColumns = [
  ExportColumn('name', '設備名稱'),
  ExportColumn('model', '設備型號'),
  ExportColumn('serialNumber', '序列號'),
  ExportColumn('deviceType', '設備類型'),
  ExportColumn('deviceStatus', '狀態'),
  ExportColumn('buildingName', '大廈'),
  ExportColumn('floor', '樓層'),
  ExportColumn('room', '房間'),
];

const _timestampColumns = [
  ExportColumn('createdAt', '建立時間'),
  ExportColumn('lastUpdated', '最後更新'),
];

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

/// 砌匯出欄位清單：core + 位置 + 全部自訂欄位 + 時間。
/// 自訂欄位來源（按次序、去重）：表單配置入面嘅非 core 欄位、
/// 設備 dynamicFields 入面有嘅 key、設備 customFields 嘅 label。
List<ExportColumn> buildExportColumns(
  List<Device> devices, {
  FormConfiguration? config,
}) {
  final columns = [..._coreColumns];
  final seenKeys = columns.map((c) => c.key).toSet();
  final seenHeaders = columns.map((c) => c.header).toSet();

  void addCustom(String key, String header) {
    if (key.isEmpty || seenKeys.contains(key)) return;
    // 欄名同 core 撞名時加後綴，匯入先分得返。
    var h = header.isEmpty ? key : header;
    if (seenHeaders.contains(h)) h = '$h (自訂)';
    seenKeys.add(key);
    seenHeaders.add(h);
    columns.add(ExportColumn(key, h));
  }

  if (config != null) {
    for (final field in config.getSortedFields()) {
      if (coreFieldIds.contains(field.id)) continue;
      if (field.type == FormFieldType.photo) continue;
      addCustom(field.id, field.name);
    }
  }
  for (final device in devices) {
    device.dynamicFields?.forEach((key, _) {
      if (!coreFieldIds.contains(key)) addCustom(key, key);
    });
  }
  for (final device in devices) {
    for (final field in device.customFields ?? const []) {
      addCustom(field.label, field.label);
    }
  }

  columns.addAll(_timestampColumns);
  return columns;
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
      return deviceTypeLabel(device.type);
    case 'deviceStatus':
      return deviceStatusLabel(device.status);
    case 'buildingName':
      return device.buildingName ?? '';
    case 'floor':
      return device.floor ?? '';
    case 'room':
      return device.room ?? '';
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
/// 認得嘅 core/位置/時間欄直接入返對應欄位，其餘欄全部入 dynamicFields：
/// header 對得上表單配置欄名就用返欄位 id，唔對就用 header 本身做 key，
/// 確保匯出再匯入唔會唔見自訂欄位資料。
Device? deviceFromImportRow(
  Map<String, String> row, {
  FormConfiguration? config,
  required String id,
}) {
  String? pick(List<String> headers) {
    for (final h in headers) {
      final v = row[h]?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  final name = pick(['設備名稱', '名稱', 'name', 'Name']);
  if (name == null) return null;

  const consumedHeaders = {
    '設備名稱', '名稱', 'name', 'Name',
    '設備型號', '型號', 'model', 'Model',
    '序列號', 'SN碼', 'sn', 'SN', 'serial number', 'Serial Number',
    '設備類型', '類型', 'type', 'Type',
    '狀態', '設備狀態', 'status', 'Status',
    '大廈', 'building', 'Building',
    '樓層', 'floor', 'Floor',
    '房間', 'room', 'Room',
    '建立時間', 'createdAt',
    '最後更新', 'lastUpdated',
  };

  final nameToId = <String, String>{};
  if (config != null) {
    for (final field in config.fields) {
      if (!coreFieldIds.contains(field.id)) nameToId[field.name] = field.id;
    }
  }

  final dynamicFields = <String, String>{};
  row.forEach((header, value) {
    final h = header.trim();
    if (h.isEmpty || consumedHeaders.contains(h)) return;
    final v = value.trim();
    if (v.isEmpty) return;
    var key = nameToId[h] ?? h;
    if (key.endsWith(' (自訂)')) key = key.substring(0, key.length - 5);
    dynamicFields[nameToId[key] ?? key] = v;
  });

  DateTime? parseDate(String? v) =>
      v == null ? null : DateTime.tryParse(v.replaceAll('/', '-'));

  final now = DateTime.now();
  return Device(
    id: id,
    name: name,
    deviceModel: pick(['設備型號', '型號', 'model', 'Model']) ?? '未知型號',
    serialNumber:
        pick(['序列號', 'SN碼', 'sn', 'SN', 'serial number', 'Serial Number']) ??
            '',
    type: parseDeviceType(pick(['設備類型', '類型', 'type', 'Type']) ?? ''),
    status: parseDeviceStatus(pick(['狀態', '設備狀態', 'status', 'Status']) ?? ''),
    buildingName: pick(['大廈', 'building', 'Building']),
    floor: pick(['樓層', 'floor', 'Floor']),
    room: pick(['房間', 'room', 'Room']),
    dynamicFields: dynamicFields.isEmpty ? null : dynamicFields,
    createdAt: parseDate(pick(['建立時間', 'createdAt'])) ?? now,
    lastUpdated: parseDate(pick(['最後更新', 'lastUpdated'])) ?? now,
  );
}
