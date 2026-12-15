import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/form_field_config.dart';
import '../core/result.dart';

class FormConfigService {
  static const String boxName = 'formConfig';
  static const String defaultKey = 'default';
  
  Future<DataResult<FormConfiguration>> getFormConfiguration() async {
    try {
      print('開始獲取表單配置...');
      final box = await Hive.openBox<FormConfiguration>(boxName);
      print('表單配置 box 已打開');
      
      final config = box.get(defaultKey);
      print('獲取到的配置: ${config?.fields.length ?? 0} 個字段');
      
      if (config != null) {
        print('返回現有配置');
        return DataResult.success(config);
      }
      
      // 如果沒有配置，創建默認配置
      print('創建默認配置...');
      final defaultConfig = FormConfiguration(
        fields: [
          FormFieldConfig(
            id: 'name',
            name: '設備名稱',
            order: 0,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'model',
            name: '型號',
            order: 1,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'serialNumber',
            name: 'SN碼',
            order: 2,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'deviceType',
            name: '設備類型',
            order: 3,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.dropdown,
          ),
          FormFieldConfig(
            id: 'deviceStatus',
            name: '設備狀態',
            order: 4,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.dropdown,
          ),
          FormFieldConfig(
            id: 'customFields',
            name: '自定義字段',
            order: 5,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.custom,
          ),
          FormFieldConfig(
            id: 'photo',
            name: '照片',
            order: 6,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.photo,
          ),
        ],
      );
      
      print('保存默認配置...');
      await box.put(defaultKey, defaultConfig);
      print('默認配置已保存');
      
      return DataResult.success(defaultConfig);
    } catch (e) {
      print('獲取表單配置時出錯: $e');
      return DataResult.error('獲取表單配置失敗: $e');
    }
  }
  
  Future<DataResult<void>> saveFormConfiguration(FormConfiguration config) async {
    try {
      print('開始保存表單配置...');
      print('配置包含 ${config.fields.length} 個字段');
      
      final box = await Hive.openBox<FormConfiguration>(boxName);
      print('表單配置 box 已打開');
      
      await box.put(defaultKey, config);
      print('表單配置已保存');
      
      return DataResult.success(null);
    } catch (e) {
      print('保存表單配置時出錯: $e');
      return DataResult.error('保存表單配置失敗: $e');
    }
  }
}

final formConfigServiceProvider = Provider<FormConfigService>((ref) {
  return FormConfigService();
}); 