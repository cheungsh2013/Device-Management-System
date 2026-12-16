import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/form_field_config.dart';
import '../services/dropdown_options.dart';
import '../widgets/device_option_visuals.dart';
import '../services/form_config_service.dart';
import '../widgets/text_input_dialog.dart';

// 當前表單配置
final formConfigProvider = FutureProvider<FormConfiguration>((ref) async {
  final service = ref.watch(formConfigServiceProvider);
  final result = await service.getFormConfiguration();
  return result.when(
    success: (config) => config,
    failure: (msg) => throw Exception(msg),
  );
});

class FormConfigScreen extends ConsumerStatefulWidget {
  const FormConfigScreen({super.key});

  @override
  ConsumerState<FormConfigScreen> createState() => _FormConfigScreenState();
}

class _FormConfigScreenState extends ConsumerState<FormConfigScreen> {
  List<FormFieldConfig>? _fields;
  bool _isLoading = true;

  // 冇核心欄位：全部欄位都可以刪、隱藏、改必填選填，
  // 記錄其他嘢時唔使被迫入咁多資料，表單完全由用戶話事。

  /// Serialises saves: the service closes/reopens the Hive box per save, so
  /// overlapping autosaves would race each other.
  Future<void> _saveChain = Future<void>.value();

  /// Autosave the current fields (called after every change so leaving the
  /// screen without tapping the save icon no longer loses edits).
  void _autosave() {
    if (_fields == null) return;
    final snapshot = List<FormFieldConfig>.from(_fields!);
    _saveChain = _saveChain.then((_) => _persist(snapshot));
  }

  Future<void> _persist(
    List<FormFieldConfig> snapshot, {
    bool notifySuccess = false,
  }) async {
    try {
      final service = ref.read(formConfigServiceProvider);
      final result = await service.saveFormConfiguration(
        FormConfiguration(fields: snapshot),
      );
      if (!mounted) return;
      result.when(
        success: (_) {
          if (notifySuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('保存成功')),
            );
          }
        },
        failure: (message) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('保存失敗: $message')),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失敗: $e')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _loadFormConfig();
  }

  Future<void> _loadFormConfig() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final service = ref.read(formConfigServiceProvider);
      final result = await service.getFormConfiguration();
      if (!mounted) return;

      result.when(
        success: (config) {
          final fields = config.fields;
          setState(() {
            _fields = fields;
            _isLoading = false;
          });
        },
        failure: (message) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('加載失敗: $message')),
          );
          setState(() => _isLoading = false);
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加載失敗: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveFormConfig() async {
    if (_fields == null) return;
    final snapshot = List<FormFieldConfig>.from(_fields!);
    _saveChain =
        _saveChain.then((_) => _persist(snapshot, notifySuccess: true));
    await _saveChain;
  }

  void _reorderField(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final item = _fields!.removeAt(oldIndex);
      _fields!.insert(newIndex, item);

      // 更新順序
      for (var i = 0; i < _fields!.length; i++) {
        _fields![i] = _fields![i].copyWith(order: i);
      }
    });
    _autosave();
  }

  Future<void> _addNewField() async {
    final availableTypes = FormFieldType.values
        .where((type) =>
                type != FormFieldType.status &&
                type != FormFieldType.custom // 移除STATUS和CUSTOM類型
            )
        .toList();
    final result = await showDialog<({String name, FormFieldType type})>(
      context: context,
      builder: (_) => _AddFieldDialog(availableTypes: availableTypes),
    );
    if (result == null || !mounted) return;
    if (result.type == FormFieldType.dropdown) {
      await _showDropdownOptionsDialog(result.name);
    } else {
      _createNewField(result.type, name: result.name);
    }
  }

  Future<void> _showDropdownOptionsDialog(String fieldName) async {
    final text = await showTextInputDialog(
      context,
      title: '設置 "$fieldName" 的選項',
      label: '每行輸入一個選項',
      hint: '選項1\n選項2\n選項3',
      maxLines: 5,
      emptyMessage: '請至少輸入一個選項',
    );
    if (text == null || !mounted) return;
    final options = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (options.isEmpty) return;
    _createNewField(FormFieldType.dropdown, name: fieldName, options: options);
  }

  void _createNewField(FormFieldType type,
      {required String name, List<String>? options}) {
    setState(() {
      final newField = FormFieldConfig(
        id: 'field_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        order: _fields?.length ?? 0,
        isRequired: false,
        isVisible: true,
        type: type,
        options: options,
      );
      _fields = [...?_fields, newField];
    });
    _autosave();
  }

  Future<void> _editField(int index) async {
    final field = _fields![index];
    final result = await showDialog<({String name, bool isRequired, List<String>? options})>(
      context: context,
      builder: (_) => _EditFieldDialog(field: field),
    );
    if (result == null || !mounted || _fields == null) return;
    final newName = result.name;
    final isRequired = result.isRequired;

    // Apply name + required in one copyWith on the current field (looked
    // up by id in case the list changed while the dialog was open).
    final currentIndex = _fields!.indexWhere((f) => f.id == field.id);
    if (currentIndex == -1) return;
    setState(() {
      _fields![currentIndex] = _fields![currentIndex].copyWith(
        name: newName,
        isRequired: isRequired,
      );
    });
    _autosave();
  }

  void _deleteField(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('確認刪除'),
        content: Text('確定要刪除字段 "${_fields![index].name}" 嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _fields!.removeAt(index);
                // 更新順序
                for (var i = 0; i < _fields!.length; i++) {
                  _fields![i] = _fields![i].copyWith(order: i);
                }
              });
              _autosave();
              Navigator.pop(context);
            },
            child: const Text('刪除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('表單設置'),
        actions: [
          if (!_isLoading && _fields != null)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _saveFormConfig,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _fields == null || _fields!.isEmpty
              ? const Center(child: Text('未有表單字段，撳 + 新增'))
              : ReorderableListView.builder(
                  itemCount: _fields!.length,
                  onReorder: _reorderField,
                  itemBuilder: (context, index) {
                    final field = _fields![index];
                    return Card(
                      key: ValueKey(field.id),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.drag_handle),
                        title: Text(field.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${field.type.toString().split('.').last} • '
                              '${field.isRequired ? "必填" : "選填"} • '
                              '${field.isVisible ? "顯示" : "隱藏"}',
                            ),
                            if (isDropdownField(field))
                              Text(
                                '選項: ${effectiveDropdownOptions(field).join(", ")}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: field.isVisible,
                              onChanged: (value) {
                                setState(() {
                                  _fields![index] =
                                      field.copyWith(isVisible: value);
                                });
                                _autosave();
                              },
                              activeColor: CupertinoColors.systemBlue,
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _editField(index),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () => _deleteField(index),
                              color: CupertinoColors.destructiveRed,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addNewField,
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// 新增字段對話框：controller 由自己 State 擁有並釋放，
/// 避免 showDialog 完成後即 dispose 觸發 '_dependents.isEmpty' 紅畫面。
class _AddFieldDialog extends StatefulWidget {
  final List<FormFieldType> availableTypes;
  const _AddFieldDialog({required this.availableTypes});

  @override
  State<_AddFieldDialog> createState() => _AddFieldDialogState();
}

class _AddFieldDialogState extends State<_AddFieldDialog> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  (String, IconData) _describe(FormFieldType type) {
    switch (type) {
      case FormFieldType.text:
        return ('文本輸入（可輸入任何內容）', Icons.text_fields);
      case FormFieldType.photo:
        return ('拍攝照片（打開相機拍攝）', Icons.camera_alt);
      case FormFieldType.scanner:
        return ('掃描條碼（支持一維碼/二維碼）', Icons.qr_code_scanner);
      case FormFieldType.dropdown:
        return ('下拉選擇（自定義選項列表）', Icons.arrow_drop_down_circle);
      default:
        return (type.toString().split('.').last, Icons.input);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新增字段'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '字段名稱',
                hintText: '請輸入字段名稱',
              ),
            ),
            const SizedBox(height: 16),
            const Text('選擇字段類型'),
            const SizedBox(height: 8),
            for (final type in widget.availableTypes)
              ListTile(
                leading: Icon(_describe(type).$2),
                title: Text(_describe(type).$1),
                onTap: () {
                  final name = _nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('請輸入字段名稱')),
                    );
                    return;
                  }
                  Navigator.pop(context, (name: name, type: type));
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// 編輯字段對話框：同上，controller 由自己 State 釋放。
/// 下拉欄位（包括設備類型/設備狀態）顯示現有選項，可新增/改名/刪除。
class _EditFieldDialog extends StatefulWidget {
  final FormFieldConfig field;
  const _EditFieldDialog({required this.field});

  @override
  State<_EditFieldDialog> createState() => _EditFieldDialogState();
}

class _EditFieldDialogState extends State<_EditFieldDialog> {
  late final _nameController = TextEditingController(text: widget.field.name);
  late bool _isRequired = widget.field.isRequired;
  late final List<TextEditingController> _optionControllers = [
    for (final o in effectiveDropdownOptions(widget.field))
      TextEditingController(text: o),
  ];

  bool get _isDropdown => isDropdownField(widget.field);

  @override
  void dispose() {
    _nameController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請輸入字段名稱')),
      );
      return;
    }
    List<String>? options;
    if (_isDropdown) {
      options = [];
      for (final c in _optionControllers) {
        final v = c.text.trim();
        if (v.isNotEmpty && !options.contains(v)) options.add(v);
      }
      if (options.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('請至少保留一個選項')),
        );
        return;
      }
    }
    Navigator.pop(
        context, (name: name, isRequired: _isRequired, options: options));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('編輯字段'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '字段名稱',
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Checkbox(
                  value: _isRequired,
                  onChanged: (value) =>
                      setState(() => _isRequired = value ?? false),
                ),
                const Text('必填'),
              ],
            ),
            if (_isDropdown) ...[
              const SizedBox(height: 16),
              const Text('下拉選項',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              for (var i = 0; i < _optionControllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                  children: [
                    Builder(builder: (context) {
                      final v = optionVisual(
                          widget.field.id, _optionControllers[i].text);
                      return Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          color: v.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(v.icon, color: v.color, size: 20),
                      );
                    }),
                    Expanded(
                      child: TextField(
                        controller: _optionControllers[i],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: '選項 ${i + 1}',
                          border: const OutlineInputBorder(),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: '刪除選項',
                      onPressed: () {
                        final removed = _optionControllers.removeAt(i);
                        setState(() {});
                        WidgetsBinding.instance.addPostFrameCallback(
                            (_) => removed.dispose());
                      },
                    ),
                  ],
                  ),
                ),
              TextButton.icon(
                onPressed: () => setState(
                    () => _optionControllers.add(TextEditingController())),
                icon: const Icon(Icons.add),
                label: const Text('新增選項'),
              ),
            ],
          ],
        ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(onPressed: _confirm, child: const Text('確定')),
      ],
    );
  }
}
