import 'package:hive/hive.dart';

@HiveType(typeId: 1)
enum DeviceStatus {
  @HiveField(0)
  active,    // 使用中
  @HiveField(1)
  keepByBu,  // Keep By BU
  @HiveField(2)
  collectByIt, // Collect By IT
  @HiveField(3)
  writeOff,  // Write-Off
  @HiveField(4)
  returnToWarehouse, // Return to warehouse
  @HiveField(5)
  maintenance,   // 維修中
  @HiveField(6)
  inactive,      // 未使用
}

extension DeviceStatusExtension on DeviceStatus {
  String get label {
    switch (this) {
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
} 