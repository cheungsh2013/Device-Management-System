import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';
import '../models/device.dart';
import '../core/result.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';
import 'device_export.dart';
import 'package:uuid/uuid.dart';

class ExcelService {
  /// 導出設備數據到 Excel
  static Future<Result<File>> exportDevicesToExcel(List<Device> devices) async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(devices, config: config);

      sheet.appendRow(
        columns.map((c) => TextCellValue(c.header)).toList(),
      );
      for (var i = 0; i < columns.length; i++) {
        sheet.setColumnWidth(i, 18);
      }
      for (var device in devices) {
        sheet.appendRow(
          deviceToExportRow(device, columns)
              .map((v) => TextCellValue(v))
              .toList(),
        );
      }

      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/devices_${DateTime.now().millisecondsSinceEpoch}.xlsx');
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        return Result.success(file);
      } else {
        return Result.error('生成 Excel 文件失敗');
      }
    } catch (e) {
      return Result.error('導出 Excel 失敗: $e');
    }
  }

  /// 選擇Excel文件
  static Future<Result<File>> _pickExcelFile() async {
    try {
      print('開始選擇Excel文件...');
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );
      
      if (result.isEmpty) {
        print('用戶未選擇文件或選擇操作被取消');
        return Result.error('未選擇文件或操作被取消');
      }
      
      String? filePath = result.single.path;
      print('選擇的文件路徑: $filePath');
      if (filePath == null) {
        print('無法獲取文件路徑');
        return Result.error('無法獲取文件路徑');
      }
      
      return Result.success(File(filePath));
    } catch (e) {
      print('選擇文件時發生錯誤: $e');
      return Result.error('選擇文件失敗: $e');
    }
  }

  /// 從 Excel 導入設備數據
  static Future<Result<List<Device>>> importDevices() async {
    print('開始Excel匯入操作...');
    
    try {
      // 系統檔案選擇器唔需要任何權限，直接開選檔器
      // 選擇Excel文件
      var fileResult = await _pickExcelFile();
      if (!fileResult.isSuccess) {
        print('選擇文件失敗: ${fileResult.error ?? "未知錯誤"}');
        return Result.error(fileResult.error ?? '選擇文件失敗');
      }
      
      File? excelFile = fileResult.data;
      if (excelFile == null) {
        print('文件路徑無效');
        return Result.error('無法獲取有效文件');
      }
      
      print('開始讀取Excel文件: ${excelFile.path}');
      
      // 讀取Excel文件
      try {
        var bytes = await excelFile.readAsBytes();
        print('文件大小: ${bytes.length} 字節');
        
        var excel = Excel.decodeBytes(bytes);
        print('Excel文件解碼成功，工作表數量: ${excel.tables.keys.length}');
        
        if (excel.tables.isEmpty) {
          print('Excel文件不包含任何工作表');
          return Result.error('Excel文件無效：未找到工作表');
        }
        
        List<Device> importedDevices = [];
        
        // 解析每個工作表
        for (var sheet in excel.tables.entries) {
          await _processWorksheet(sheet, importedDevices);
        }
        
        print('Excel導入完成，總共導入 ${importedDevices.length} 個設備');
        return Result.success(importedDevices);
      } catch (e) {
        print('讀取Excel文件時發生錯誤: $e');
        return Result.error('無法讀取Excel文件: $e');
      }
    } catch (e, stackTrace) {
      print('Excel導入過程中發生異常: $e');
      print('錯誤堆疊: $stackTrace');
      return Result.error('Excel 導入過程中發生異常: $e');
    }
  }
  
  /// 處理工作表
  static Future<void> _processWorksheet(MapEntry<String, Sheet> sheet, List<Device> importedDevices) async {
    final rows = sheet.value.rows;
    if (rows.isEmpty) return;
    final headers = rows.first
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    if (!headers.any((h) => h.contains('名稱') || h.toLowerCase() == 'name')) {
      print('工作表 ${sheet.key} 缺少設備名稱列，跳過');
      return;
    }
    final config = await loadFormConfigurationForExport();
    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((cell) =>
          cell?.value == null || cell!.value.toString().trim().isEmpty)) {
        continue;
      }
      final map = <String, String>{};
      for (int j = 0; j < headers.length && j < row.length; j++) {
        if (headers[j].isEmpty) continue;
        map[headers[j]] = row[j]?.value?.toString() ?? '';
      }
      final device = deviceFromImportRow(
        map,
        config: config,
        id: const Uuid().v4(),
      );
      if (device != null) importedDevices.add(device);
    }
  }

  /// 生成唯一ID
  static String generateUniqueId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = Random().nextInt(10000);
    return 'dev_${timestamp}_$random';
  }

  /// 解析設備類型
  static DeviceType _parseDeviceType(String typeString) {
    String normalizedType = typeString.trim().toLowerCase();
    
    // 更精確的英文類型匹配
    if (normalizedType.contains('computer') || 
        normalizedType.contains('pc') || 
        normalizedType.contains('laptop') || 
        normalizedType.contains('desktop') || 
        normalizedType.contains('workstation')) {
      return DeviceType.computer;
    } else if (normalizedType.contains('printer') || 
               normalizedType.contains('scanner') || 
               normalizedType.contains('copier')) {
      return DeviceType.printer;
    } else if (normalizedType.contains('network') || 
               normalizedType.contains('router') || 
               normalizedType.contains('switch') || 
               normalizedType.contains('modem') || 
               normalizedType.contains('hub')) {
      return DeviceType.network;
    } else if (normalizedType.contains('pos') || 
               normalizedType.contains('cash register') || 
               normalizedType.contains('terminal')) {
      return DeviceType.pos;
    } else if (normalizedType.contains('credit') || 
               normalizedType.contains('card') || 
               normalizedType.contains('payment')) {
      return DeviceType.creditCard;
    } else if (normalizedType.contains('octopus') || 
               normalizedType.contains('oyster')) {
      return DeviceType.octopus;
    }
    
    // 更精確的中文類型匹配
    if (normalizedType.contains('電腦') || 
        normalizedType.contains('個人電腦') || 
        normalizedType.contains('筆記本') || 
        normalizedType.contains('桌上型電腦') || 
        normalizedType.contains('工作站')) {
      return DeviceType.computer;
    } else if (normalizedType.contains('打印機') || 
               normalizedType.contains('印表機') || 
               normalizedType.contains('掃描儀') || 
               normalizedType.contains('複印機')) {
      return DeviceType.printer;
    } else if (normalizedType.contains('網絡') || 
               normalizedType.contains('網路') || 
               normalizedType.contains('路由器') || 
               normalizedType.contains('交換機') || 
               normalizedType.contains('調制解調器')) {
      return DeviceType.network;
    } else if (normalizedType.contains('收銀機') || 
               normalizedType.contains('銷售點') || 
               normalizedType.contains('終端')) {
      return DeviceType.pos;
    } else if (normalizedType.contains('信用咭機') || 
               normalizedType.contains('信用卡機') || 
               normalizedType.contains('支付終端')) {
      return DeviceType.creditCard;
    } else if (normalizedType.contains('八達通') || 
               normalizedType.contains('交通卡')) {
      return DeviceType.octopus;
    }
    
    // 默認為其他類型
    return DeviceType.other;
  }
  
  /// 解析設備狀態（認得匯出寫嘅中文，同時兼容英文）
  static DeviceStatus _parseDeviceStatus(String statusString) =>
      parseDeviceStatus(statusString);

  /// 檢查是否為Android 13或更高版本
  static Future<bool> _isAndroid13OrAbove() async {
    if (Platform.isAndroid) {
      var androidInfo = await DeviceInfoPlugin().androidInfo;
      return androidInfo.version.sdkInt >= 33; // Android 13是API 33
    }
    return false;
  }

  /// 檢查是否為Android 10或更高版本
  static Future<bool> _isAndroid10OrAbove() async {
    if (Platform.isAndroid) {
      var androidInfo = await DeviceInfoPlugin().androidInfo;
      return androidInfo.version.sdkInt >= 29; // Android 10是API 29
    }
    return false;
  }

  /// 獲取 Excel 模板
  static Future<Result<File>> exportExcelTemplate() async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(const [], config: config);
      sheet.appendRow(columns.map((c) => TextCellValue(c.header)).toList());
      for (var i = 0; i < columns.length; i++) {
        sheet.setColumnWidth(i, 18);
      }
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/device_template.xlsx');
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        return Result.success(file);
      } else {
        return Result.error('生成 Excel 模板失敗');
      }
    } catch (e) {
      return Result.error('導出 Excel 模板失敗: $e');
    }
  }

  static String _getTypeLabel(DeviceType type) {
    switch (type) {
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

  static String _getStatusLabel(DeviceStatus status) {
    switch (status) {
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

  static Future<List<Device>> importDevicesFromExcel(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final excel = Excel.decodeBytes(bytes);
      final sheet = excel.tables[excel.tables.keys.first];
      if (sheet == null || sheet.rows.isEmpty) {
        throw Exception('Excel 文件中沒有工作表');
      }
      final headers = sheet.rows.first
          .map((cell) => cell?.value?.toString().trim() ?? '')
          .toList();
      final config = await loadFormConfigurationForExport();
      final devices = <Device>[];
      for (final row in sheet.rows.skip(1)) {
        if (row.every((cell) =>
            cell?.value == null || cell!.value.toString().trim().isEmpty)) {
          continue;
        }
        final map = <String, String>{};
        for (int j = 0; j < headers.length && j < row.length; j++) {
          if (headers[j].isEmpty) continue;
          map[headers[j]] = row[j]?.value?.toString() ?? '';
        }
        final device = deviceFromImportRow(
          map,
          config: config,
          id: const Uuid().v4(),
        );
        if (device != null) devices.add(device);
      }
      return devices;
    } catch (e) {
      throw Exception('解析 Excel 文件失敗: $e');
    }
  }
}
