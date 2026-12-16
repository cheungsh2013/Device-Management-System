import '../models/device_status.dart';
import '../models/device_type.dart';
import '../models/form_field_config.dart';

const defaultDeviceTypeOptions = ['電腦','打印機','網絡設備','收銀機','信用咭機','八達通機','其他'];
const defaultDeviceStatusOptions = ['使用中','Keep By BU','Collect By IT','Write-Off','Return to warehouse','維修中','未使用'];

bool isDropdownField(FormFieldConfig f) =>
    f.type == FormFieldType.dropdown ||
    f.type == FormFieldType.status ||
    f.id == 'deviceType' ||
    f.id == 'deviceStatus';

List<String> effectiveDropdownOptions(FormFieldConfig f) {
  final opts = (f.options ?? const <String>[])
      .map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  if (opts.isNotEmpty) return opts;
  if (f.id == 'deviceType') return List.of(defaultDeviceTypeOptions);
  if (f.id == 'deviceStatus') return List.of(defaultDeviceStatusOptions);
  return opts;
}

String deviceTypeOptionLabel(DeviceType t) =>
    defaultDeviceTypeOptions[DeviceType.values.indexOf(t)];
String deviceStatusOptionLabel(DeviceStatus s) =>
    defaultDeviceStatusOptions[DeviceStatus.values.indexOf(s)];

DeviceType? deviceTypeForLabel(String label) {
  final i = defaultDeviceTypeOptions.indexOf(label.trim());
  return i < 0 ? null : DeviceType.values[i];
}
DeviceStatus? deviceStatusForLabel(String label) {
  final i = defaultDeviceStatusOptions.indexOf(label.trim());
  return i < 0 ? null : DeviceStatus.values[i];
}

/// Options for device form: configured options plus current value if it was
/// renamed/deleted from config, so existing device values are preserved.
List<String> optionsWithCurrent(List<String> options, String? current) {
  final result = List<String>.from(options);
  if (current != null && current.trim().isNotEmpty && !result.contains(current)) {
    result.add(current);
  }
  return result;
}
