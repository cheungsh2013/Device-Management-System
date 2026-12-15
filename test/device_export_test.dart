import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/services/device_export.dart';

void main() {
  // 表單設置：預設欄 + 用戶加嘅「檢查人員」「姨」（order 故意唔順，驗證按配置次序輸出）
  final config = FormConfiguration(fields: [
    FormFieldConfig(id: 'custom_auntie', name: '姨', order: 6),
    FormFieldConfig(id: 'name', name: '設備名稱', order: 0, isRequired: true),
    FormFieldConfig(id: 'model', name: '型號', order: 1),
    FormFieldConfig(id: 'serialNumber', name: 'SN碼', order: 2),
    FormFieldConfig(id: 'deviceType', name: '設備類型', order: 3),
    FormFieldConfig(
        id: 'deviceStatus',
        name: '設備狀態',
        order: 4,
        type: FormFieldType.status),
    FormFieldConfig(
        id: 'dropdown_inspector',
        name: '檢查人員',
        order: 5,
        type: FormFieldType.dropdown,
        options: ['阿明', '阿強']),
  ]);

  Device makeDevice() => Device(
        id: '1',
        name: 'POS機',
        deviceModel: 'M1',
        serialNumber: 'SN123',
        type: DeviceType.pos,
        status: DeviceStatus.maintenance,
        // 舊資料仲有位置，匯出都唔應該出
        buildingName: 'A座',
        floor: '3',
        room: '301',
        dynamicFields: {'dropdown_inspector': '阿明', 'custom_auntie': '陳姨'},
        createdAt: DateTime(2026, 12, 15, 10, 30),
        lastUpdated: DateTime(2026, 12, 15, 11, 0),
      );

  test('export columns == form config fields only, in config order', () {
    final columns = buildExportColumns([makeDevice()], config: config);
    final headers = columns.map((c) => c.header).toList();
    expect(headers,
        ['設備名稱', '型號', 'SN碼', '設備類型', '設備狀態', '檢查人員', '姨']);
    expect(headers, isNot(contains('大廈')));
    expect(headers, isNot(contains('樓層')));
    expect(headers, isNot(contains('房間')));
    expect(headers, isNot(contains('建立時間')));
    expect(headers, isNot(contains('最後更新')));

    final row = deviceToExportRow(makeDevice(), columns);
    final map = Map.fromIterables(headers, row);
    expect(map['檢查人員'], '阿明');
    expect(map['姨'], '陳姨');
    expect(map['設備狀態'], '維修中');
  });

  test('custom data not in config is not exported', () {
    final bareConfig = FormConfiguration(fields: [
      FormFieldConfig(id: 'name', name: '設備名稱', order: 0),
    ]);
    final headers = buildExportColumns([makeDevice()], config: bareConfig)
        .map((c) => c.header)
        .toList();
    expect(headers, ['設備名稱']);
  });

  test('timestamps exported only when added to form config', () {
    final withTime = FormConfiguration(fields: [
      FormFieldConfig(id: 'name', name: '設備名稱', order: 0),
      FormFieldConfig(id: 'createdAt', name: '建立時間', order: 1),
    ]);
    final columns = buildExportColumns([makeDevice()], config: withTime);
    expect(columns.map((c) => c.header).toList(), ['設備名稱', '建立時間']);
    expect(deviceToExportRow(makeDevice(), columns).last, '2026-12-15 10:30:00');
  });

  test('export -> import round trip maps columns to config fields', () {
    final device = makeDevice();
    final columns = buildExportColumns([device], config: config);
    final row = Map.fromIterables(
      columns.map((c) => c.header),
      deviceToExportRow(device, columns),
    );
    // 舊檔多出嘅位置/時間欄應該被忽略
    row['大廈'] = 'A座';
    row['樓層'] = '3';
    row['房間'] = '301';
    row['建立時間'] = '2026-12-15 10:30:00';

    final imported = deviceFromImportRow(row, config: config, id: '2')!;
    expect(imported.name, 'POS機');
    expect(imported.deviceModel, 'M1');
    expect(imported.serialNumber, 'SN123');
    expect(imported.type, DeviceType.pos);
    expect(imported.status, DeviceStatus.maintenance);
    expect(imported.dynamicFields?['dropdown_inspector'], '阿明');
    expect(imported.dynamicFields?['custom_auntie'], '陳姨');
    expect(imported.buildingName, isNull);
    expect(imported.floor, isNull);
    expect(imported.room, isNull);
  });

  test('Chinese status labels parse back', () {
    expect(parseDeviceStatus('維修中'), DeviceStatus.maintenance);
    expect(parseDeviceStatus('未使用'), DeviceStatus.inactive);
    expect(parseDeviceStatus('使用中'), DeviceStatus.active);
  });
}
