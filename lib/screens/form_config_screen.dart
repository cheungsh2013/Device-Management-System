import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/form_field_config.dart';
import '../services/form_config_service.dart';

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

  /// Core fields are wired to Device properties (name/model/SN/type/status);
  /// they must never be deleted or hidden, or add/edit/export lose them.
  static const Set<String> _coreFieldIds = {
    'name',
    'model',
    'serialNumber',
    'sn',
    'deviceType',
    'type',
    'deviceStatus',
    'status',
  };

  bool _isCoreField(FormFieldConfig field) =>
      _coreFieldIds.contains(field.id) || field.name == '設備名稱';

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
          // Repair configs saved before core fields were protected: a core
          // field that was hidden (or 設備名稱 made optional) comes back.
          final fields = config.fields.map((field) {
            if (!_isCoreField(field)) return field;
            return field.copyWith(
              isVisible: true,
              isRequired: field.id == 'name' ? true : field.isRequired,
            );
          }).toList();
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

    final nameController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('新增字段'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: '字段名稱',
                hintText: '請輸入字段名稱',
              ),
            ),
            const SizedBox(height: 16),
            const Text('選擇字段類型'),
            const SizedBox(height: 8),
            ...availableTypes.map((type) {
              String description;
              IconData icon;

              switch (type) {
                case FormFieldType.text:
                  description = '文本輸入（可輸入任何內容）';
                  icon = Icons.text_fields;
                  break;
                case FormFieldType.photo:
                  description = '拍攝照片（打開相機拍攝）';
                  icon = Icons.camera_alt;
                  break;
                case FormFieldType.scanner:
                  description = '掃描條碼（支持一維碼/二維碼）';
                  icon = Icons.qr_code_scanner;
                  break;
                case FormFieldType.dropdown:
                  description = '下拉選擇（自定義選項列表）';
                  icon = Icons.arrow_drop_down_circle;
                  break;
                default:
                  description = type.toString().split('.').last;
                  icon = Icons.input;
              }

              return ListTile(
                leading: Icon(icon),
                title: Text(description),
                onTap: () {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('請輸入字段名稱')),
                    );
                    return;
                  }

                  Navigator.pop(context);
                  if (type == FormFieldType.dropdown) {
                    _showDropdownOptionsDialog(name);
                  } else {
                    _createNewField(type, name: name);
                  }
                },
              );
            }).toList(),
          ],
        ),
      ),
    );
    nameController.dispose();
  }

  Future<void> _showDropdownOptionsDialog(String fieldName) async {
    final optionsController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('設置 "$fieldName" 的選項'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('每行輸入一個選項'),
            const SizedBox(height: 8),
            TextField(
              controller: optionsController,
              maxLines: 5,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '選項1\n選項2\n選項3',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final options = optionsController.text
                  .split('\n')
                  .where((line) => line.trim().isNotEmpty)
                  .toList();

              if (options.isNotEmpty) {
                Navigator.pop(context);
                _createNewField(
                  FormFieldType.dropdown,
                  name: fieldName,
                  options: options,
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('請至少輸入一個選項')),
                );
              }
            },
            child: const Text('確定'),
          ),
        ],
      ),
    );
    optionsController.dispose();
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
    final isCore = _isCoreField(field);
    // Local dialog state only. The old dialog wrote straight into _fields
    // from a stale captured `field`, so editing the name and toggling
    // 必填 overwrote each other, and the checkbox never rebuilt.
    final nameController = TextEditingController(text: field.name);
    var isRequired = field.isRequired;
    final lockRequired = field.id == 'name';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('編輯字段'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: '字段名稱',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Checkbox(
                    value: isRequired,
                    onChanged: lockRequired
                        ? null
                        : (value) => setDialogState(
                              () => isRequired = value ?? false,
                            ),
                  ),
                  const Text('必填'),
                  if (lockRequired)
                    const Text(
                      '（核心字段，必須必填）',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                ],
              ),
              if (isCore)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '核心字段不能刪除或隱藏',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('請輸入字段名稱')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('確定'),
            ),
          ],
        ),
      ),
    );

    final newName = nameController.text.trim();
    nameController.dispose();
    if (confirmed != true || !mounted || _fields == null) return;

    // Apply name + required in one copyWith on the current field (looked
    // up by id in case the list changed while the dialog was open).
    final currentIndex = _fields!.indexWhere((f) => f.id == field.id);
    if (currentIndex == -1) return;
    setState(() {
      _fields![currentIndex] = _fields![currentIndex].copyWith(
        name: newName,
        isRequired: lockRequired ? true : isRequired,
        isVisible: isCore ? true : _fields![currentIndex].isVisible,
      );
    });
    _autosave();
  }

  void _deleteField(int index) {
    if (_isCoreField(_fields![index])) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('核心字段不能刪除')),
      );
      return;
    }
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
              ? const Center(child: Text('沒有可用的表單字段'))
              : ReorderableListView.builder(
                  itemCount: _fields!.length,
                  onReorder: _reorderField,
                  itemBuilder: (context, index) {
                    final field = _fields![index];
                    final isCore = _isCoreField(field);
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
                              '${field.isVisible ? "顯示" : "隱藏"}'
                              '${isCore ? " • 核心字段" : ""}',
                            ),
                            if (field.type == FormFieldType.dropdown &&
                                field.options != null)
                              Text(
                                '選項: ${field.options!.join(", ")}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: isCore ? true : field.isVisible,
                              // Core fields cannot be hidden.
                              onChanged: isCore
                                  ? null
                                  : (value) {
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
                            if (isCore)
                              const Tooltip(
                                message: '核心字段不能刪除',
                                child: IconButton(
                                  icon: Icon(Icons.lock_outline),
                                  onPressed: null,
                                ),
                              )
                            else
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
