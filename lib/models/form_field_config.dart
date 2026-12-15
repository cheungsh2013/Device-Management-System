import 'package:hive/hive.dart';
part 'form_field_config.g.dart';

@HiveType(typeId: 15)
enum FormFieldType {
  @HiveField(0)
  text,
  
  @HiveField(1)
  dropdown,
  
  @HiveField(2)
  scanner,
  
  @HiveField(3)
  photo,
  
  @HiveField(4)
  custom,
  
  @HiveField(5)
  status
}

@HiveType(typeId: 16)
class FormFieldConfig {
  @HiveField(0)
  final String id;
  
  @HiveField(1)
  final String name;
  
  @HiveField(2)
  final int order;
  
  @HiveField(3)
  final bool isRequired;
  
  @HiveField(4)
  final bool isVisible;
  
  @HiveField(5)
  final FormFieldType type;
  
  @HiveField(6)
  final List<String>? options;

  FormFieldConfig({
    required this.id,
    required this.name,
    required this.order,
    this.isRequired = false,
    this.isVisible = true,
    this.type = FormFieldType.text,
    this.options,
  });

  // 複製物件的方法
  FormFieldConfig copyWith({
    String? id,
    String? name,
    int? order,
    bool? isRequired,
    bool? isVisible,
    FormFieldType? type,
    List<String>? options,
  }) {
    return FormFieldConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      order: order ?? this.order,
      isRequired: isRequired ?? this.isRequired,
      isVisible: isVisible ?? this.isVisible,
      type: type ?? this.type,
      options: options ?? this.options,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'order': order,
      'isVisible': isVisible,
      'isRequired': isRequired,
      'type': type.toString().split('.').last,
      'options': options,
    };
  }
  
  factory FormFieldConfig.fromJson(Map<String, dynamic> json) {
    return FormFieldConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      order: json['order'] as int,
      isVisible: json['isVisible'] as bool? ?? true,
      isRequired: json['isRequired'] as bool? ?? false,
      type: FormFieldType.values[json['type'] as int],
      options: (json['options'] as List<dynamic>?)?.cast<String>(),
    );
  }

  @override
  String toString() {
    return 'FormFieldConfig{id: $id, name: $name, order: $order, isRequired: $isRequired, isVisible: $isVisible, type: $type}';
  }
}

@HiveType(typeId: 6)
class FormConfiguration {
  @HiveField(0)
  final List<FormFieldConfig> fields;
  
  FormConfiguration({
    required this.fields,
  });
  
  FormConfiguration copyWith({
    List<FormFieldConfig>? fields,
  }) {
    return FormConfiguration(
      fields: fields ?? this.fields,
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'fields': fields.map((field) => field.toJson()).toList(),
    };
  }
  
  factory FormConfiguration.fromJson(Map<String, dynamic> json) {
    return FormConfiguration(
      fields: (json['fields'] as List<dynamic>)
          .map((e) => FormFieldConfig.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
  
  @override
  String toString() {
    final fieldsInfo = fields.map((f) => '\n  {id: ${f.id}, name: ${f.name}, order: ${f.order}, isRequired: ${f.isRequired}, isVisible: ${f.isVisible}, type: ${f.type}}').join(',');
    return 'FormConfiguration{fields: [$fieldsInfo\n]}';
  }
  
  // 創建默認的表單配置
  factory FormConfiguration.createDefault() {
    print('創建默認表單配置...');
    return FormConfiguration(
      fields: [
        FormFieldConfig(
          id: 'photo',
          name: '照片',
          order: 0,
          isRequired: false,
        ),
        FormFieldConfig(
          id: 'name',
          name: '設備名稱',
          order: 1,
          isRequired: true,
        ),
        FormFieldConfig(
          id: 'model',
          name: '型號',
          order: 2,
          isRequired: false,
          type: FormFieldType.scanner,
        ),
        FormFieldConfig(
          id: 'serialNumber',
          name: 'SN碼',
          order: 3,
          isRequired: false,
          type: FormFieldType.scanner,
        ),
        FormFieldConfig(
          id: 'deviceType',
          name: '設備類型',
          order: 4,
          isRequired: false,
        ),
        FormFieldConfig(
          id: 'deviceStatus',
          name: '設備狀態',
          order: 5,
          isRequired: true,
          type: FormFieldType.status,
        ),
      ],
    );
  }
  
  // 根據字段順序排序
  List<FormFieldConfig> getSortedFields() {
    final sorted = List<FormFieldConfig>.from(fields);
    sorted.sort((a, b) => a.order.compareTo(b.order));
    return sorted;
  }
  
  // 獲取可見字段
  List<FormFieldConfig> getVisibleFields() {
    return getSortedFields().where((field) => field.isVisible).toList();
  }
} 