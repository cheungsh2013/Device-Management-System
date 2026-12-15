import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../models/module.dart';
import '../models/device.dart';

class SlotEditor extends StatefulWidget {
  final List<DeviceSlot> slots;
  final LayoutType layoutType;
  final int rows;
  final int columns;
  final Function(List<DeviceSlot>) onSlotsChanged;

  const SlotEditor({
    super.key,
    required this.slots,
    required this.layoutType,
    required this.rows,
    required this.columns,
    required this.onSlotsChanged,
  });

  @override
  State<SlotEditor> createState() => _SlotEditorState();
}

class _SlotEditorState extends State<SlotEditor> {
  late List<DeviceSlot> _slots;
  int? _selectedSlotIndex;

  @override
  void initState() {
    super.initState();
    _slots = List.from(widget.slots);
  }

  @override
  void didUpdateWidget(SlotEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.layoutType != oldWidget.layoutType ||
        widget.rows != oldWidget.rows ||
        widget.columns != oldWidget.columns) {
      _updateSlotsForLayout();
    }
  }

  void _updateSlotsForLayout() {
    // 如果沒有槽位，則自動生成預設槽位
    if (_slots.isEmpty) {
      for (int row = 0; row < widget.rows; row++) {
        for (int col = 0; col < widget.columns; col++) {
          _slots.add(DeviceSlot(
            id: Uuid().v4(),
            name: '槽位 ${row * widget.columns + col + 1}',
            row: row,
            column: col,
            rowSpan: 1,
            columnSpan: 1,
          ));
        }
      }
      widget.onSlotsChanged(_slots);
      return;
    }

    // 如果佈局發生變化，可能需要調整槽位
    if (widget.layoutType == LayoutType.grid) {
      // 調整現有的槽位，確保它們在網格範圍內
      for (var i = 0; i < _slots.length; i++) {
        final slot = _slots[i];
        if (slot.row == null || slot.column == null || slot.row! >= widget.rows || slot.column! >= widget.columns) {
          // 超出範圍的槽位需要移動
          final updatedSlot = slot.copyWith(
            row: i % widget.rows,
            column: i ~/ widget.rows % widget.columns,
          );
          _slots[i] = updatedSlot;
        }
      }
    } else if (widget.layoutType == LayoutType.list) {
      // 轉換為列表佈局
      for (var i = 0; i < _slots.length; i++) {
        final slot = _slots[i];
        final updatedSlot = slot.copyWith(
          row: i,
          column: 0,
        );
        _slots[i] = updatedSlot;
      }
    }
    
    widget.onSlotsChanged(_slots);
  }

  void _addSlot() {
    final newSlot = DeviceSlot(
      id: Uuid().v4(),
      name: '新槽位 ${_slots.length + 1}',
      row: widget.layoutType == LayoutType.grid 
          ? _slots.length % widget.rows
          : _slots.length,
      column: widget.layoutType == LayoutType.grid 
          ? _slots.length ~/ widget.rows % widget.columns
          : 0,
      rowSpan: 1,
      columnSpan: 1,
    );
    
    setState(() {
      _slots.add(newSlot);
      _selectedSlotIndex = _slots.length - 1;
    });
    
    widget.onSlotsChanged(_slots);
  }

  void _removeSlot(int index) {
    setState(() {
      _slots.removeAt(index);
      if (_selectedSlotIndex == index) {
        _selectedSlotIndex = null;
      } else if (_selectedSlotIndex != null && _selectedSlotIndex! > index) {
        _selectedSlotIndex = _selectedSlotIndex! - 1;
      }
    });
    
    widget.onSlotsChanged(_slots);
  }

  void _updateSlot(int index, DeviceSlot updatedSlot) {
    setState(() {
      _slots[index] = updatedSlot;
    });
    
    widget.onSlotsChanged(_slots);
  }

  @override
  Widget build(BuildContext context) {
    try {
      // 確保有槽位
      if (_slots.isEmpty) {
        print("SlotEditor: 槽位為空，嘗試生成預設槽位");
        for (int row = 0; row < widget.rows; row++) {
          for (int col = 0; col < widget.columns; col++) {
            _slots.add(DeviceSlot(
              id: Uuid().v4(),
              name: '槽位 ${row * widget.columns + col + 1}',
              row: row,
              column: col,
              rowSpan: 1,
              columnSpan: 1,
            ));
          }
        }
        widget.onSlotsChanged(_slots);
      }
      
      return Container(
        width: double.infinity, // 指定寬度為父容器的寬度
        constraints: const BoxConstraints(), // 防止無限約束
        child: Card(
          elevation: 0,
          color: Colors.grey[100],
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('槽位列表:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ElevatedButton.icon(
                      onPressed: _addSlot,
                      icon: const Icon(Icons.add),
                      label: const Text('添加槽位'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[100],
                        foregroundColor: Colors.green[800],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: _buildSlotList(),
                ),
                const SizedBox(height: 16),
                if (_selectedSlotIndex != null) 
                  _buildSlotEditor(_selectedSlotIndex!),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      print('SlotEditor 構建時出錯: $e');
      // 返回一個簡單的錯誤卡片
      return Card(
        color: Colors.red[50],
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('槽位設置', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('槽位顯示出錯: $e'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _addSlot,
                child: const Text('嘗試添加槽位'),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildSlotList() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
      ),
      height: 200,
      child: _slots.isEmpty
          ? const Center(child: Text('尚未添加槽位'))
          : ListView.builder(
              itemCount: _slots.length,
              itemBuilder: (context, index) {
                final slot = _slots[index];
                return ListTile(
                  title: Text(slot.name),
                  subtitle: Text(_getSlotPositionText(slot)),
                  leading: CircleAvatar(
                    child: Text('${index + 1}'),
                    backgroundColor: Colors.blue[100],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _removeSlot(index),
                  ),
                  selected: _selectedSlotIndex == index,
                  selectedTileColor: Colors.blue[50],
                  onTap: () {
                    setState(() {
                      _selectedSlotIndex = index;
                    });
                  },
                );
              },
            ),
    );
  }

  String _getSlotPositionText(DeviceSlot slot) {
    try {
      if (widget.layoutType == LayoutType.grid) {
        // 防止 row 或 column 為 null
        final row = slot.row ?? 0;
        final column = slot.column ?? 0;
        return '行: ${row + 1}, 列: ${column + 1}';
      } else if (widget.layoutType == LayoutType.list) {
        final row = slot.row ?? 0;
        return '位置: ${row + 1}';
      } else {
        return '自由位置';
      }
    } catch (e) {
      print('獲取槽位位置文字時出錯: $e');
      return '位置未知';
    }
  }

  Widget _buildSlotEditor(int index) {
    final slot = _slots[index];
    final nameController = TextEditingController(text: slot.name);
    final descriptionController = TextEditingController(text: slot.description ?? '');
    
    DeviceType? selectedDeviceType = slot.deviceType;
    SlotRequirement selectedRequirement = slot.requirement;
    
    return StatefulBuilder(
      builder: (context, setState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('編輯槽位:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextFormField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: '槽位名稱',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                _updateSlot(index, slot.copyWith(name: value));
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: descriptionController,
              decoration: const InputDecoration(
                labelText: '描述 (選填)',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                _updateSlot(index, slot.copyWith(description: value.isEmpty ? null : value));
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<DeviceType?>(
                    value: selectedDeviceType,
                    decoration: const InputDecoration(
                      labelText: '設備類型',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('任意類型'),
                      ),
                      ...DeviceType.values.map((type) {
                        String label;
                        IconData icon;
                        
                        switch (type) {
                          case DeviceType.computer:
                            label = '電腦';
                            icon = Icons.computer;
                            break;
                          case DeviceType.printer:
                            label = '打印機';
                            icon = Icons.print;
                            break;
                          case DeviceType.network:
                            label = '網絡設備';
                            icon = Icons.router;
                            break;
                          case DeviceType.pos:
                            label = '收銀機';
                            icon = Icons.point_of_sale;
                            break;
                          case DeviceType.creditCard:
                            label = '信用咭機';
                            icon = Icons.credit_card;
                            break;
                          case DeviceType.octopus:
                            label = '八達通機';
                            icon = Icons.all_inclusive;
                            break;
                          case DeviceType.other:
                            label = '其他';
                            icon = Icons.devices_other;
                            break;
                        }
                        return DropdownMenuItem(
                          value: type, 
                          child: Row(
                            children: [
                              type == DeviceType.octopus
                                ? Transform.rotate(
                                    angle: -10 * 3.14159 / 180, // -10度
                                    child: Icon(icon, size: 20)
                                  )
                                : Icon(icon, size: 20),
                              const SizedBox(width: 8),
                              Text(label)
                            ],
                          )
                        );
                      }).toList(),
                    ],
                    onChanged: (value) {
                      setState(() {
                        selectedDeviceType = value;
                      });
                      _updateSlot(index, slot.copyWith(deviceType: value));
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<SlotRequirement>(
                    value: selectedRequirement,
                    decoration: const InputDecoration(
                      labelText: '要求',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      ...SlotRequirement.values.map((req) {
                        String label;
                        switch (req) {
                          case SlotRequirement.required:
                            label = '必填';
                            break;
                          case SlotRequirement.optional:
                            label = '選填';
                            break;
                        }
                        return DropdownMenuItem(value: req, child: Text(label));
                      }).toList(),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          selectedRequirement = value;
                        });
                        _updateSlot(index, slot.copyWith(requirement: value));
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (widget.layoutType == LayoutType.grid) _buildGridPositionEditor(index, slot),
          ],
        );
      },
    );
  }

  Widget _buildGridPositionEditor(int index, DeviceSlot slot) {
    final rowController = TextEditingController(text: (slot.row! + 1).toString());
    final columnController = TextEditingController(text: (slot.column! + 1).toString());
    final rowSpanController = TextEditingController(text: (slot.rowSpan ?? 1).toString());
    final columnSpanController = TextEditingController(text: (slot.columnSpan ?? 1).toString());
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('網格位置:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: rowController,
                decoration: const InputDecoration(
                  labelText: '行',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) {
                  final row = int.tryParse(value);
                  if (row != null && row > 0 && row <= widget.rows) {
                    _updateSlot(index, slot.copyWith(row: row - 1));
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                controller: columnController,
                decoration: const InputDecoration(
                  labelText: '列',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) {
                  final column = int.tryParse(value);
                  if (column != null && column > 0 && column <= widget.columns) {
                    _updateSlot(index, slot.copyWith(column: column - 1));
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('跨度:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: rowSpanController,
                decoration: const InputDecoration(
                  labelText: '行跨度',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) {
                  final rowSpan = int.tryParse(value);
                  if (rowSpan != null && rowSpan > 0) {
                    _updateSlot(index, slot.copyWith(rowSpan: rowSpan));
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                controller: columnSpanController,
                decoration: const InputDecoration(
                  labelText: '列跨度',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) {
                  final columnSpan = int.tryParse(value);
                  if (columnSpan != null && columnSpan > 0) {
                    _updateSlot(index, slot.copyWith(columnSpan: columnSpan));
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
} 