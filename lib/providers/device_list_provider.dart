import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:sqflite/sqflite.dart';

import '../models/device.dart';
import '../services/excel_service.dart';
import '../services/database_helper.dart';

final deviceListProvider = AsyncNotifierProvider<DeviceListNotifier, List<Device>>(() {
  return DeviceListNotifier();
});

class DeviceListNotifier extends AsyncNotifier<List<Device>> {
  @override
  Future<List<Device>> build() async {
    return _loadDevices();
  }

  Future<List<Device>> _loadDevices() async {
    final db = await DatabaseHelper.instance.database;
    final List<Map<String, dynamic>> maps = await db.query('devices');
    return List.generate(maps.length, (i) {
      return Device.fromMap(maps[i]);
    });
  }

  Future<void> refreshDevices() async {
    state = const AsyncValue.loading();
    state = AsyncValue.data(await _loadDevices());
  }

  Future<void> addDevice(Device device) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'devices',
      device.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    refreshDevices();
  }

  Future<void> updateDevice(Device device) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'devices',
      device.toMap(),
      where: 'id = ?',
      whereArgs: [device.id],
    );
    refreshDevices();
  }

  Future<void> deleteDevice(String id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(
      'devices',
      where: 'id = ?',
      whereArgs: [id],
    );
    refreshDevices();
  }

  Future<void> deleteAllDevices() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('devices');
    refreshDevices();
  }

  Future<void> importDevices(List<Device> devices) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      for (final device in devices) {
        await txn.insert(
          'devices',
          device.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    refreshDevices();
  }

  /// 從Excel導入設備
  Future<void> importDevicesFromExcel() async {
    try {
      print('開始導入設備流程...');
      state = const AsyncValue.loading();
      
      print('調用 ExcelService.importDevices() 進行Excel導入...');
      final result = await ExcelService.importDevices();
      
      result.when(
        success: (devices) async {
          print('Excel導入成功，獲取到 ${devices.length} 個設備');
          
          if (devices.isEmpty) {
            print('警告: 導入的設備列表為空');
            state = AsyncValue.error('未能從Excel檔案匯入任何設備。請檢查檔案格式是否正確。', StackTrace.current);
            return;
          }
          
          print('開始將設備保存到Hive數據庫...');
          try {
            final box = await Hive.openBox<Device>('devices');
            print('Hive數據庫開啟狀態: ${box.isOpen ? '已開啟' : '未開啟'}, 路徑: ${box.path}');
            print('Hive數據庫當前設備數量: ${box.length}');
            
            int successCount = 0;
            int failCount = 0;
            List<String> errorMessages = [];
            
            for (var device in devices) {
              try {
                print('正在保存設備: ${device.name} (ID: ${device.id})');
                await box.put(device.id, device);
                print('✓ 設備 ${device.name} 保存成功');
                successCount++;
              } catch (e) {
                print('✗ 設備 ${device.name} 保存失敗: $e');
                failCount++;
                errorMessages.add('${device.name}: $e');
              }
            }
            
            print('設備保存完成 - 成功: $successCount, 失敗: $failCount');
            if (failCount > 0) {
              print('保存失敗的設備錯誤信息: ${errorMessages.join(', ')}');
            }
            
            print('刷新設備列表...');
            await refreshDevices();
            
            if (failCount > 0) {
              state = AsyncValue.error(
                '成功導入 $successCount 個設備，$failCount 個設備導入失敗', 
                StackTrace.current
              );
            } else {
              final devices = await _loadDevices();
              state = AsyncValue.data(devices);
            }
            
            print('Excel導入流程結束');
          } catch (e) {
            print('數據庫操作出錯: $e');
            state = AsyncValue.error('保存設備數據失敗: $e', StackTrace.current);
          }
        },
        failure: (message) {
          print('Excel導入發生錯誤: $message');
          state = AsyncValue.error('設備導入失敗: $message', StackTrace.current);
        },
      );
    } catch (e, stack) {
      print('設備導入過程中發生異常: $e');
      print('錯誤堆疊: $stack');
      state = AsyncValue.error('設備導入過程中發生異常: $e', stack);
    }
  }
} 