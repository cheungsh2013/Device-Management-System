// 補回缺失的 ViewModel（scan_screen 引用）
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/device.dart';
import '../services/device_service.dart';

class DeviceViewModel extends StateNotifier<List<Device>> {
  final DeviceService _service;
  DeviceViewModel(this._service) : super([]);

  Future<Device?> findDeviceBySN(String serialNumber,
      {String? projectId}) async {
    final result = await _service.getDevices();
    final devices = result.data ?? [];
    state = devices;
    for (final d in devices) {
      if (d.serialNumber == serialNumber &&
          (projectId == null || d.projectId == projectId)) {
        return d;
      }
    }
    return null;
  }
}

final deviceViewModelProvider =
    StateNotifierProvider<DeviceViewModel, List<Device>>((ref) {
  return DeviceViewModel(ref.read(deviceServiceProvider));
});
