// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeviceAdapter extends TypeAdapter<Device> {
  @override
  final int typeId = 12;

  @override
  Device read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Device(
      id: fields[0] as String,
      name: fields[1] as String,
      deviceModel: fields[2] as String,
      serialNumber: fields[3] as String,
      type: fields[4] as DeviceType,
      status: fields[5] as DeviceStatus,
      buildingName: fields[6] as String?,
      floor: fields[7] as String?,
      room: fields[8] as String?,
      customFields: (fields[9] as List?)?.cast<CustomField>(),
      photoPath: fields[10] as String?,
      dynamicFields: (fields[11] as Map?)?.cast<String, String>(),
      createdAt: fields[12] as DateTime?,
      lastUpdated: fields[13] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, Device obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.deviceModel)
      ..writeByte(3)
      ..write(obj.serialNumber)
      ..writeByte(4)
      ..write(obj.type)
      ..writeByte(5)
      ..write(obj.status)
      ..writeByte(6)
      ..write(obj.buildingName)
      ..writeByte(7)
      ..write(obj.floor)
      ..writeByte(8)
      ..write(obj.room)
      ..writeByte(9)
      ..write(obj.customFields)
      ..writeByte(10)
      ..write(obj.photoPath)
      ..writeByte(11)
      ..write(obj.dynamicFields)
      ..writeByte(12)
      ..write(obj.createdAt)
      ..writeByte(13)
      ..write(obj.lastUpdated);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
