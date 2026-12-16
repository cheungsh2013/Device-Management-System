import 'package:flutter/material.dart';

/// 設備類型/狀態選項嘅圖示同顏色，完全跟返原版
/// (device-mgmt-export) 下拉選單嘅定義，唔係新作。
/// 自訂選項（表單設置改名/新增）用預設圖示同灰色，唔會冇圖。
class DeviceOptionVisual {
  final IconData icon;
  final Color color;
  const DeviceOptionVisual(this.icon, this.color);
}

const _typeVisuals = <String, DeviceOptionVisual>{
  '電腦': DeviceOptionVisual(Icons.computer, Colors.blue),
  '打印機': DeviceOptionVisual(Icons.print, Colors.orange),
  '網絡設備': DeviceOptionVisual(Icons.router, Colors.green),
  '收銀機': DeviceOptionVisual(Icons.point_of_sale, Colors.purple),
  '信用咭機': DeviceOptionVisual(Icons.credit_card, Colors.indigo),
  '八達通機': DeviceOptionVisual(Icons.all_inclusive, Colors.teal),
  '其他': DeviceOptionVisual(Icons.devices_other, Colors.grey),
};

const _statusVisuals = <String, DeviceOptionVisual>{
  '使用中': DeviceOptionVisual(Icons.check_circle, Colors.green),
  'Keep By BU': DeviceOptionVisual(Icons.business, Colors.purple),
  'Collect By IT': DeviceOptionVisual(Icons.computer, Colors.blue),
  'Write-Off': DeviceOptionVisual(Icons.delete_forever, Colors.red),
  'Return to warehouse':
      DeviceOptionVisual(Icons.warehouse, Colors.orange),
  '維修中': DeviceOptionVisual(Icons.build, Colors.amber),
  '未使用': DeviceOptionVisual(Icons.pause_circle, Colors.grey),
};

/// 設備列表卡原版顏色（同下拉有少少唔同，跟返原 device_card.dart）。
const _cardTypeVisuals = <String, DeviceOptionVisual>{
  '電腦': DeviceOptionVisual(Icons.computer, Colors.blue),
  '打印機': DeviceOptionVisual(Icons.print, Colors.purple),
  '網絡設備': DeviceOptionVisual(Icons.router, Colors.teal),
  '收銀機': DeviceOptionVisual(Icons.point_of_sale, Colors.green),
  '信用咭機': DeviceOptionVisual(Icons.credit_card, Colors.indigo),
  '八達通機': DeviceOptionVisual(Icons.all_inclusive, Colors.amber),
  '其他': DeviceOptionVisual(Icons.devices_other, Colors.orange),
};

/// 設備卡狀態 chip 原版底色/文字色。
const _cardStatusColors = <String, (Color, Color)>{
  '使用中': (Color(0xFFE1F5EC), Color(0xFF34C759)),
  'Keep By BU': (Color(0xFFF2E5FF), Color(0xFF6C00F0)),
  'Collect By IT': (Color(0xFFE5FFF0), Color(0xFF00B347)),
  'Write-Off': (Color(0xFFFFE5E5), Color(0xFFFF3333)),
  'Return to warehouse': (Color(0xFFE5F2FF), Color(0xFF007AFF)),
  '維修中': (Color(0xFFFFF9E5), Color(0xFFFF9500)),
  '未使用': (Color(0xFFFFEBEB), Color(0xFFFF3B30)),
};

DeviceOptionVisual cardTypeVisual(String label) =>
    _cardTypeVisuals[label.trim()] ??
    const DeviceOptionVisual(Icons.devices_other, Colors.grey);

DeviceOptionVisual deviceTypeVisual(String label) =>
    _typeVisuals[label.trim()] ??
    const DeviceOptionVisual(Icons.devices_other, Colors.grey);

DeviceOptionVisual deviceStatusVisual(String label) =>
    _statusVisuals[label.trim()] ??
    const DeviceOptionVisual(Icons.label_outline, Colors.grey);

/// fieldId 係 deviceType/deviceStatus 就用對應圖示顏色，
/// 其他自訂下拉用預設圖示。
DeviceOptionVisual optionVisual(String fieldId, String label) {
  if (fieldId == 'deviceType') return deviceTypeVisual(label);
  if (fieldId == 'deviceStatus') return deviceStatusVisual(label);
  return const DeviceOptionVisual(Icons.list_alt, Colors.blueGrey);
}

/// 圖示 + 顏色文字（下拉選單項目同已選值共用）。
class DeviceOptionRow extends StatelessWidget {
  final String fieldId;
  final String label;
  const DeviceOptionRow({super.key, required this.fieldId, required this.label});

  @override
  Widget build(BuildContext context) {
    final v = optionVisual(fieldId, label);
    final icon = Icon(v.icon, color: v.color, size: 20);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: v.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: label.trim() == '八達通機'
              ? Transform.rotate(angle: -10 * 3.14159 / 180, child: icon)
              : icon,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: v.color, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

/// 狀態顏色 chip（設備卡用）：淺色底 + 圖示 + 顏色文字。
class DeviceStatusChip extends StatelessWidget {
  final String label;
  const DeviceStatusChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final v = deviceStatusVisual(label);
    final (bg, fg) = _cardStatusColors[label.trim()] ??
        (Colors.grey.withValues(alpha: 0.12), Colors.grey);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(v.icon, color: fg, size: 14),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: fg,
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<DropdownMenuItem<String>> deviceOptionItems(
        String fieldId, List<String> options) =>
    options
        .map((o) => DropdownMenuItem<String>(
              value: o,
              child: DeviceOptionRow(fieldId: fieldId, label: o),
            ))
        .toList();

/// 已選值顯示同選單項目一樣有圖示顏色。
List<Widget> deviceOptionSelectedItems(
        BuildContext context, String fieldId, List<String> options) =>
    options
        .map((o) => Align(
              alignment: Alignment.centerLeft,
              child: DeviceOptionRow(fieldId: fieldId, label: o),
            ))
        .toList();
