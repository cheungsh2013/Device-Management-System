import 'dart:io';
import 'dart:typed_data';

import 'package:device_management_new/services/note_service.dart';
import 'package:device_management_new/widgets/note_drawing_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('drawing renders to PNG bytes', (tester) async {
    final bytes = await tester.runAsync(
      () => renderDrawingPng(
        const [
          DrawingStroke(
            points: [Offset(10, 10), Offset(90, 90)],
            color: Colors.black,
            width: 4,
          ),
          DrawingStroke(
            points: [Offset(50, 50)],
            color: Colors.red,
            width: 8,
          ),
        ],
        const Size(100, 100),
      ),
    );
    expect(bytes, isNotNull);
    // PNG magic number.
    expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });

  test('drawing PNG is written into note image storage', () async {
    final dir = await Directory.systemTemp.createTemp('note_drawing_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = await NoteService.writeImageBytes(
      Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]),
      Directory('${dir.path}/note_images'),
    );
    expect(file.path, contains('/note_images/drawing_'));
    expect(file.path, endsWith('.png'));
    expect(await file.readAsBytes(), [0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
  });

  testWidgets('canvas: draw then confirm returns PNG; undo empties',
      (tester) async {
    Uint8List? result;
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<Uint8List>(
                    MaterialPageRoute(
                      builder: (_) => const NoteDrawingPage(),
                    ),
                  );
                  completed = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('手寫畫圖'), findsOneWidget);

    // Confirm with nothing drawn stays on the canvas.
    await tester.tap(find.text('確定'));
    await tester.pump();
    expect(find.text('手寫畫圖'), findsOneWidget);

    // Draw a stroke across the canvas.
    final canvas = find.byType(CustomPaint).first;
    await tester.drag(canvas, const Offset(120, 80));
    await tester.pump();

    // Undo removes it, redo brings it back.
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.redo));
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('確定'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(result, isNotNull);
    expect(result!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
