// 補回缺失的模組模型（slot_editor 引用）
import 'device_type.dart';
export 'device_type.dart';

enum LayoutType { grid, list }

enum SlotRequirement { required, optional }

class DeviceSlot {
  final String id;
  final String name;
  final String? description;
  final int? row;
  final int? column;
  final int? rowSpan;
  final int? columnSpan;
  final DeviceType? deviceType;
  final SlotRequirement requirement;

  const DeviceSlot({
    required this.id,
    required this.name,
    this.description,
    this.row,
    this.column,
    this.rowSpan,
    this.columnSpan,
    this.deviceType,
    this.requirement = SlotRequirement.optional,
  });

  DeviceSlot copyWith({
    String? name,
    String? description,
    int? row,
    int? column,
    int? rowSpan,
    int? columnSpan,
    DeviceType? deviceType,
    SlotRequirement? requirement,
  }) {
    return DeviceSlot(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      row: row ?? this.row,
      column: column ?? this.column,
      rowSpan: rowSpan ?? this.rowSpan,
      columnSpan: columnSpan ?? this.columnSpan,
      deviceType: deviceType ?? this.deviceType,
      requirement: requirement ?? this.requirement,
    );
  }
}
