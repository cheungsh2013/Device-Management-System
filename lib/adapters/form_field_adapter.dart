import 'package:hive/hive.dart';
import '../models/form_field_config.dart';

class FormFieldTypeAdapter extends TypeAdapter<FormFieldType> {
  @override
  final int typeId = 20;

  @override
  FormFieldType read(BinaryReader reader) {
    return FormFieldType.values[reader.readInt()];
  }

  @override
  void write(BinaryWriter writer, FormFieldType obj) {
    writer.writeInt(obj.index);
  }
} 