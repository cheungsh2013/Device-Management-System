import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:device_management_new/models/custom_field.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/device_status.dart';
part 'device.g.dart';

@HiveType(typeId: 12)
class Device extends HiveObject {
  @HiveField(0)
  final String id;
  
  @HiveField(1)
  final String name;
  
  @HiveField(2)
  final String deviceModel;
  
  @HiveField(3)
  final String serialNumber;
  
  @HiveField(4)
  final DeviceType type;
  
  @HiveField(5)
  final DeviceStatus status;
  
  @HiveField(6)
  final String? buildingName;
  
  @HiveField(7)
  final String? floor;
  
  @HiveField(8)
  final String? room;
  
  @HiveField(9)
  final List<CustomField>? customFields;
  
  @HiveField(10)
  final String? photoPath;
  
  @HiveField(11)
  final Map<String, String>? dynamicFields;
  
  @HiveField(12)
  final DateTime? createdAt;
  
  @HiveField(13)
  final DateTime? lastUpdated;

  /// 所屬 Project（舖頭）id；舊資料為 null，遷移時放入預設 Project。
  @HiveField(14)
  final String? projectId;

  Device({
    required this.id,
    required this.name,
    required this.deviceModel,
    required this.serialNumber,
    required this.type,
    required this.status,
    this.buildingName,
    this.floor,
    this.room,
    this.customFields,
    this.photoPath,
    this.dynamicFields,
    this.createdAt,
    this.lastUpdated,
    this.projectId,
  });

  Device copyWith({String? projectId, String? name}) {
    return Device(
      id: id,
      name: name ?? this.name,
      deviceModel: deviceModel,
      serialNumber: serialNumber,
      type: type,
      status: status,
      buildingName: buildingName,
      floor: floor,
      room: room,
      customFields: customFields,
      photoPath: photoPath,
      dynamicFields: dynamicFields,
      createdAt: createdAt,
      lastUpdated: lastUpdated,
      projectId: projectId ?? this.projectId,
    );
  }

  String get location => [
    buildingName,
    floor != null ? '$floor樓' : null,
    room
  ].where((element) => element != null).join(' ');

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'deviceModel': deviceModel,
      'serialNumber': serialNumber,
      'type': type.toString(),
      'status': status.toString(),
      'buildingName': buildingName,
      'floor': floor,
      'room': room,
      'customFields': customFields?.map((e) => e.toJson()).toList(),
      'photoPath': photoPath,
      'dynamicFields': dynamicFields,
      'createdAt': createdAt?.toIso8601String(),
      'lastUpdated': lastUpdated?.toIso8601String(),
      'projectId': projectId,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'deviceModel': deviceModel,
      'serialNumber': serialNumber,
      'type': type.toString(),
      'status': status.toString(),
      'createdAt': createdAt?.toIso8601String(),
      'lastUpdated': lastUpdated?.toIso8601String(),
    };
  }

  factory Device.fromMap(Map<String, dynamic> map) {
    return Device(
      id: map['id'] as String,
      name: map['name'] as String,
      deviceModel: map['deviceModel'] as String,
      serialNumber: map['serialNumber'] as String,
      type: DeviceType.values.firstWhere(
        (type) => type.toString() == 'DeviceType.${map['type']}',
        orElse: () => DeviceType.other,
      ),
      status: DeviceStatus.values.firstWhere(
        (status) => status.toString() == 'DeviceStatus.${map['status']}',
        orElse: () => DeviceStatus.active,
      ),
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : null,
      lastUpdated: map['lastUpdated'] != null
          ? DateTime.parse(map['lastUpdated'] as String)
          : null,
    );
  }

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] as String,
      name: json['name'] as String,
      deviceModel: json['deviceModel'] as String,
      serialNumber: json['serialNumber'] as String,
      type: DeviceType.values.firstWhere(
        (type) => type.toString() == json['type'],
        orElse: () => DeviceType.other,
      ),
      status: DeviceStatus.values.firstWhere(
        (status) => status.toString() == json['status'],
        orElse: () => DeviceStatus.active,
      ),
      buildingName: json['buildingName'] as String?,
      floor: json['floor'] as String?,
      room: json['room'] as String?,
      customFields: (json['customFields'] as List<dynamic>?)
          ?.map((e) => CustomField.fromJson(e as Map<String, dynamic>))
          .toList(),
      photoPath: json['photoPath'] as String?,
      dynamicFields: (json['dynamicFields'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'] as String)
          : null,
      projectId: json['projectId'] as String?,
    );
  }
}

extension DeviceStatusExtension on DeviceStatus {
  String get statusLabel {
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

  Color get statusColor {
    switch (this) {
      case DeviceStatus.active:
        return Colors.green;
      case DeviceStatus.keepByBu:
        return Colors.purple;
      case DeviceStatus.collectByIt:
        return Colors.brown;
      case DeviceStatus.writeOff:
        return Colors.red;
      case DeviceStatus.returnToWarehouse:
        return Colors.blue;
      case DeviceStatus.maintenance:
        return Colors.orange;
      case DeviceStatus.inactive:
        return Colors.red;
    }
  }
}

extension DeviceTypeExtension on DeviceType {
  IconData get icon {
    switch (this) {
      case DeviceType.computer:
        return Icons.computer;
      case DeviceType.printer:
        return Icons.print;
      case DeviceType.network:
        return Icons.router;
      case DeviceType.pos:
        return Icons.point_of_sale;
      case DeviceType.creditCard:
        return Icons.credit_card;
      case DeviceType.octopus:
        return Icons.contactless;
      case DeviceType.other:
        return Icons.devices_other;
    }
  }

  String get label {
    switch (this) {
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
} 