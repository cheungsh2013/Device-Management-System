import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/services/pdf_service.dart';
import 'package:device_management_new/services/project_service.dart';
import 'package:device_management_new/services/report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pdf_report_test');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(16)) Hive.registerAdapter(FormFieldConfigAdapter());
    if (!Hive.isAdapterRegistered(6)) Hive.registerAdapter(FormConfigurationAdapter());
    if (!Hive.isAdapterRegistered(15)) Hive.registerAdapter(FormFieldTypeAdapter());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path);
  });

  Device dev(String id, String projectId, {String? photo}) => Device(
      id: id, name: '機$id', deviceModel: 'M', serialNumber: 'SN$id',
      type: DeviceType.other, status: DeviceStatus.active,
      projectId: projectId, photoPath: photo);

  test('PDF 生成成功回非空路徑（有相+壞相都唔失敗）', () async {
    final bad = File('${dir.path}/bad.jpg')..writeAsBytesSync([1, 2, 3]);
    final path = await ReportService.exportDevicesReport(
      devices: [dev('1', 'p1', photo: bad.path), dev('2', 'p1')],
      format: ReportFormat.pdf,
      fileName: '測試Project',
    );
    expect(path, isNotNull);
    final bytes = await File(path!).readAsBytes();
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('截斷 JPEG 唔會令 PDF 爆 RangeError', () async {
    final full = img.encodeJpg(img.Image(width: 64, height: 64));
    for (final len in [10, 50, 132, 135]) {
      final trunc = File('${dir.path}/trunc$len.jpg')
        ..writeAsBytesSync(full.sublist(0, len.clamp(0, full.length)));
      final r = await PdfService()
          .exportDevices([dev('t$len', 'p1', photo: trunc.path)], fileName: 'trunc$len');
      expect(r.isSuccess, isTrue, reason: 'len=$len ${r.error}');
      expect(String.fromCharCodes((await r.data!.readAsBytes()).take(4)), '%PDF');
    }
    // 隨機垃圾 bytes 扮 .jpg
    final junk = File('${dir.path}/junk.jpg')
      ..writeAsBytesSync(List.generate(500, (i) => (i * 37) % 256));
    final r = await PdfService()
        .exportDevices([dev('j', 'p1', photo: junk.path)], fileName: 'junk');
    expect(r.isSuccess, isTrue, reason: '${r.error}');
  });

  test('空 Project PDF 都生成到', () async {
    final r = await PdfService().exportDevices([], fileName: 'empty');
    expect(r.isSuccess, isTrue, reason: '${r.error}');
    expect(await r.data!.length(), greaterThan(0));
  });

  test('Project 篩選只出該 Project 設備', () {
    final all = [dev('1', 'p1'), dev('2', 'p2'), dev('3', 'p1')];
    expect(ProjectService.scopeDevices(all, 'p1').map((d) => d.id), ['1', '3']);
    expect(ProjectService.scopeDevices(all, 'pX'), isEmpty);
  });
}
