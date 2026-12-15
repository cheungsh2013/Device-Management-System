import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import '../models/device.dart';
import '../core/result.dart';

final deviceServiceProvider = Provider<DeviceService>((ref) {
  return DeviceService();
});

class DeviceService {
  Future<Result<List<Device>>> getDevices() async {
    try {
      final box = await Hive.openBox<Device>('devices');
      final devices = box.values.toList();
      return Result.success(devices);
    } catch (e) {
      return Result.error('獲取設備列表失敗: $e');
    }
  }

  Future<Result<Device>> getDeviceById(String id) async {
    try {
      final box = await Hive.openBox<Device>('devices');
      final device = box.get(id);
      if (device == null) {
        return Result.error('找不到指定設備');
      }
      return Result.success(device);
    } catch (e) {
      return Result.error('獲取設備詳情失敗: $e');
    }
  }

  Future<Result<void>> addDevice(Device device) async {
    try {
      final box = await Hive.openBox<Device>('devices');
      await box.put(device.id, device);
      return const Result.success(null);
    } catch (e) {
      return Result.error('添加設備失敗: $e');
    }
  }

  Future<Result<void>> updateDevice(Device device) async {
    try {
      final box = await Hive.openBox<Device>('devices');
      await box.put(device.id, device);
      return const Result.success(null);
    } catch (e) {
      return Result.error('更新設備失敗: $e');
    }
  }

  Future<Result<void>> deleteDevice(String id) async {
    try {
      final box = await Hive.openBox<Device>('devices');
      await box.delete(id);
      return const Result.success(null);
    } catch (e) {
      return Result.error('刪除設備失敗: $e');
    }
  }

  Future<Result<void>> deleteAllDevices() async {
    try {
      final box = await Hive.openBox<Device>('devices');
      await box.clear();
      return const Result.success(null);
    } catch (e) {
      return Result.error('刪除所有設備失敗: $e');
    }
  }
} 