// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'form_field_config.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class FormFieldConfigAdapter extends TypeAdapter<FormFieldConfig> {
  @override
  final int typeId = 16;

  @override
  FormFieldConfig read(BinaryReader reader) {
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
  }

  @override
  void write(BinaryWriter writer, FormFieldConfig obj) {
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
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormFieldConfigAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class FormConfigurationAdapter extends TypeAdapter<FormConfiguration> {
  @override
  final int typeId = 6;

  @override
  FormConfiguration read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return FormConfiguration(
      fields: (fields[0] as List).cast<FormFieldConfig>(),
    );
  }

  @override
  void write(BinaryWriter writer, FormConfiguration obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.fields);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormConfigurationAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class FormFieldTypeAdapter extends TypeAdapter<FormFieldType> {
  @override
  final int typeId = 15;

  @override
  FormFieldType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return FormFieldType.text;
      case 1:
        return FormFieldType.dropdown;
      case 2:
        return FormFieldType.scanner;
      case 3:
        return FormFieldType.photo;
      case 4:
        return FormFieldType.custom;
      case 5:
        return FormFieldType.status;
      default:
        return FormFieldType.text;
    }
  }

  @override
  void write(BinaryWriter writer, FormFieldType obj) {
    switch (obj) {
      case FormFieldType.text:
        writer.writeByte(0);
        break;
      case FormFieldType.dropdown:
        writer.writeByte(1);
        break;
      case FormFieldType.scanner:
        writer.writeByte(2);
        break;
      case FormFieldType.photo:
        writer.writeByte(3);
        break;
      case FormFieldType.custom:
        writer.writeByte(4);
        break;
      case FormFieldType.status:
        writer.writeByte(5);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormFieldTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
