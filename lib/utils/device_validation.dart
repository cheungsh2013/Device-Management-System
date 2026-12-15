import 'package:device_management_new/models/device.dart';

class DeviceValidation {
  static String? validateDeviceName(String? value) {
    if (value == null || value.isEmpty) {
      return '設備名稱不能為空';
    }
    return null;
  }

  static String? validateDeviceSN(String? value) {
    if (value == null || value.isEmpty) {
      return '設備序號不能為空';
    }
    return null;
  }

  static String? validateDeviceStatus(String? value) {
    if (value == null || value.isEmpty) {
      return '設備狀態不能為空';
    }
    return null;
  }

  static String? validateDevice(Device device) {
    final nameError = validateDeviceName(device.name);
    if (nameError != null) return nameError;

    final snError = validateDeviceSN(device.serialNumber);
    if (snError != null) return snError;

    final statusError = validateDeviceStatus(device.status.toString());
    if (statusError != null) return statusError;

    return null;
  }
} 