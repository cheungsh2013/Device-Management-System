import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:device_management_new/main.dart';

void main() {
  testWidgets('App builds with title', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, '設備管理系統');
  });
}
