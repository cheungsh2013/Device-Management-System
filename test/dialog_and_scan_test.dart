import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/services/scan_history_service.dart';
import 'package:device_management_new/widgets/text_input_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 回歸：之前 dialog controller 喺 showDialog 完成後即 dispose，
  // 退場動畫未完就釋放，改名/改文字彈 '_dependents.isEmpty' 紅畫面。
  testWidgets('改名 dialog 確定後唔彈紅畫面，回傳新名', (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async {
            result = await showTextInputDialog(
              context,
              title: '改 Project 名',
              label: 'Project 名稱（舖頭名）',
              initial: '舊名',
            );
          },
          child: const Text('open'),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新舖頭名');
    await tester.tap(find.text('確定'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result, '新舖頭名');
  });

  testWidgets('改名 dialog 取消都唔彈紅畫面', (tester) async {
    String? result = '未取消';
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async {
            result = await showTextInputDialog(
              context,
              title: '改 Project 名',
              label: 'Project 名稱（舖頭名）',
              initial: '舊名',
            );
          },
          child: const Text('open'),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result, isNull);
  });

  group('掃描歷史', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('scan_history_test');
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

    test('只保留最近 20 次，最新喺最前，可刪可清', () async {
      final service = ScanHistoryService();
      for (var i = 1; i <= 25; i++) {
        await service.add('code-$i');
      }
      var history = await service.load();
      expect(history.length, 20);
      expect(history.first.content, 'code-25');
      expect(history.last.content, 'code-6');

      history = await service.removeAt(0);
      expect(history.length, 19);
      expect(history.first.content, 'code-24');

      await service.clear();
      expect(await service.load(), isEmpty);
    });
  });
}
