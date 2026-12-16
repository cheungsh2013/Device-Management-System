import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import '../models/device.dart';
import '../models/form_field_config.dart';
import '../core/result.dart';
import 'barcode_scanner_screen.dart';
import 'form_config_screen.dart';
import 'package:uuid/uuid.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../adapters/hive_adapters.dart';
import '../providers/form_config_provider.dart';
import '../services/dropdown_options.dart';
import '../widgets/device_option_visuals.dart';
import '../models/custom_field.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';

class AddDeviceScreen extends ConsumerStatefulWidget {
  final String projectId;

  const AddDeviceScreen({super.key, required this.projectId});

  @override
  ConsumerState<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends ConsumerState<AddDeviceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialNumberController = TextEditingController();

  DeviceType _selectedType = DeviceType.other;
  DeviceStatus _selectedStatus = DeviceStatus.active;
  String _selectedTypeLabel = '其他';
  String _selectedStatusLabel = '使用中';
  bool _isLoading = false;
  File? _photoFile;

  // 表單配置
  List<FormFieldConfig>? _formFields;
  bool _isLoadingFormConfig = false;

  // 添加用於存儲下拉選單值的Map
  final Map<String, String?> _dropdownValues = {};

  // 添加掃描器字段
  final Map<String, TextEditingController> _dynamicControllers = {};

  final List<DeviceStatus> _statusOptions = [
    DeviceStatus.active, // 使用中
    DeviceStatus.keepByBu, // Keep By BU
    DeviceStatus.collectByIt, // Collect By IT
    DeviceStatus.writeOff, // Write-Off
    DeviceStatus.returnToWarehouse, // Return to warehouse
    DeviceStatus.maintenance, // 維修中
    DeviceStatus.inactive, // 未使用
  ];

  String _getStatusLabel(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.active:
        return '使用中';
      case DeviceStatus.keepByBu:
        return 'Keep By BU';
      case DeviceStatus.collectByIt:
        return 'Collect By IT';
      case DeviceStatus.writeOff:
        return 'Write-Off';
      case DeviceStatus.returnToWarehouse:
        return 'Return to warehouse';
      case DeviceStatus.maintenance:
        return '維修中';
      case DeviceStatus.inactive:
        return '未使用';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadFormConfiguration();
  }

  // 加載表單配置
  Future<void> _loadFormConfiguration() async {
    if (!mounted) return;
    setState(() {
      _isLoadingFormConfig = true;
    });

    try {
      final service = ref.read(formConfigServiceProvider);
      final result = await service.getFormConfiguration();

      result.when(
        success: (config) {
          if (!mounted) return;
          if (kDebugMode) {
            print('表單配置加載成功，字段數量: ${config.fields.length}');
            print(
                '表單字段: ${config.fields.map((f) => "${f.id}:${f.name}").join(", ")}');
          }

          setState(() {
            _formFields = config.getVisibleFields();
            _isLoadingFormConfig = false;
          });

          if (kDebugMode) {
            print('可見字段數量: ${_formFields?.length}');
            print(
                '可見字段: ${_formFields?.map((f) => "${f.id}:${f.name}").join(", ")}');
          }
        },
        failure: (message) {
          if (!mounted) return;
          if (kDebugMode) {
            print('加載表單配置失敗: $message，將使用默認配置');
          }
          setState(() {
            _formFields = FormConfiguration.createDefault().getVisibleFields();
            _isLoadingFormConfig = false;
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      if (kDebugMode) {
        print('加載表單配置發生異常: $e，將使用默認配置');
      }
      setState(() {
        _formFields = FormConfiguration.createDefault().getVisibleFields();
        _isLoadingFormConfig = false;
      });
    }
  }

  Future<void> _initializeData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });
    try {
      await registerAdapters();
      await Hive.openBox<Device>('devices');
    } catch (e) {
      if (kDebugMode) {
        print('初始化數據時出錯: $e');
      }
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
        });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _modelController.dispose();
    _serialNumberController.dispose();

    // 釋放動態控制器
    for (final controller in _dynamicControllers.values) {
      controller.dispose();
    }
    _dynamicControllers.clear();

    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => const BarcodeScannerScreen(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _serialNumberController.text = result.trim();
      });
    }
  }

  Future<void> _scanModel() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => const BarcodeScannerScreen(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _modelController.text = result.trim();
      });
    }
  }

  Future<void> _takePhoto() async {
    try {
      final source = await showDialog<ImageSource>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('選擇照片來源'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('拍攝照片'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('從相冊選擇'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );

      if (source == null) return;

      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source);

      if (pickedFile == null) return;

      // 保存照片並更新狀態
      final savedFile = await _savePhoto(pickedFile);
      if (!mounted) return;
      setState(() {
        _photoFile = savedFile;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('拍攝照片時發生錯誤: $e')),
      );
    }
  }

  Future<void> _scanBarcodeFromImage() async {
    try {
      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => const BarcodeScannerScreen(),
        ),
      );

      if (result != null && mounted) {
        setState(() {
          _serialNumberController.text = result;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('掃描條碼時發生錯誤: $e')),
      );
    }
  }

  Future<File> _savePhoto(XFile pickedFile) async {
    // 創建應用程序的文檔目錄
    final appDir = await getApplicationDocumentsDirectory();
    final deviceImagesDir = Directory('${appDir.path}/device_images');
    if (!deviceImagesDir.existsSync()) {
      deviceImagesDir.createSync(recursive: true);
    }

    // 生成唯一的文件名
    final fileName =
        'device_${DateTime.now().millisecondsSinceEpoch}${path.extension(pickedFile.path)}';
    final savedFile = File('${deviceImagesDir.path}/$fileName');

    // 複製照片到應用程序目錄
    await pickedFile.saveTo(savedFile.path);

    return savedFile;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingFormConfig) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('添加設備'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('添加設備'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openFormConfig,
            tooltip: '表單設置',
          ),
        ],
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: _buildFormFields(),
            ),
          ),
          if (_isLoading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // 動態構建表單字段
  List<Widget> _buildFormFields() {
    final List<Widget> fields = [];

    if (_formFields == null) {
      return _buildDefaultFormFields();
    }

    for (final field in _formFields!) {
      // 根據字段ID構建相應的控件
      switch (field.id) {
        case 'name':
          fields.add(_buildNameField(field));
          break;

        case 'model':
          fields.add(_buildModelField(field));
          break;

        case 'serialNumber':
          fields.add(_buildSerialNumberField(field));
          break;

        case 'deviceType':
          fields.add(_buildDeviceTypeField(field));
          break;

        case 'deviceStatus':
          if (kDebugMode) {
            print('找到設備狀態字段，調用_buildDeviceStatusField...');
          }
          fields.add(_buildDeviceStatusField(field));
          break;

        case 'scanner':
          if (kDebugMode) {
            print('找到掃碼器字段，調用_buildScannerField...');
          }
          fields.add(_buildScannerField(field));
          break;

        // 處理下拉選單
        default:
          if (field.type == FormFieldType.dropdown) {
            fields.add(_buildDropdownField(field));
          } else if (field.type == FormFieldType.scanner) {
            fields.add(_buildScannerField(field));
          } else {
            fields.add(_buildGenericField(field));
          }
          break;
      }
    }

    fields.add(const SizedBox(height: 32));
    fields.add(_buildSubmitButton());
    // 添加額外的底部間距，確保不會溢出
    fields.add(const SizedBox(height: 10));

    return fields;
  }

  // 構建默認表單字段
  List<Widget> _buildDefaultFormFields() {
    return [
      _buildPhotoField(FormFieldConfig(id: 'photo', name: '照片', order: 0)),
      _buildNameField(FormFieldConfig(
          id: 'name', name: '設備名稱', order: 1, isRequired: true)),
      _buildModelField(FormFieldConfig(id: 'model', name: '型號', order: 2)),
      _buildSerialNumberField(
          FormFieldConfig(id: 'serialNumber', name: 'SN碼', order: 3)),
      _buildDeviceTypeField(
          FormFieldConfig(id: 'deviceType', name: '設備類型', order: 4)),
      _buildDeviceStatusField(FormFieldConfig(
          id: 'deviceStatus', name: '設備狀態', order: 5, isRequired: true)),
      const SizedBox(height: 32),
      _buildSubmitButton(),
    ];
  }

  // 設備名稱字段
  Widget _buildNameField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _nameController,
        decoration: InputDecoration(
          labelText: field.name,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          // 冇核心欄位：必填與否完全跟表單設置
          if (field.isRequired && (value == null || value.trim().isEmpty)) {
            return '請輸入${field.name}';
          }
          return null;
        },
      ),
    );
  }

  // 型號字段
  Widget _buildModelField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _modelController,
        decoration: InputDecoration(
          labelText: field.name,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _scanModel,
          ),
        ),
        validator: (value) {
          if (field.isRequired && (value == null || value.trim().isEmpty)) {
            return '請輸入${field.name}';
          }
          return null;
        },
      ),
    );
  }

  // SN碼字段
  Widget _buildSerialNumberField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _serialNumberController,
        decoration: InputDecoration(
          labelText: field.name,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _scanBarcode,
          ),
        ),
        validator: (value) {
          if (field.isRequired && (value == null || value.trim().isEmpty)) {
            return '請輸入${field.name}';
          }
          return null;
        },
      ),
    );
  }

  // 設備類型字段

  // 內置下拉（設備類型/狀態）：選項跟表單設置，舊值唔喺選項入面都保留顯示
  Widget _buildBuiltinDropdown(
    FormFieldConfig field, {
    required String current,
    required ValueChanged<String> onChanged,
  }) {
    final options = optionsWithCurrent(effectiveDropdownOptions(field), current);
    return _buildFormField(
      field.name,
      DropdownButtonFormField<String>(
        value: current.isEmpty ? null : current,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
          border: const OutlineInputBorder(),
        ),
        isExpanded: true,
        items: deviceOptionItems(field.id, options),
        selectedItemBuilder: (context) =>
            deviceOptionSelectedItems(context, field.id, options),
        onChanged: (v) {
          if (v != null) setState(() => onChanged(v));
        },
        validator: (v) => field.isRequired && (v == null || v.isEmpty)
            ? '請選擇${field.name}'
            : null,
      ),
    );
  }

  Widget _buildDeviceTypeField(FormFieldConfig field) {
    return _buildBuiltinDropdown(field,
        current: _selectedTypeLabel,
        onChanged: (v) => _selectedTypeLabel = v);
  }

  Widget _buildTypeDropdown() {
    return DropdownButtonFormField<DeviceType>(
      value: _selectedType,
      decoration: const InputDecoration(
        labelText: '設備類型',
        border: OutlineInputBorder(),
      ),
      items: DeviceType.values.map((type) {
        Color typeColor;
        IconData icon;
        String label;

        switch (type) {
          case DeviceType.computer:
            typeColor = Colors.blue;
            icon = Icons.computer;
            label = '電腦';
            break;
          case DeviceType.printer:
            typeColor = Colors.orange;
            icon = Icons.print;
            label = '打印機';
            break;
          case DeviceType.network:
            typeColor = Colors.green;
            icon = Icons.router;
            label = '網絡設備';
            break;
          case DeviceType.pos:
            typeColor = Colors.purple;
            icon = Icons.point_of_sale;
            label = '收銀機';
            break;
          case DeviceType.creditCard:
            typeColor = Colors.indigo;
            icon = Icons.credit_card;
            label = '信用咭機';
            break;
          case DeviceType.octopus:
            typeColor = Colors.teal;
            icon = Icons.all_inclusive;
            label = '八達通機';
            break;
          case DeviceType.other:
            typeColor = Colors.grey;
            icon = Icons.devices_other;
            label = '其他';
            break;
        }

        return DropdownMenuItem<DeviceType>(
          value: type,
          child: Row(
            children: [
              type == DeviceType.octopus
                  ? Transform.rotate(
                      angle: -10 * 3.14159 / 180,
                      child: Icon(icon, color: typeColor, size: 20),
                    )
                  : Icon(icon, color: typeColor, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(color: typeColor),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() {
            _selectedType = value;
          });
        }
      },
      validator: (value) {
        if (value == null) {
          return '請選擇設備類型';
        }
        return null;
      },
    );
  }

  // 設備狀態字段
  Widget _buildDeviceStatusField(FormFieldConfig field) {
    if (kDebugMode) {
      print('構建設備狀態下拉選單...');
    }

    return _buildBuiltinDropdown(field,
        current: _selectedStatusLabel,
        onChanged: (v) => _selectedStatusLabel = v);
  }

  Widget _buildStatusDropdown() {
    return DropdownButtonFormField<DeviceStatus>(
      value: _selectedStatus,
      decoration: const InputDecoration(
        labelText: '設備狀態',
        border: OutlineInputBorder(),
      ),
      items: _statusOptions.map((status) {
        // 根據狀態設置顏色
        Color backgroundColor;
        Color iconColor;
        IconData iconData;

        switch (status) {
          case DeviceStatus.active:
            backgroundColor = Colors.green.withOpacity(0.1);
            iconColor = Colors.green;
            iconData = Icons.check_circle;
            break;
          case DeviceStatus.keepByBu:
            backgroundColor = Colors.purple.withOpacity(0.1);
            iconColor = Colors.purple;
            iconData = Icons.business;
            break;
          case DeviceStatus.collectByIt:
            backgroundColor = Colors.blue.withOpacity(0.1);
            iconColor = Colors.blue;
            iconData = Icons.computer;
            break;
          case DeviceStatus.writeOff:
            backgroundColor = Colors.red.withOpacity(0.1);
            iconColor = Colors.red;
            iconData = Icons.delete_forever;
            break;
          case DeviceStatus.returnToWarehouse:
            backgroundColor = Colors.orange.withOpacity(0.1);
            iconColor = Colors.orange;
            iconData = Icons.warehouse;
            break;
          case DeviceStatus.maintenance:
            backgroundColor = Colors.amber.withOpacity(0.1);
            iconColor = Colors.amber;
            iconData = Icons.build;
            break;
          case DeviceStatus.inactive:
            backgroundColor = Colors.grey.withOpacity(0.1);
            iconColor = Colors.grey;
            iconData = Icons.pause_circle;
            break;
        }

        return DropdownMenuItem<DeviceStatus>(
          value: status,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(iconData, color: iconColor, size: 20),
                SizedBox(width: 8),
                Text(
                  _getStatusLabel(status),
                  style:
                      TextStyle(color: iconColor, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        );
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() {
            _selectedStatus = value;
          });
        }
      },
      validator: (value) {
        if (value == null) {
          return '請選擇設備狀態';
        }
        return null;
      },
    );
  }

  // 修改掃描器字段的構建方法
  Widget _buildScannerField(FormFieldConfig field) {
    final controller = _dynamicControllers[field.id] ?? TextEditingController();
    _dynamicControllers[field.id] = controller;

    return _buildFormField(
      field.name,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: controller,
            readOnly: true,
            decoration: InputDecoration(
              labelText: field.name + (field.isRequired ? ' *' : ''),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: () async {
                  final result = await Navigator.push<String>(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BarcodeScannerScreen(),
                    ),
                  );

                  if (result != null && mounted) {
                    setState(() {
                      controller.text = result;
                    });
                  }
                },
              ),
            ),
            validator: (value) {
              if (field.isRequired && (value == null || value.trim().isEmpty)) {
                return '請掃描${field.name}';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  // 根據字段類型構建對應的輸入控件
  Widget _buildGenericField(FormFieldConfig field) {
    switch (field.type) {
      case FormFieldType.photo:
        return _buildPhotoField(field);

      case FormFieldType.scanner:
        return _buildScannerField(field);

      case FormFieldType.dropdown:
        return _buildDropdownField(field);

      case FormFieldType.text:
      default:
        final controller =
            _dynamicControllers[field.id] ?? TextEditingController();
        _dynamicControllers[field.id] = controller;

        return _buildFormField(
          field.name,
          TextFormField(
            controller: controller,
            decoration: InputDecoration(
              labelText: field.name + (field.isRequired ? ' *' : ''),
              border: const OutlineInputBorder(),
            ),
            validator: (value) {
              if (field.isRequired && (value == null || value.trim().isEmpty)) {
                return '請輸入${field.name}';
              }
              return null;
            },
          ),
        );
    }
  }

  // 收集全部自訂欄位值（文字/掃描 + 下拉），真正存入 dynamicFields
  Map<String, String> _collectDynamicFields() {
    final result = <String, String>{
      for (final e in _dynamicControllers.entries) e.key: e.value.text.trim(),
    };
    _dropdownValues.forEach((key, value) {
      if (value != null && value.isNotEmpty) result[key] = value;
    });
    result['deviceType'] = _selectedTypeLabel;
    result['deviceStatus'] = _selectedStatusLabel;
    return result;
  }

  // 提交按鈕
  Widget _buildSubmitButton() {
    return Column(
      children: [
        ElevatedButton(
          onPressed: _isLoading ? null : _submitForm,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: Colors.blue,
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('添加設備'),
        ),
        // 添加底部間距，解決溢出問題
        const SizedBox(height: 20),
      ],
    );
  }

  // 表單設定標咗照片必填就唔可以繞過：無相或者相片檔案唔見咗都唔俾提交
  bool get _photoRequiredButMissing {
    final fields = _formFields;
    if (fields == null) return false;
    final required = fields.any((f) =>
        f.isRequired && (f.type == FormFieldType.photo || f.id == 'photo'));
    if (!required) return false;
    return _photoFile == null || !_photoFile!.existsSync();
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState?.validate() ?? false) {
      if (_photoRequiredButMissing) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('請先拍攝照片'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      setState(() {
        _isLoading = true;
      });

      try {
        // 生成唯一ID
        final id = const Uuid().v4();

        // 創建設備對象
        final device = Device(
          id: id,
          name: _nameController.text.trim(),
          deviceModel: _modelController.text.trim(),
          serialNumber: _serialNumberController.text.trim(),
          type: deviceTypeForLabel(_selectedTypeLabel) ?? _selectedType,
          status: deviceStatusForLabel(_selectedStatusLabel) ?? _selectedStatus,
          photoPath: _photoFile?.path,
          dynamicFields: _collectDynamicFields(),
          projectId: widget.projectId,
          createdAt: DateTime.now(),
          lastUpdated: DateTime.now(),
        );

        // 保存設備到 Hive
        final box = await Hive.openBox<Device>('devices');
        await box.put(device.id, device);

        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        // 顯示成功消息
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('設備已成功添加'),
            backgroundColor: Colors.green,
          ),
        );

        // 返回並刷新列表
        Navigator.pop(context, true);
      } catch (e) {
        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        // 顯示錯誤消息
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('添加失敗: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // 修改下拉選擇字段的構建方法
  Widget _buildDropdownField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      DropdownButtonFormField<String>(
        value: (_dropdownValues[field.id]?.isNotEmpty ?? false)
            ? _dropdownValues[field.id]
            : null,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
          border: const OutlineInputBorder(),
        ),
        isExpanded: true,
        items: deviceOptionItems(field.id,
            optionsWithCurrent(effectiveDropdownOptions(field), _dropdownValues[field.id])),
        selectedItemBuilder: (context) => deviceOptionSelectedItems(
            context,
            field.id,
            optionsWithCurrent(
                effectiveDropdownOptions(field), _dropdownValues[field.id])),
        onChanged: (value) {
          setState(() {
            _dropdownValues[field.id] = value;
          });
        },
        validator: (value) {
          if (field.isRequired && (value == null || value.trim().isEmpty)) {
            return '請選擇${field.name}';
          }
          return null;
        },
      ),
    );
  }

  // 照片字段
  Widget _buildPhotoField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            field.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ImagePicker picker = ImagePicker();
                    try {
                      final XFile? photo = await picker.pickImage(
                        source: ImageSource.camera,
                        preferredCameraDevice: CameraDevice.rear,
                        maxWidth: 1920,
                        maxHeight: 1080,
                        imageQuality: 85,
                      );

                      if (photo != null) {
                        // 創建應用程序的文檔目錄
                        final appDir = await getApplicationDocumentsDirectory();
                        final deviceImagesDir =
                            Directory('${appDir.path}/device_images');
                        if (!deviceImagesDir.existsSync()) {
                          deviceImagesDir.createSync(recursive: true);
                        }

                        // 生成唯一的文件名
                        final fileName =
                            'device_${DateTime.now().millisecondsSinceEpoch}${path.extension(photo.path)}';
                        final savedImage =
                            File('${deviceImagesDir.path}/$fileName');

                        // 複製照片到應用程序目錄
                        await File(photo.path).copy(savedImage.path);

                        if (!mounted) return;
                        setState(() {
                          _photoFile = savedImage;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('照片已保存')),
                        );
                      }
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('照片操作失敗: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('拍攝照片'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue,
                  ),
                ),
              ),
              if (_photoFile != null) ...[
                const SizedBox(width: 16),
                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => Dialog(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.file(
                              _photoFile!,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Padding(
                                padding: EdgeInsets.all(32),
                                child: Icon(Icons.broken_image,
                                    size: 64, color: Colors.grey),
                              ),
                            ),
                            ButtonBar(
                              children: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _takePhoto();
                                  },
                                  child: const Text('重新拍攝'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('關閉'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      _photoFile!,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 80,
                        height: 80,
                        color: Colors.grey.withOpacity(0.1),
                        child:
                            const Icon(Icons.broken_image, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (field.isRequired &&
              (_photoFile == null || !_photoFile!.existsSync())) ...[
            const SizedBox(height: 4),
            const Text(
              '需要拍攝照片',
              style: TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 構建表單字段
  Widget _buildFormField(String fieldName, Widget field) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: field,
    );
  }

  // 根據字段ID獲取必填狀態
  bool _isFieldRequired(String fieldId) {
    if (_formFields == null) return false;

    final field = _formFields!.firstWhere(
      (field) => field.id == fieldId,
      orElse: () =>
          FormFieldConfig(id: fieldId, name: fieldId, order: 0),
    );

    return field.isRequired;
  }

  // 從表單配置畫面返回後處理
  void _handleFormConfigReturn() async {
    if (!mounted) return;
    if (kDebugMode) {
      print('從表單配置畫面返回，重新加載表單配置...');
    }
    await _loadFormConfiguration();
  }

  // 打開表單配置畫面
  void _openFormConfig() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const FormConfigScreen(),
      ),
    );

    _handleFormConfigReturn();
  }
}
