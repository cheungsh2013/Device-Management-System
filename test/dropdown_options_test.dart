import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/services/device_export.dart';
import 'package:device_management_new/services/dropdown_options.dart';

void main() {
  test('內置下拉冇存選項時顯示預設選項', () {
    final type = FormFieldConfig(
        id: 'deviceType', name: '設備類型', order: 0,
        type: FormFieldType.dropdown);
    expect(effectiveDropdownOptions(type), containsAll(['網絡設備', '其他']));
    final status = FormFieldConfig(
        id: 'deviceStatus', name: '設備狀態', order: 1,
        type: FormFieldType.status);
    expect(effectiveDropdownOptions(status), contains('使用中'));
    expect(isDropdownField(status), isTrue);
  });

  test('自訂選項 round-trip 經 Hive 保存', () async {
    final dir = await Directory.systemTemp.createTemp('dropdown_test');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(15)) {
      Hive.registerAdapter(FormFieldTypeAdapter());
    }
    if (!Hive.isAdapterRegistered(16)) {
      Hive.registerAdapter(FormFieldConfigAdapter());
    }
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter(FormConfigurationAdapter());
    }
    final box = await Hive.openBox<FormConfiguration>('formConfigTest');
    final field = FormFieldConfig(
      id: 'deviceType', name: '設備類型', order: 0,
      type: FormFieldType.dropdown,
      options: ['網絡設備', '新選項A', '其他'],
    );
    await box.put('default', FormConfiguration(fields: [field]));
    final loaded = box.get('default')!.fields.single;
    expect(loaded.options, ['網絡設備', '新選項A', '其他']);
    expect(effectiveDropdownOptions(loaded), loaded.options);
    await box.close();
    await dir.delete(recursive: true);
  });

  test('舊值唔喺新選項入面都保留，匯出原樣', () {
    expect(optionsWithCurrent(['A', 'B'], '舊值'), ['A', 'B', '舊值']);
    final device = Device(
      id: '1', name: 'x', deviceModel: '', serialNumber: '',
      type: DeviceType.other, status: DeviceStatus.active,
      dynamicFields: {'deviceType': '自訂類型', 'deviceStatus': '自訂狀態'},
    );
    expect(deviceColumnValue(device, const ExportColumn('deviceType', '設備類型')),
        '自訂類型');
    expect(
        deviceColumnValue(device, const ExportColumn('deviceStatus', '設備狀態')),
        '自訂狀態');
    final imported = deviceFromImportRow(
      {'設備名稱': 'x', '設備類型': '自訂類型', '設備狀態': '自訂狀態'},
      id: '2',
    );
    expect(imported!.dynamicFields?['deviceType'], '自訂類型');
    expect(imported.dynamicFields?['deviceStatus'], '自訂狀態');
  });
}
