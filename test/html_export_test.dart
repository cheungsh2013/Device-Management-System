import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:hive/hive.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/services/html_report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File photoFile;

  setUpAll(() async {
    final hiveDir = await Directory.systemTemp.createTemp('html_export_hive');
    Hive.init(hiveDir.path);
    if (!Hive.isAdapterRegistered(16)) {
      Hive.registerAdapter(FormFieldConfigAdapter());
    }
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter(FormConfigurationAdapter());
    }
    if (!Hive.isAdapterRegistered(15)) {
      Hive.registerAdapter(FormFieldTypeAdapter());
    }
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('html_export_test');
    photoFile = File('${tempDir.path}/device_123.jpg');
    // 1x1 JPEG-ish bytes：內容唔重要，驗證 base64 嵌入同唔出路徑
    await photoFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
    await tempDir.delete(recursive: true);
  });

  Device makeDevice(String? photoPath) => Device(
        id: '1',
        name: '信用咭機',
        deviceModel: 'M1',
        serialNumber: 'SN1',
        type: DeviceType.creditCard,
        status: DeviceStatus.active,
        photoPath: photoPath,
      );

  test('HTML 匯出照片欄嵌入圖片，唔出檔案路徑（表格+卡片）', () async {
    final path = await HtmlReportService.exportDevicesToHtml(
      [makeDevice(photoFile.path)],
      fileName: 'test_report',
    );
    final html = await File(path).readAsString();
    final expectedUri =
        'data:image/jpeg;base64,${base64Encode([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])}';

    expect(html, contains(expectedUri));
    expect(html, contains('class="table-photo"'));
    // 卡片視圖只留頂部大圖，唔再重複「照片」縮圖行
    expect(html, isNot(contains('card-photo-thumb')));
    expect(html, contains('class="card-image"'));
    // 同一張相只出現兩次：表格縮圖 + 卡片大圖
    expect(expectedUri.allMatches(html).length, 2);
    // 長路徑唔可以出現喺匯出檔入面
    expect(html, isNot(contains(photoFile.path)));
    expect(html, isNot(contains('/data/user/0/')));
  });

  test('冇相/檔案唔見咗：照片欄留空，唔出路徑唔出爛圖', () async {
    final path = await HtmlReportService.exportDevicesToHtml(
      [makeDevice('${tempDir.path}/missing.jpg'), makeDevice(null)],
      fileName: 'test_report_empty',
    );
    final html = await File(path).readAsString();

    expect(html, isNot(contains('missing.jpg')));
    expect(html, isNot(contains('data:image')));
    expect(html, contains('<td></td>'));
  });

  test('photoDataUriForPath：空/唔存在回 null，png 用啱 mime', () async {
    expect(HtmlReportService.photoDataUriForPath(null), isNull);
    expect(HtmlReportService.photoDataUriForPath(''), isNull);
    expect(
        HtmlReportService.photoDataUriForPath('${tempDir.path}/nope.jpg'),
        isNull);

    final png = File('${tempDir.path}/a.png');
    await png.writeAsBytes([137, 80, 78, 71]);
    expect(HtmlReportService.photoDataUriForPath(png.path),
        startsWith('data:image/png;base64,'));
  });
}
