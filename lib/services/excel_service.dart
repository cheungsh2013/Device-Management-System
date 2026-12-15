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
import 'package:uuid/uuid.dart';

class ExcelService {
  /// 導出設備數據到 Excel
  static Future<Result<File>> exportDevicesToExcel(List<Device> devices) async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];

      // 添加表頭
      sheet.appendRow([
        TextCellValue('設備名稱'),
        TextCellValue('設備型號'),
        TextCellValue('序列號'),
        TextCellValue('設備類型'),
        TextCellValue('狀態'),
      ]);

      // 設置列寬
      sheet.setColumnWidth(0, 20); // 設備名稱
      sheet.setColumnWidth(1, 15); // 設備型號
      sheet.setColumnWidth(2, 20); // 序列號
      sheet.setColumnWidth(3, 12); // 設備類型
      sheet.setColumnWidth(4, 15); // 狀態

      // 添加數據
      for (var device in devices) {
        sheet.appendRow([
        TextCellValue(device.name),
        TextCellValue(device.deviceModel),
        TextCellValue(device.serialNumber),
        TextCellValue(_getTypeLabel(device.type)),
        TextCellValue(_getStatusLabel(device.status)),
      ]);
      }

      // 保存文件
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
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );
      
      if (result == null || result.files.isEmpty) {
        print('用戶未選擇文件或選擇操作被取消');
        return Result.error('未選擇文件或操作被取消');
      }
      
      String? filePath = result.files.single.path;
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
      // 檢查平台是否為移動設備
      if (Platform.isAndroid || Platform.isIOS) {
        print('檢測到移動平台：${Platform.operatingSystem}');
        
        // 檢查並請求存儲權限
        bool hasPermission = false;
        
        // 檢查權限狀態
        if (Platform.isAndroid) {
          print('檢查Android存儲權限...');
          
          // 對於Android 13+，需要檢查媒體權限
          bool isAndroid13Plus = await _isAndroid13OrAbove();
          print('是否為Android 13+: $isAndroid13Plus');
          
          if (isAndroid13Plus) {
            print('檢查Android 13+媒體權限...');
            var photosStatus = await Permission.photos.status;
            print('照片權限狀態: $photosStatus');
            
            if (!photosStatus.isGranted) {
              print('請求照片權限...');
              photosStatus = await Permission.photos.request();
              print('照片權限請求結果: $photosStatus');
            }
            
            hasPermission = photosStatus.isGranted;
          } else {
            // 對於較舊的Android版本，檢查存儲權限
            print('檢查存儲權限...');
            var storageStatus = await Permission.storage.status;
            print('存儲權限狀態: $storageStatus');
            
            if (!storageStatus.isGranted) {
              print('請求存儲權限...');
              storageStatus = await Permission.storage.request();
              print('存儲權限請求結果: $storageStatus');
            }
            
            // 對於Android 10+，可能需要管理外部存儲權限
            if (!storageStatus.isGranted && await _isAndroid10OrAbove()) {
              print('嘗試請求管理外部存儲權限...');
              var externalStorageStatus = await Permission.manageExternalStorage.status;
              print('管理外部存儲權限狀態: $externalStorageStatus');
              
              if (!externalStorageStatus.isGranted) {
                print('請求管理外部存儲權限...');
                externalStorageStatus = await Permission.manageExternalStorage.request();
                print('管理外部存儲權限請求結果: $externalStorageStatus');
              }
              
              hasPermission = externalStorageStatus.isGranted;
            } else {
              hasPermission = storageStatus.isGranted;
            }
          }
        } else if (Platform.isIOS) {
          print('檢查iOS照片權限...');
          var photosStatus = await Permission.photos.status;
          print('照片權限狀態: $photosStatus');
          
          if (!photosStatus.isGranted) {
            print('請求照片權限...');
            photosStatus = await Permission.photos.request();
            print('照片權限請求結果: $photosStatus');
          }
          
          hasPermission = photosStatus.isGranted;
        }
        
        if (!hasPermission) {
          print('權限請求被拒絕');
          return Result.error('需要存儲權限才能導入文件。請在設備設置中手動授予權限。');
        }
        
        print('已獲得必要的權限，繼續導入過程...');
      }
      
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
    var sheetName = sheet.key;
    print('處理工作表: $sheetName');
    
    // 獲取工作表數據
    var table = sheet.value;
    var rows = table.rows;
    
    if (rows.isEmpty) {
      print('工作表 $sheetName 不包含任何行');
      return;
    }
    
    // 檢查表頭
    var headerRow = rows.first;
    List<String> headers = headerRow.map((cell) => cell?.value?.toString().trim().toLowerCase() ?? '').toList();
    print('表頭數據: $headers');
    
    if (headers.length < 3) { // 至少需要名稱、型號和序列號
      print('工作表 $sheetName 表頭列數不足，需要至少3列');
      return;
    }
    
    // 創建列索引映射
    Map<String, int> columnMap = {};
    List<String> knownHeaders = ['名稱', 'name', '設備名稱', 'device name', 
                              '型號', 'model', '設備型號', 'device model',
                              '序列號', 'serial number', 'sn', 'sn碼',
                              '類型', 'type', '設備類型', 'device type',
                              '狀態', 'status', '設備狀態', 'device status'];
    
    for (int i = 0; i < headers.length; i++) {
      String header = headers[i].trim().toLowerCase();
      
      // 名稱列
      if (header.contains('名稱') || header.contains('name')) {
        columnMap['name'] = i;
      }
      // 型號列
      else if (header.contains('型號') || header.contains('model')) {
        columnMap['model'] = i;
      }
      // 序列號
      else if (header.contains('序列號') || header.contains('sn') || header.contains('serial')) {
        columnMap['serial number'] = i;
      }
      // 類型
      else if (header.contains('類型') || header.contains('type')) {
        columnMap['type'] = i;
      }
      // 狀態
      else if (header.contains('狀態') || header.contains('status')) {
        columnMap['status'] = i;
      }
    }
    
    print('列映射: $columnMap');
    
    // 確保至少有名稱和型號列
    if (!columnMap.containsKey('name') || !columnMap.containsKey('model')) {
      print('工作表 $sheetName 缺少必要的名稱或型號列，跳過處理');
      return;
    }
    
    // 處理數據行
    print('開始處理數據行，總行數: ${rows.length}');
    for (int i = 1; i < rows.length; i++) {  // 從第二行開始，跳過表頭
      var row = rows[i];
      
      // 檢查行是否為空
      if (row.isEmpty || row.every((cell) => cell?.value == null || cell?.value.toString().trim() == '')) {
        print('跳過空行 #$i');
        continue;
      }
      
      // 將行數據轉換為字符串列表，便於調試
      List<String> rowData = [];
      for (int j = 0; j < row.length; j++) {
        var cell = row[j];
        rowData.add(cell?.value?.toString() ?? '');
      }
      print('處理行 #$i: $rowData');
      
      try {
        // 提取各個欄位
        String name = '';
        String model = '';
        String serialNumber = '';
        
        // 安全獲取名稱
        int? nameIndex = columnMap['name'];
        if (nameIndex != null && nameIndex < row.length) {
          name = row[nameIndex]?.value?.toString() ?? '';
        }
        
        // 安全獲取型號
        int? modelIndex = columnMap['model'];
        if (modelIndex != null && modelIndex < row.length) {
          model = row[modelIndex]?.value?.toString() ?? '';
        }
        
        // 安全獲取序列號
        int? serialIndex = columnMap['serial number'];
        if (serialIndex != null && serialIndex < row.length) {
          serialNumber = row[serialIndex]?.value?.toString() ?? '';
        }
        
        // 解析設備類型
        DeviceType type = DeviceType.other;
        int? typeIndex = columnMap['type'];
        if (typeIndex != null && typeIndex < row.length) {
          String typeStr = row[typeIndex]?.value?.toString() ?? '';
          type = _parseDeviceType(typeStr);
        }
        
        // 解析設備狀態
        DeviceStatus status = DeviceStatus.active;
        int? statusIndex = columnMap['status'];
        if (statusIndex != null && statusIndex < row.length) {
          String statusStr = row[statusIndex]?.value?.toString() ?? '';
          status = _parseDeviceStatus(statusStr);
        }
        
        // 檢查關鍵字段是否為空
        if (name.trim().isEmpty) {
          print('行 #$i 缺少設備名稱，跳過');
          continue;
        }
        
        if (model.trim().isEmpty) {
          print('行 #$i 缺少設備型號，使用"未知型號"代替');
          model = "未知型號";
        }
        
        // 創建設備對象
        var device = Device(
          id: 'excel_${DateTime.now().millisecondsSinceEpoch}_$i',
          name: name,
          deviceModel: model,
          serialNumber: serialNumber,
          type: type,
          status: status,
          createdAt: DateTime.now(),
          lastUpdated: DateTime.now(),
        );
        
        print('創建設備: ID=${device.id}, 名稱=${device.name}, 型號=${device.deviceModel}, 類型=${device.type.label}, 狀態=${device.status.label}');
        importedDevices.add(device);
      } catch (e, stackTrace) {
        print('處理行 #$i 時發生錯誤: $e');
        print('錯誤堆疊: $stackTrace');
        // 繼續處理下一行
      }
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
  
  /// 解析設備狀態
  static DeviceStatus _parseDeviceStatus(String statusString) {
    String normalizedStatus = statusString.trim().toLowerCase();
    
    if (normalizedStatus.contains('active') || 
        normalizedStatus.contains('in use') || 
        normalizedStatus.contains('working')) {
      return DeviceStatus.active;
    } else if (normalizedStatus.contains('keep by bu') || 
               normalizedStatus.contains('bu storage')) {
      return DeviceStatus.keepByBu;
    } else if (normalizedStatus.contains('collect by it') || 
               normalizedStatus.contains('it recycled')) {
      return DeviceStatus.collectByIt;
    } else if (normalizedStatus.contains('write-off') || 
               normalizedStatus.contains('write off')) {
      return DeviceStatus.writeOff;
    } else if (normalizedStatus.contains('return to warehouse') || 
               normalizedStatus.contains('back to warehouse')) {
      return DeviceStatus.returnToWarehouse;
    }
    
    return DeviceStatus.active;
  }
  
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

      // 添加表頭
      sheet.appendRow([
        TextCellValue('設備名稱'),
        TextCellValue('設備型號'),
        TextCellValue('序列號'),
        TextCellValue('設備類型'),
        TextCellValue('狀態'),
      ]);

      // 設置列寬
      sheet.setColumnWidth(0, 20); // 設備名稱
      sheet.setColumnWidth(1, 15); // 設備型號
      sheet.setColumnWidth(2, 20); // 序列號
      sheet.setColumnWidth(3, 12); // 設備類型
      sheet.setColumnWidth(4, 15); // 狀態

      // 保存文件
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
      
      if (sheet == null) {
        throw Exception('Excel 文件中沒有工作表');
      }

      final List<Device> devices = [];
      for (var row in sheet.rows.skip(1)) { // 跳過標題行
        if (row.isEmpty) continue;
        
        final device = Device(
          id: const Uuid().v4(),
          name: row[0]?.value?.toString() ?? '',
          deviceModel: row[1]?.value?.toString() ?? '',
          serialNumber: row[2]?.value?.toString() ?? '',
          type: _parseDeviceType(row[3]?.value?.toString() ?? ''),
          status: _parseDeviceStatus(row[4]?.value?.toString() ?? ''),
          createdAt: DateTime.now(),
          lastUpdated: DateTime.now(),
        );
        
        devices.add(device);
      }
      
      return devices;
    } catch (e) {
      throw Exception('解析 Excel 文件失敗: $e');
    }
  }
} 