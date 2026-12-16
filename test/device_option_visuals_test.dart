import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/widgets/device_option_visuals.dart';

void main() {
  test('known type/status options have distinct icons and colors', () {
    expect(deviceTypeVisual('電腦').icon, Icons.computer);
    expect(deviceTypeVisual('八達通機').icon, Icons.all_inclusive);
    expect(deviceStatusVisual('使用中').icon, Icons.check_circle);
    expect(deviceStatusVisual('Write-Off').color, Colors.red);
    expect(deviceTypeVisual('打印機').color, Colors.orange);
    expect(cardTypeVisual('打印機').color, Colors.purple);
  });

  test('custom options fall back to default icon/color', () {
    expect(deviceTypeVisual('自訂類型').icon, Icons.devices_other);
    expect(deviceStatusVisual('自訂狀態').icon, Icons.label_outline);
    expect(optionVisual('customField', 'x').icon, Icons.list_alt);
  });

  testWidgets('dropdown items, selected value and status chip show icons',
      (tester) async {
    const options = ['電腦', '自訂類型'];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          DropdownButtonFormField<String>(
            value: '電腦',
            isExpanded: true,
            items: deviceOptionItems('deviceType', options),
            selectedItemBuilder: (context) =>
                deviceOptionSelectedItems(context, 'deviceType', options),
            onChanged: (_) {},
          ),
          const DeviceStatusChip(label: '維修中'),
        ]),
      ),
    ));
    // 已選值有圖示
    expect(find.byIcon(Icons.computer), findsOneWidget);
    expect(find.byIcon(Icons.build), findsOneWidget);
    // 開選單，全部選項都有圖示（自訂用預設）
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.computer), findsWidgets);
    expect(find.byIcon(Icons.devices_other), findsOneWidget);
    expect(find.text('自訂類型'), findsOneWidget);
  });
}
