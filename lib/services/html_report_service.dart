import 'dart:io';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../models/device.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';
import '../core/result.dart';
import '../models/custom_field.dart';
import 'device_export.dart';

class HtmlReportService {
  static Future<String> exportDevicesToHtml(List<Device> devices,
      {String? fileName}) async {
    try {
      // 按狀態分組設備
      final Map<DeviceStatus, List<Device>> groupedDevices = {};
      for (var device in devices) {
        groupedDevices.putIfAbsent(device.status, () => []).add(device);
      }

      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(devices, config: config);

      // 生成 HTML 內容
      final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <title>設備清單</title>
  <style>
    body {
      font-family: Arial, sans-serif;
      margin: 20px;
      background-color: #f5f5f5;
    }
    .container {
      max-width: 1200px;
      margin: 0 auto;
    }
    .header {
      text-align: center;
      margin-bottom: 30px;
    }
    .view-toggle {
      text-align: center;
      margin-bottom: 20px;
    }
    .view-toggle button {
      padding: 8px 16px;
      margin: 0 10px;
      border: none;
      border-radius: 4px;
      background-color: #4CAF50;
      color: white;
      cursor: pointer;
    }
    .view-toggle button:hover {
      background-color: #45a049;
    }
    .table-view {
      width: 100%;
      border-collapse: collapse;
      margin-bottom: 30px;
    }
    .table-view th, .table-view td {
      border: 1px solid #ddd;
      padding: 12px;
      text-align: left;
    }
    .table-view th {
      background-color: #f2f2f2;
    }
    .table-view tr:nth-child(even) {
      background-color: #f9f9f9;
    }
    .card-view {
      display: flex;
      flex-wrap: wrap;
      gap: 20px;
      margin-bottom: 30px;
    }
    .card {
      background-color: white;
      border-radius: 8px;
      box-shadow: 0 2px 4px rgba(0,0,0,0.1);
      padding: 20px;
      width: calc(33.333% - 20px);
      min-width: 300px;
    }
    .card-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 15px;
    }
    .card-title {
      font-size: 18px;
      font-weight: bold;
      margin: 0;
    }
    .card-status {
      padding: 4px 8px;
      border-radius: 12px;
      font-size: 12px;
      font-weight: bold;
    }
    .table-photo {
      max-width: 120px;
      max-height: 120px;
      object-fit: cover;
      border-radius: 4px;
      display: block;
    }
    .card-photo-thumb {
      max-width: 120px;
      max-height: 120px;
      object-fit: cover;
      border-radius: 4px;
      display: block;
    }
    .card-image {
      width: 100%;
      height: 200px;
      object-fit: cover;
      border-radius: 8px;
      margin-bottom: 15px;
    }
    .card-content {
      margin-top: 10px;
    }
    .card-row {
      display: flex;
      margin-bottom: 8px;
    }
    .card-label {
      font-weight: bold;
      width: 100px;
      color: #666;
    }
    .card-value {
      flex: 1;
    }
    .status-active { background-color: #e8f5e9; color: #2e7d32; }
    .status-keepByBu { background-color: #e3f2fd; color: #1565c0; }
    .status-collectByIt { background-color: #fff3e0; color: #e65100; }
    .status-writeOff { background-color: #ffebee; color: #c62828; }
    .status-returnToWarehouse { background-color: #f3e5f5; color: #6a1b9a; }
    .status-maintenance { background-color: #fff8e1; color: #f57f17; }
    .status-inactive { background-color: #f5f5f5; color: #616161; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <h1>設備清單</h1>
      <p>生成時間: ${DateTime.now().toString()}</p>
    </div>
    
    <div class="view-toggle">
      <button onclick="showTableView()">表格視圖</button>
      <button onclick="showCardView()">卡片視圖</button>
    </div>

    <div id="tableView" style="display: block;">
      <table class="table-view">
        <thead>
          <tr>
            ${columns.map((c) => '<th>${_escapeHtml(c.header)}</th>').join()}
          </tr>
        </thead>
        <tbody>
          ${_generateTableRows(groupedDevices, columns)}
        </tbody>
      </table>
    </div>

    <div id="cardView" style="display: none;">
      <div class="card-view">
        ${_generateCards(groupedDevices, columns)}
      </div>
    </div>
  </div>

  <script>
    function showTableView() {
      document.getElementById('tableView').style.display = 'block';
      document.getElementById('cardView').style.display = 'none';
    }
    
    function showCardView() {
      document.getElementById('tableView').style.display = 'none';
      document.getElementById('cardView').style.display = 'block';
    }
  </script>
</body>
</html>
''';

      // 保存 HTML 文件
      final directory = await getApplicationDocumentsDirectory();
      final baseName = sanitizeExportFileName(fileName ?? 'device_report');
      final file = File('${directory.path}/$baseName.html');
      await file.writeAsString(htmlContent);
      
      return file.path;
    } catch (e) {
      throw Exception('生成 HTML 報告失敗: $e');
    }
  }

  static String _generateTableRows(Map<DeviceStatus, List<Device>> groupedDevices, List<ExportColumn> columns) {
    final buffer = StringBuffer();
    
    // 按狀態順序遍歷
    for (var status in DeviceStatus.values) {
      final devices = groupedDevices[status] ?? [];
      for (var device in devices) {
        buffer.write('<tr>');
        for (final column in columns) {
          if (column.key == 'photo') {
            // 照片欄直接嵌入圖片，唔出檔案路徑；冇相/檔案唔見咗就留空。
            final uri = photoDataUriForPath(device.photoPath);
            buffer.write(uri == null
                ? '<td></td>'
                : '<td><img src="$uri" class="table-photo" alt="設備圖片"></td>');
            continue;
          }
          final value = _escapeHtml(deviceColumnValue(device, column));
          if (column.key == 'deviceStatus') {
            buffer.write('<td class="status-${status.name}">$value</td>');
          } else {
            buffer.write('<td>$value</td>');
          }
        }
        buffer.write('</tr>');
      }
    }
    
    return buffer.toString();
  }

  static String _generateCards(Map<DeviceStatus, List<Device>> groupedDevices, List<ExportColumn> columns) {
    final buffer = StringBuffer();
    
    // 按狀態順序遍歷
    for (var status in DeviceStatus.values) {
      final devices = groupedDevices[status] ?? [];
      for (var device in devices) {
        // 處理圖片路徑
        String imageHtml = '''
          <div class="card-image" style="background-color: #f5f5f5; display: flex; align-items: center; justify-content: center;">
            <span style="color: #999;">無圖片</span>
          </div>
        ''';
        
        final photoUri = photoDataUriForPath(device.photoPath);
        if (photoUri != null) {
          imageHtml = '''
            <img src="$photoUri" class="card-image" alt="設備圖片">
          ''';
        }

        buffer.write('''
          <div class="card">
            <div class="card-header">
              <h3 class="card-title">${_escapeHtml(device.name)}</h3>
              <span class="card-status status-${status.name}">${_getStatusLabel(status)}</span>
            </div>
            $imageHtml
            <div class="card-content">
              ${columns.map((c) => _cardRow(device, c, photoUri)).join()}
            </div>
          </div>
        ''');
      }
    }
    
    return buffer.toString();
  }

  /// 將照片檔案讀成 base64 data URI 嵌入 HTML，唔出檔案路徑。
  /// 路徑為空、檔案唔存在或讀取失敗時回 null（匯出留空）。
  static String? photoDataUriForPath(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final bytes = file.readAsBytesSync();
      if (bytes.isEmpty) return null;
      final lower = path.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.gif')
              ? 'image/gif'
              : lower.endsWith('.webp')
                  ? 'image/webp'
                  : 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

  static String _cardRow(Device device, ExportColumn column, String? photoUri) {
    final label = _escapeHtml(column.header);
    if (column.key == 'photo') {
      final value = photoUri == null
          ? ''
          : '<img src="$photoUri" class="card-photo-thumb" alt="設備圖片">';
      return '<div class="card-row"><span class="card-label">$label:</span><span class="card-value">$value</span></div>';
    }
    final value = _escapeHtml(deviceColumnValue(device, column));
    return '<div class="card-row"><span class="card-label">$label:</span><span class="card-value">$value</span></div>';
  }

  static String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#039;');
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
} 