import 'package:hive/hive.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/device_status.dart';
import 'dart:convert';
import '../models/form_field_config.dart';
import 'package:device_management_new/models/custom_field.dart';
import 'package:device_management_new/models/project.dart';

// 設備類型適配器
class DeviceTypeAdapter extends TypeAdapter<DeviceType> {
  @override
  DeviceType read(BinaryReader reader) {
    return DeviceType.values[reader.readInt()];
  }

  @override
  void write(BinaryWriter writer, DeviceType obj) {
    writer.writeInt(obj.index);
  }

  @override
  int get typeId => 10;
}

// 設備狀態適配器
class DeviceStatusAdapter extends TypeAdapter<DeviceStatus> {
  @override
  DeviceStatus read(BinaryReader reader) {
    return DeviceStatus.values[reader.readInt()];
  }

  @override
  void write(BinaryWriter writer, DeviceStatus obj) {
    writer.writeInt(obj.index);
  }

  @override
  int get typeId => 11;
}

// 設備適配器
class DeviceAdapter extends TypeAdapter<Device> {
  @override
  final int typeId = 12;

  @override
  Device read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    // 新格式跟足 model 欄位編號 (6=大廈 7=樓層 8=房間 9=customFields
    // 10=photoPath 11=dynamicFields 12=createdAt 13=lastUpdated)。
    // 舊格式無 12/13，編號整體前移 (7=customFields 8=photoPath
    // 9=dynamicFields 10=createdAt 11=lastUpdated)，要分開讀，避免舊資料 crash。
    final isNewFormat = fields.containsKey(12) || fields.containsKey(13);
    String? asString(dynamic v) => v is String ? v : null;
    List<CustomField>? asCustomFields(dynamic v) =>
        v is List ? v.whereType<CustomField>().toList() : null;
    Map<String, String>? asDynamicFields(dynamic v) => v is Map
        ? v.map((k, val) => MapEntry(k.toString(), val.toString()))
        : null;
    DateTime? asDateTime(dynamic v) => v is DateTime ? v : null;
    return Device(
      id: fields[0] as String,
      name: fields[1] as String,
      deviceModel: fields[2] as String,
      serialNumber: fields[3] as String,
      type: fields[4] as DeviceType,
      status: fields[5] as DeviceStatus,
      buildingName: isNewFormat ? asString(fields[6]) : null,
      floor: isNewFormat ? asString(fields[7]) : null,
      room: isNewFormat ? asString(fields[8]) : null,
      customFields: asCustomFields(fields[isNewFormat ? 9 : 7]),
      photoPath: asString(fields[isNewFormat ? 10 : 8]),
      dynamicFields: asDynamicFields(fields[isNewFormat ? 11 : 9]),
      createdAt: asDateTime(fields[isNewFormat ? 12 : 10]),
      lastUpdated: asDateTime(fields[isNewFormat ? 13 : 11]),
      // 14 係 Project 功能新增；舊資料冇呢欄就係 null，遷移時再分組。
      projectId: asString(fields[14]),
    );
  }

  @override
  void write(BinaryWriter writer, Device obj) {
    writer
      ..writeByte(15)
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
      ..write(obj.lastUpdated)
      ..writeByte(14)
      ..write(obj.projectId);
  }
}

// 自定義字段適配器
class CustomFieldAdapter extends TypeAdapter<CustomField> {
  @override
  CustomField read(BinaryReader reader) {
    try {
      final label = reader.readString();
      final value = reader.readString();
      final type = FieldType.values[reader.readInt()];
      
      return CustomField(
        label: label,
        value: value,
        type: type,
      );
    } catch (e) {
      print('讀取自定義字段時出錯: $e');
      return const CustomField(
        label: 'error',
        value: 'error',
        type: FieldType.text,
      );
    }
  }

  @override
  void write(BinaryWriter writer, CustomField obj) {
    try {
      writer.writeString(obj.label);
      writer.writeString(obj.value);
      writer.writeInt(obj.type.index);
    } catch (e) {
      print('寫入自定義字段時出錯: $e');
    }
  }

  @override
  int get typeId => 14;
}

// 註冊所有 Hive 適配器
Future<void> registerAdapters() async {
  print('開始註冊 Hive 適配器...');
  
  try {
    // 設備相關適配器
    if (!Hive.isAdapterRegistered(10)) {
      print('註冊 DeviceTypeAdapter (typeId: 10)');
      Hive.registerAdapter(DeviceTypeAdapter());
    }
    
    if (!Hive.isAdapterRegistered(11)) {
      print('註冊 DeviceStatusAdapter (typeId: 11)');
      Hive.registerAdapter(DeviceStatusAdapter());
    }
    
    if (!Hive.isAdapterRegistered(12)) {
      print('註冊 DeviceAdapter (typeId: 12)');
      Hive.registerAdapter(DeviceAdapter());
    }
    
    // 自定義字段相關適配器
    if (!Hive.isAdapterRegistered(13)) {
      print('註冊 FieldTypeAdapter (typeId: 13)');
      Hive.registerAdapter(FieldTypeAdapter());
    }
    
    if (!Hive.isAdapterRegistered(14)) {
      print('註冊 CustomFieldAdapter (typeId: 14)');
      Hive.registerAdapter(CustomFieldAdapter());
    }
    
    // 表單配置相關適配器
    if (!Hive.isAdapterRegistered(15)) {
      print('註冊 FormFieldTypeAdapter (typeId: 15)');
      Hive.registerAdapter(FormFieldTypeAdapter());
    }
    
    if (!Hive.isAdapterRegistered(16)) {
      print('註冊 FormFieldConfigAdapter (typeId: 16)');
      Hive.registerAdapter(FormFieldConfigAdapter());
    }
    
    if (!Hive.isAdapterRegistered(17)) {
      print('註冊 FormConfigurationAdapter (typeId: 17)');
      Hive.registerAdapter(FormConfigurationAdapter());
    }
    
    if (!Hive.isAdapterRegistered(18)) {
      print('註冊 ProjectAdapter (typeId: 18)');
      Hive.registerAdapter(ProjectAdapter());
    }

    print('所有 Hive 適配器註冊完成');
  } catch (e) {
    print('註冊 Hive 適配器時出錯: $e');
    rethrow;
  }
}

class FormConfigurationAdapter extends TypeAdapter<FormConfiguration> {
  @override
  final int typeId = 17;

  @override
  FormConfiguration read(BinaryReader reader) {
    try {
      final numOfFields = reader.readByte();
      final fields = <int, dynamic>{
        for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
      };
      
      return FormConfiguration(
        fields: (fields[0] as List).cast<FormFieldConfig>(),
      );
    } catch (e) {
      print('讀取表單配置時出錯: $e');
      return FormConfiguration(fields: []);
    }
  }

  @override
  void write(BinaryWriter writer, FormConfiguration obj) {
    try {
      writer
        ..writeByte(1)
        ..writeByte(0)
        ..write(obj.fields);
    } catch (e) {
      print('寫入表單配置時出錯: $e');
    }
  }
}

class FormFieldConfigAdapter extends TypeAdapter<FormFieldConfig> {
  @override
  final int typeId = 16;

  @override
  FormFieldConfig read(BinaryReader reader) {
    try {
      final numOfFields = reader.readByte();
      final fields = <int, dynamic>{
        for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
      };
      
      return FormFieldConfig(
        id: fields[0] as String,
        name: fields[1] as String,
        order: fields[2] as int,
        isRequired: fields[3] as bool,
        isVisible: fields[4] as bool,
        type: fields[5] as FormFieldType,
        options: (fields[6] as List?)?.cast<String>(),
      );
    } catch (e) {
      print('讀取表單字段配置時出錯: $e');
      return FormFieldConfig(
        id: 'error',
        name: 'Error Field',
        order: 0,
        isRequired: false,
        isVisible: true,
        type: FormFieldType.text,
      );
    }
  }

  @override
  void write(BinaryWriter writer, FormFieldConfig obj) {
    try {
      writer
        ..writeByte(7)
        ..writeByte(0)
        ..write(obj.id)
        ..writeByte(1)
        ..write(obj.name)
        ..writeByte(2)
        ..write(obj.order)
        ..writeByte(3)
        ..write(obj.isRequired)
        ..writeByte(4)
        ..write(obj.isVisible)
        ..writeByte(5)
        ..write(obj.type)
        ..writeByte(6)
        ..write(obj.options);
    } catch (e) {
      print('寫入表單字段配置時出錯: $e');
    }
  }
}

class FormFieldTypeAdapter extends TypeAdapter<FormFieldType> {
  @override
  final int typeId = 15;

  @override
  FormFieldType read(BinaryReader reader) {
    return FormFieldType.values[reader.readInt()];
  }

  @override
  void write(BinaryWriter writer, FormFieldType obj) {
    writer.writeInt(obj.index);
  }
} 

// Project（舖頭）適配器
class ProjectAdapter extends TypeAdapter<Project> {
  @override
  final int typeId = 18;

  @override
  Project read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Project(
      id: fields[0] as String,
      name: fields[1] as String,
      createdAt: fields[2] is DateTime ? fields[2] as DateTime : null,
      lastUpdated: fields[3] is DateTime ? fields[3] as DateTime : null,
    );
  }

  @override
  void write(BinaryWriter writer, Project obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.createdAt)
      ..writeByte(3)
      ..write(obj.lastUpdated);
  }
}
