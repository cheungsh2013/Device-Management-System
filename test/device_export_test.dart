import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/services/device_export.dart';

void main() {
  final config = FormConfiguration(fields: [
    FormFieldConfig(id: 'name', name: '設備名稱', order: 0),
    FormFieldConfig(
        id: 'dropdown_inspector',
        name: '檢查人員',
        order: 1,
        type: FormFieldType.dropdown,
        options: ['阿明', '阿強']),
    FormFieldConfig(id: 'custom_auntie', name: '姨', order: 2),
  ]);

  Device makeDevice() => Device(
        id: '1',
        name: 'POS機',
        deviceModel: 'M1',
        serialNumber: 'SN123',
        type: DeviceType.pos,
        status: DeviceStatus.maintenance,
        buildingName: 'A座',
        floor: '3',
        room: '301',
        dynamicFields: {'dropdown_inspector': '阿明', 'custom_auntie': '陳姨'},
        createdAt: DateTime(2026, 12, 15, 10, 30),
        lastUpdated: DateTime(2026, 12, 15, 11, 0),
      );

  test('export columns include location, custom fields, timestamps', () {
    final columns = buildExportColumns([makeDevice()], config: config);
    final headers = columns.map((c) => c.header).toList();
    expect(headers, containsAll(['大廈', '樓層', '房間', '檢查人員', '姨', '建立時間', '最後更新']));
    final row = deviceToExportRow(makeDevice(), columns);
    final map = Map.fromIterables(headers, row);
    expect(map['檢查人員'], '阿明');
    expect(map['姨'], '陳姨');
    expect(map['大廈'], 'A座');
    expect(map['狀態'], '維修中');
  });

  test('export -> import round trip preserves custom fields and status', () {
    final device = makeDevice();
    final columns = buildExportColumns([device], config: config);
    final row = Map.fromIterables(
      columns.map((c) => c.header),
      deviceToExportRow(device, columns),
    );
    final imported = deviceFromImportRow(row, config: config, id: '2')!;
    expect(imported.status, DeviceStatus.maintenance);
    expect(imported.type, DeviceType.pos);
    expect(imported.buildingName, 'A座');
    expect(imported.floor, '3');
    expect(imported.room, '301');
    expect(imported.dynamicFields?['dropdown_inspector'], '阿明');
    expect(imported.dynamicFields?['custom_auntie'], '陳姨');
    expect(imported.createdAt, DateTime(2026, 12, 15, 10, 30));
  });

  test('Chinese status labels parse back', () {
    expect(parseDeviceStatus('維修中'), DeviceStatus.maintenance);
    expect(parseDeviceStatus('未使用'), DeviceStatus.inactive);
    expect(parseDeviceStatus('使用中'), DeviceStatus.active);
  });
}
