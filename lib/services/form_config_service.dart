import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../core/result.dart';
import '../models/form_field_config.dart';

// 提供者
final formConfigServiceProvider = Provider<FormConfigService>((ref) {
  return FormConfigService();
});

// 表單配置服務
class FormConfigService {
  static const String _boxName = 'formConfig';
  static const String _configKey = 'default';
  
  // 獲取表單配置
  Future<Result<FormConfiguration>> getFormConfiguration() async {
    print('獲取表單配置...');
    try {
      // 確保首先關閉任何現有的box，避免使用緩存數據
      if (Hive.isBoxOpen(_boxName)) {
        print('關閉現有的表單配置box以確保獲取最新數據');
        await Hive.box<FormConfiguration>(_boxName).close();
      }
      
      // 重新打開configBox
      final box = await Hive.openBox<FormConfiguration>(_boxName);
      
      // 從Hive檢索配置 (使用key '_configKey')
      print('從Hive讀取表單配置，檢查是否包含設備狀態字段...');
      FormConfiguration? config = box.get(_configKey);
      
      // 檢查是否包含設備狀態字段，這是必須的
      if (config != null) {
        print('找到表單配置，字段數量: ${config.fields.length}');
        final hasDeviceStatusField = config.fields.any((field) => field.id == 'deviceStatus');
        print('表單配置包含設備狀態字段：$hasDeviceStatusField');
        
        if (!hasDeviceStatusField) {
          // 如果沒有，添加設備狀態字段
          print('表單配置不包含設備狀態字段，添加該字段');
          final fields = List<FormFieldConfig>.from(config.fields);
          fields.add(FormFieldConfig(id: 'deviceStatus', name: '設備狀態', order: fields.length, isRequired: true));
          config = FormConfiguration(fields: fields);
          await box.put(_configKey, config);
        }
      } else {
        // 如果沒有配置，創建默認配置
        print('未找到表單配置，創建默認配置');
        config = FormConfiguration.createDefault();
        await box.put(_configKey, config);
      }
      
      print('表單配置加載成功，字段數量: ${config.fields.length}');
      print('表單配置字段: ${config.fields.map((f) => '${f.id}:${f.name}').join(', ')}');
      
      return Result.success(config);
    } catch (e) {
      print('獲取表單配置時發生錯誤: $e');
      return Result.error('獲取表單配置失敗: $e');
    }
  }
  
  // 重置表單配置為默認值（包含設備狀態）
  Future<DataResult<bool>> resetFormConfiguration() async {
    try {
      final box = await Hive.openBox<FormConfiguration>(_boxName);
      // 清除現有配置
      await box.clear();
      
      // 創建新的默認配置（包含設備狀態）
      final defaultConfig = FormConfiguration.createDefault();
      await box.put(_configKey, defaultConfig);
      
      print('表單配置已重置為默認值，包含設備狀態字段');
      return DataResult.success(true);
    } catch (e) {
      print('重置表單配置失敗: $e');
      return DataResult.error('重置表單配置失敗: $e');
    }
  }
  
  // 保存表單配置
  Future<DataResult<bool>> saveFormConfiguration(FormConfiguration config) async {
    try {
      print('開始保存表單配置到Hive...');
      
      // 檢查配置是否包含設備狀態字段
      final hasDeviceStatus = config.fields.any((field) => field.id == 'deviceStatus');
      if (!hasDeviceStatus) {
        print('警告：要保存的配置中不包含設備狀態字段，將添加此字段');
        // 獲取默認的設備狀態字段
        final defaultConfig = FormConfiguration.createDefault();
        final statusField = defaultConfig.fields.firstWhere(
          (f) => f.id == 'deviceStatus',
          orElse: () => FormFieldConfig(
            id: 'deviceStatus',
            name: '設備狀態',
            order: config.fields.length,
            isRequired: true,
            type: FormFieldType.status,
          ),
        );
        
        // 將設備狀態字段添加到配置中
        final updatedFields = [...config.fields, statusField];
        // 更新字段順序
        for (int i = 0; i < updatedFields.length; i++) {
          updatedFields[i] = updatedFields[i].copyWith(order: i);
        }
        
        // 更新配置
        config = FormConfiguration(fields: updatedFields);
      }
      
      try {
        // 關閉現有的box以確保刷新緩存
        await Hive.box<FormConfiguration>(_boxName).close();
      } catch (e) {
        print('關閉現有box時出錯，將繼續: $e');
      }
      
      // 重新打開box
      print('打開表單配置box...');
      final box = await Hive.openBox<FormConfiguration>(_boxName);
      
      print('寫入新的表單配置...');
      await box.put(_configKey, config);
      
      print('確保數據已寫入...');
      await box.flush();
      
      // 檢查配置是否成功保存
      final savedConfig = box.get(_configKey);
      if (savedConfig == null) {
        print('保存後無法讀取配置，可能保存失敗');
        return DataResult.error('保存後無法讀取配置');
      }
      
      print('檢查設備狀態字段是否保存成功...');
      final hasSavedDeviceStatus = savedConfig.fields.any((field) => field.id == 'deviceStatus');
      print('保存的配置${hasSavedDeviceStatus ? '包含' : '不包含'}設備狀態字段');
      
      if (!hasSavedDeviceStatus) {
        print('嚴重錯誤：保存後的配置中仍然沒有設備狀態字段！');
        // 嘗試重置為默認配置
        await resetFormConfiguration();
        return DataResult.error('保存後的配置缺少必要的設備狀態字段，已重置為默認配置');
      }
      
      print('表單配置保存成功');
      return DataResult.success(true);
    } catch (e) {
      print('保存表單配置失敗: $e');
      return DataResult.error('保存表單配置失敗: $e');
    }
  }
  
  // 更新字段順序
  Future<DataResult<FormConfiguration>> updateFieldOrder(List<String> fieldIds) async {
    try {
      final configResult = await getFormConfiguration();
      
      if (configResult.isSuccess && configResult.data != null) {
        final currentConfig = configResult.data!;
        
        // 基於現有配置創建新的字段列表
        final updatedFields = <FormFieldConfig>[];
        
        // 先按照新順序加入字段
        for (int i = 0; i < fieldIds.length; i++) {
          final fieldId = fieldIds[i];
          final existingField = currentConfig.fields.firstWhere(
            (field) => field.id == fieldId,
            orElse: () => throw Exception('找不到ID為 $fieldId 的字段'),
          );
          updatedFields.add(existingField.copyWith(order: i));
        }
        
        // 創建更新後的配置
        final updatedConfig = FormConfiguration(fields: updatedFields);
        
        // 保存配置
        final saveResult = await saveFormConfiguration(updatedConfig);
        
        if (saveResult.isSuccess) {
          return DataResult.success(updatedConfig);
        } else {
          return DataResult.error(saveResult.error ?? '保存表單配置失敗');
        }
      } else {
        return DataResult.error(configResult.error ?? '獲取表單配置失敗');
      }
    } catch (e) {
      return DataResult.error('更新字段順序失敗: $e');
    }
  }
  
  // 更新字段配置（可見性和必填狀態）
  Future<DataResult<FormConfiguration>> updateFieldConfig(FormFieldConfig updatedField) async {
    try {
      final configResult = await getFormConfiguration();
      
      if (configResult.isSuccess && configResult.data != null) {
        final currentConfig = configResult.data!;
        
        // 創建更新後的字段列表
        final updatedFields = currentConfig.fields.map((field) {
          if (field.id == updatedField.id) {
            return updatedField;
          }
          return field;
        }).toList();
        
        // 創建更新後的配置
        final updatedConfig = FormConfiguration(fields: updatedFields);
        
        // 保存配置
        final saveResult = await saveFormConfiguration(updatedConfig);
        
        if (saveResult.isSuccess) {
          return DataResult.success(updatedConfig);
        } else {
          return DataResult.error(saveResult.error ?? '保存表單配置失敗');
        }
      } else {
        return DataResult.error(configResult.error ?? '獲取表單配置失敗');
      }
    } catch (e) {
      return DataResult.error('更新字段配置失敗: $e');
    }
  }
} 