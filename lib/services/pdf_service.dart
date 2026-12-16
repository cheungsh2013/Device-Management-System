import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:image/image.dart' as img;
import '../models/device.dart';
import '../core/result.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';
import 'device_export.dart';

class PdfService {
  static pw.Font? _chineseFont;
  
  /// 驗證字體 bytes 係真 TTF，唔係 Git LFS pointer 檔之類嘅垃圾。
  /// LFS pointer 得 132 bytes，pdf 套件解析嗰陣會喺 offset 135
  /// 爆 RangeError (byteOffset) —— 呢個就係之前 PDF 一直失敗嘅根源：
  /// .gitattributes 將 assets/**/*.ttf 交俾 LFS，CI checkout 冇拉
  /// LFS，APK 入面嘅字體只係 pointer 文字檔。
  static bool isValidFontBytes(Uint8List bytes) {
    if (bytes.length < 100000) return false;
    // TTF magic: 0x00010000 / 'true' / 'OTTO' / 'ttcf'
    final magic = ByteData.sublistView(bytes).getUint32(0);
    return magic == 0x00010000 ||
        magic == 0x74727565 || // true
        magic == 0x4F54544F || // OTTO
        magic == 0x74746366; // ttcf
  }

  /// 安全載入中文字體：任何問題（檔案唔見、LFS pointer、損壞）
  /// 都回 null 用預設字體，永不 throw 拖冧成份 PDF。
  static Future<pw.Font?> loadChineseFont() async {
    if (_chineseFont != null) return _chineseFont;
    try {
      final fontData =
          await rootBundle.load('assets/fonts/NotoSansTC-Regular.ttf');
      // 複製做 offset 0 嘅 bytes，唔好俾 ByteData view offset 影響解析
      final bytes = Uint8List.fromList(fontData.buffer
          .asUint8List(fontData.offsetInBytes, fontData.lengthInBytes));
      if (!isValidFontBytes(bytes)) {
        print('中文字體無效（${bytes.length} bytes，可能係 LFS pointer），用預設字體');
        return null;
      }
      _chineseFont = pw.Font.ttf(ByteData.view(bytes.buffer));
      return _chineseFont;
    } catch (e) {
      print('載入中文字體失敗，用預設字體: $e');
      return null;
    }
  }

  // 初始化中文字體資源
  static Future<void> initChineseFontResource() async {
    await loadChineseFont();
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

  static Future<String> exportDevicesToPdf(List<Device> devices) async {
    try {
      final pdf = pw.Document();
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(devices, config: config);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          build: (pw.Context context) => [
            pw.Header(
              level: 0,
              child: pw.Text('設備清單',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text('生成時間: ${DateTime.now().toString()}',
              style: pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 20),
            pw.Table.fromTextArray(
              context: context,
              border: null,
              headers: columns.map((c) => c.header).toList(),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellStyle: pw.TextStyle(fontSize: 10),
              data: devices
                  .map((device) => deviceToExportRow(device, columns))
                  .toList(),
            ),
          ],
        ),
      );

      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/device_report.pdf');
      await file.writeAsBytes(await pdf.save());

      return file.path;
    } catch (e) {
      throw Exception('生成 PDF 報告失敗: $e');
    }
  }

  static pw.Widget _buildHeaderCell(String text, pw.Font? font, bool isHeader) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          color: isHeader ? PdfColors.white : PdfColors.black,  // 表頭使用白色文字
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _buildContentCell(String text, pw.Font? font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontSize: 12,
        ),
      ),
    );
  }

  static List<pw.Widget> _buildCoverPage(int deviceCount) {
    return [
      pw.Center(
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Text(
              '設備清單',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              '生成日期：${DateFormat('yyyy年MM月dd日').format(DateTime.now())}',
              style: const pw.TextStyle(
                fontSize: 16,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              '總設備數：$deviceCount',
              style: const pw.TextStyle(
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 50),
    ];
  }
  
  static List<pw.Widget> _buildTableOfContents(List<Device> devices) {
    return [
      pw.Header(
        level: 0,
        child: pw.Text(
          '目錄',
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ),
      pw.SizedBox(height: 20),
      ...devices.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final device = entry.value;
        return pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(
            '$index. ${device.name} (${device.deviceModel})',
            style: const pw.TextStyle(
              fontSize: 14,
            ),
          ),
        );
      }).toList(),
      pw.SizedBox(height: 20),
    ];
  }
  
  static pw.Widget _buildDevicePage(Device device) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(30),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // 頁眉：設備名稱和狀態
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '設備詳情',
                    style: const pw.TextStyle(
                  fontSize: 14,
                      color: PdfColors.grey700,
                ),
              ),
              _buildStatusBadge(device.status),
            ],
          ),

          pw.SizedBox(height: 8),
          
          // 設備名稱
          pw.Text(
            device.name,
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 20),

          // 設備圖片
          pw.Container(
            height: 400,
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
                border: pw.Border.all(color: PdfColors.grey300),
              ),
              child: pw.ClipRRect(
              horizontalRadius: 12,
              verticalRadius: 12,
                child: _buildDeviceImage(device),
            ),
          ),

          pw.SizedBox(height: 20),

          // 設備信息卡片
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
            ),
            child: pw.Column(
              children: [
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: _buildDetailItem('設備名稱', device.name),
                    ),
                    pw.SizedBox(width: 16),
                    pw.Expanded(
                      child: _buildDetailItem('型號', device.deviceModel),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: _buildDetailItem('SN碼', device.serialNumber),
                    ),
                    pw.SizedBox(width: 16),
                    pw.Expanded(
                      child: _buildDetailItem('設備類型', _getDeviceTypeLabel(device.type)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 頁腳
          pw.Expanded(
            child: pw.Align(
              alignment: pw.Alignment.bottomLeft,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Device Management System',
                  style: const pw.TextStyle(
                    color: PdfColors.grey600,
                    fontSize: 10,
                  ),
                ),
                pw.Text(
                  '生成日期: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
                  style: const pw.TextStyle(
                    color: PdfColors.grey600,
                    fontSize: 10,
                  ),
                ),
              ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDeviceImage(Device device) {
    final image = _safeMemoryImage(device.photoPath);
    if (image != null) {
      return pw.Container(
        color: PdfColors.grey100,
        child: pw.Center(
          child: pw.Image(image, fit: pw.BoxFit.contain),
        ),
      );
    }
    return _buildNoImagePlaceholder('無設備圖片');
  }

  static pw.Widget _buildNoImagePlaceholder(String message) {
    return pw.Container(
      color: PdfColors.grey100,
      padding: const pw.EdgeInsets.all(40),
      child: pw.Center(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(20),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              color: PdfColors.grey300,
              width: 2,
              style: pw.BorderStyle.dashed,
            ),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(20)),
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                '無圖片',
                style: pw.TextStyle(
                  fontSize: 28,
                  color: PdfColors.grey,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                message,
                style: const pw.TextStyle(
                  fontSize: 16,
                  color: PdfColors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildDetailItem(String label, String value) {
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
        pw.Text(
              label,
              style: const pw.TextStyle(
            color: PdfColors.grey600,
            fontSize: 12,
          ),
        ),
        pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
    );
  }

  static pw.Widget _buildStatusBadge(DeviceStatus status) {
    final (color, text) = _getStatusInfo(status);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(16)),
        border: pw.Border.all(color: color),
      ),
      child: pw.Text(
        text.replaceAll('狀態: ', ''),
        style: pw.TextStyle(
          color: color,
          fontSize: 12,
        ),
      ),
    );
  }

  static (PdfColor, String) _getStatusInfo(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.active:
        return (PdfColors.green, '使用中');  // 綠色
      case DeviceStatus.keepByBu:
        return (PdfColor.fromHex('#9370DB'), 'Keep By BU');  // 紫色
      case DeviceStatus.collectByIt:
        return (PdfColor.fromHex('#8B4513'), 'Collect By IT');  // 棕色
      case DeviceStatus.writeOff:
        return (PdfColors.red, 'Write-Off');  // 紅色
      case DeviceStatus.returnToWarehouse:
        return (PdfColor.fromHex('#1E90FF'), 'Return to warehouse');  // 藍色
      case DeviceStatus.maintenance:
        return (PdfColor.fromHex('#FFA500'), '維修中');  // 橙色
      case DeviceStatus.inactive:
        return (PdfColors.red, '未使用');  // 紅色
    }
  }

  // 將實例方法轉換為靜態方法
  static String _getDeviceTypeLabel(DeviceType type) {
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
  
  static String _getDeviceStatusLabel(DeviceStatus status) {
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

  static final Map<String, pw.MemoryImage?> _imageCache = {};

  /// 安全載入相片：先用 image 套件完整解碼、縮放、重新編碼 JPEG，
  /// 任何截斷/損壞/怪格式都回 null，唔好俾 pdf 套件喺 save 時
  /// 解析原始 JPEG 爆 RangeError 拖冧成份 PDF。
  static pw.MemoryImage? _safeMemoryImage(String? path) {
    if (path == null || path.isEmpty) return null;
    if (_imageCache.containsKey(path)) return _imageCache[path];
    pw.MemoryImage? result;
    try {
      final file = File(path);
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        if (bytes.isNotEmpty) {
          var decoded = img.decodeImage(bytes);
          if (decoded != null && decoded.width > 0 && decoded.height > 0) {
            const maxSide = 800;
            if (decoded.width > maxSide || decoded.height > maxSide) {
              decoded = img.copyResize(decoded,
                  width: decoded.width >= decoded.height ? maxSide : null,
                  height: decoded.height > decoded.width ? maxSide : null);
            }
            final jpeg = img.encodeJpg(decoded, quality: 80);
            // 驗證重新編碼嘅 JPEG 完整（SOI/EOI + 可以再解碼），
            // 先交俾 pdf 套件，唔好喺 save 時先爆。
            if (jpeg.length > 100 &&
                jpeg[0] == 0xFF &&
                jpeg[1] == 0xD8 &&
                jpeg[jpeg.length - 2] == 0xFF &&
                jpeg[jpeg.length - 1] == 0xD9 &&
                img.decodeJpg(jpeg) != null) {
              result = pw.MemoryImage(jpeg);
            } else {
              print('相片重新編碼驗證失敗，跳過: $path');
            }
          }
        }
      }
    } catch (e) {
      print('相片載入失敗，跳過 $path: $e');
      result = null;
    }
    _imageCache[path] = result;
    return result;
  }

  Future<Result<File>> exportDevices(List<Device> devices,
      {String theme = '設備清單', String? fileName}) async {
    final first = await _exportDevicesOnce(devices,
        theme: theme, fileName: fileName, includePhotos: true);
    if (first.isSuccess) return first;
    // 任何原因失敗（壞相、字體、版面）都重試一次唔加相，
    // 寧願冇相都好過成份 PDF 出唔到。
    print('PDF 生成失敗，重試唔加相: ${first.error}');
    _imageCache.clear();
    return _exportDevicesOnce(devices,
        theme: theme, fileName: fileName, includePhotos: false);
  }

  Future<Result<File>> _exportDevicesOnce(List<Device> devices,
      {required String theme,
      String? fileName,
      required bool includePhotos}) async {
    try {
      final ttf = await loadChineseFont();

      // 創建 PDF 文檔
      final pdf = pw.Document();
      
      // 按狀態排序設備
      final sortedDevices = [...devices]..sort((a, b) {
        // 首先按狀態排序
        final statusOrder = {
          DeviceStatus.active: 0,        // 使用中
          DeviceStatus.keepByBu: 1,       // Keep By BU
          DeviceStatus.collectByIt: 2,     // Collect By IT
          DeviceStatus.writeOff: 3,         // Write-Off
          DeviceStatus.returnToWarehouse: 4, // Return to warehouse
          DeviceStatus.maintenance: 5,      // 維修中
          DeviceStatus.inactive: 6,         // 未使用
        };
        
        final statusCompare = statusOrder[a.status]!.compareTo(statusOrder[b.status]!);
        if (statusCompare != 0) return statusCompare;
        
        // 如果狀態相同，則按名稱排序
        return a.name.compareTo(b.name);
      });
      
      final config = await loadFormConfigurationForExport();
      final columns = buildExportColumns(sortedDevices, config: config);
      if (sortedDevices.isEmpty) {
        pdf.addPage(pw.Page(
          build: (context) => pw.Center(
            child: pw.Text('此 Project 暫無設備',
                style: pw.TextStyle(font: ttf, fontSize: 20)),
          ),
        ));
        final output = await getApplicationDocumentsDirectory();
        final baseName = sanitizeExportFileName(
            fileName ?? '設備清單_${DateTime.now().millisecondsSinceEpoch}');
        final file = File('${output.path}/$baseName.pdf');
        await file.writeAsBytes(await pdf.save());
        return Result.success(file);
      }

      // 添加設備列表頁（MultiPage，設備多都唔會爆頁失敗）
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          build: (context) => [
            pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '設備列表',
                style: pw.TextStyle(
                  font: ttf,
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Table(
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 1,
                ),
                columnWidths: {
                  for (var i = 0; i < columns.length; i++)
                    i: const pw.FlexColumnWidth(1),
                },
                children: [
                  // 表頭
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#0D47A1'),  // 深藍色背景
                    ),
                    children: columns
                        .map((c) => _buildHeaderCell(c.header, ttf, true))
                        .toList(),
                  ),
                  // 設備數據行
                  ...sortedDevices.map((device) {
                    final (statusColor, _) = _getStatusInfo(device.status);
                    return pw.TableRow(
                      children: [
                        for (final column in columns)
                          if (column.key == 'deviceStatus')
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(8),
                              child: pw.Text(
                                _getDeviceStatusLabel(device.status),
                                style: pw.TextStyle(
                                  font: ttf,
                                  color: statusColor,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            )
                          else if (column.key == 'photo')
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(4),
                              child: !includePhotos || _safeMemoryImage(device.photoPath) == null
                                  ? pw.Text('',
                                      style: pw.TextStyle(font: ttf, fontSize: 10))
                                  : pw.Image(
                                      _safeMemoryImage(device.photoPath)!,
                                      width: 56,
                                      height: 56,
                                      fit: pw.BoxFit.cover,
                                    ),
                            )
                          else
                            _buildContentCell(
                              deviceColumnValue(device, column),
                              ttf,
                            ),
                      ],
                    );
                  }).toList(),
                ],
              ),
            ],
            ),
          ],
        ),
      );

      // 為每個設備創建詳情頁（使用已排序的設備列表）
      for (final device in sortedDevices) {  // 使用 sortedDevices 而不是 devices
        pdf.addPage(
          pw.MultiPage(
            build: (context) => [pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // 設備名稱和狀態
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '設備詳情',
                      style: pw.TextStyle(font: ttf, fontSize: 20),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: pw.BoxDecoration(
                        borderRadius: pw.BorderRadius.circular(15),
                        border: pw.Border.all(
                          color: _getStatusInfo(device.status).$1,  // 使用對應的狀態顏色
                          width: 1,
                        ),
                      ),
                      child: pw.Text(
                        _getDeviceStatusLabel(device.status),  // 使用狀態文字
                        style: pw.TextStyle(
                          font: ttf,
                          fontSize: 14,
                          color: _getStatusInfo(device.status).$1,  // 使用對應的狀態顏色
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 20),
                
                // 設備圖片和資料分成上下兩部分
                pw.Column(
                    children: [
                      pw.SizedBox(
                        height: 260,
                        child: pw.Center(
                          child: includePhotos && _safeMemoryImage(device.photoPath) != null
                              ? pw.Image(
                                  _safeMemoryImage(device.photoPath)!,
                                  fit: pw.BoxFit.contain,
                                )
                              : pw.Text('無設備圖片',
                                  style: pw.TextStyle(font: ttf, fontSize: 16)),
                        ),
                      ),
                      
                      pw.Container(
                          padding: const pw.EdgeInsets.all(20),
                          decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex('#F5F5F5'),
                            borderRadius: pw.BorderRadius.circular(10),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              for (final column in columns)
                                _buildInfoRow(
                                  column.header,
                                  column.key == 'photo'
                                      ? (!includePhotos || _safeMemoryImage(device.photoPath) == null
                                          ? '無'
                                          : '見上圖')
                                      : deviceColumnValue(device, column),
                                  ttf,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            )],
          ),
        );
      }

      // 保存 PDF 文件
      final output = await getApplicationDocumentsDirectory();
      final baseName = sanitizeExportFileName(
          fileName ?? '設備清單_${DateTime.now().millisecondsSinceEpoch}');
      final file = File('${output.path}/$baseName.pdf');
      await file.writeAsBytes(await pdf.save());
      
      return Result.success(file);
    } catch (e) {
      return Result.error(e.toString());
    }
  }
  
  pw.Widget _buildInfoRow(String label, String value, pw.Font? ttf) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 80,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: ttf,
                fontSize: 12,
                color: PdfColor.fromHex('#666666'),
              ),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                font: ttf,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
} 