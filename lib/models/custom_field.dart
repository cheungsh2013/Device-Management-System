import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hive/hive.dart';

part 'custom_field.freezed.dart';
part 'custom_field.g.dart';

@HiveType(typeId: 13)
enum FieldType {
  @HiveField(0)
  @JsonValue('text')
  text,

  @HiveField(1)
  @JsonValue('checkbox')
  checkbox,

  @HiveField(2)
  @JsonValue('date')
  date,
}

@freezed
@HiveType(typeId: 14)
class CustomField with _$CustomField {
  const factory CustomField({
    @HiveField(0)
    required String label,

    @HiveField(1)
    required String value,

    @HiveField(2)
    required FieldType type,
  }) = _CustomField;

  factory CustomField.fromJson(Map<String, dynamic> json) =>
      _$CustomFieldFromJson(json);
}
 