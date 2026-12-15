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
import '../models/custom_field.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';

class EditDeviceScreen extends ConsumerStatefulWidget {
  final String deviceId;
  final Device device;

  const EditDeviceScreen({
    super.key,
    required this.deviceId,
    required this.device,
  });

  @override
  ConsumerState<EditDeviceScreen> createState() => _EditDeviceScreenState();
}

class _EditDeviceScreenState extends ConsumerState<EditDeviceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialNumberController = TextEditingController();

  DeviceType _selectedType = DeviceType.other;
  DeviceStatus _selectedStatus = DeviceStatus.active;
  bool _isLoading = false;
  bool _isInitializing = true; // 添加初始化標誌
  File? _photoFile;
  String? _photoPath;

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
    _loadDeviceData();
  }

  Future<void> _loadDeviceData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });
    try {
      final box = await Hive.openBox<Device>('devices');
      final device = box.get(widget.deviceId);
      if (!mounted) return;

      if (device != null) {
        setState(() {
          _nameController.text = device.name;
          _modelController.text = device.deviceModel;
          _serialNumberController.text = device.serialNumber;
          _selectedType = device.type;
          _selectedStatus = device.status;

          if (device.photoPath != null && device.photoPath!.isNotEmpty) {
            _photoFile = File(device.photoPath!);
            _photoPath = device.photoPath;
          }

          // 初始化動態字段控制器
          if (device.dynamicFields != null) {
            for (var entry in device.dynamicFields!.entries) {
              _dynamicControllers[entry.key] =
                  TextEditingController(text: entry.value);
              // 下拉欄位要載入返之前揀嘅值
              _dropdownValues[entry.key] = entry.value;
            }
          }

          _isInitializing = false;
        });
      } else {
        if (kDebugMode) {
          print('未找到設備: ${widget.deviceId}');
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未找到設備')),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('加載設備數據時出錯: $e');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加載設備數據失敗: $e')),
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 收集全部自訂欄位值：先保留舊有值（表單無顯示嘅欄都唔好抹走），
  // 再用今次填嘅文字/掃描同下拉值覆蓋。
  Map<String, String> _collectDynamicFields() {
    final result = <String, String>{
      ...?widget.device.dynamicFields,
      for (final e in _dynamicControllers.entries) e.key: e.value.text.trim(),
    };
    _dropdownValues.forEach((key, value) {
      if (value != null && value.isNotEmpty) result[key] = value;
    });
    return result;
  }

  // 表單設定標咗照片必填就唔可以繞過：無相或者相片檔案唔見咗都唔俾提交
  bool get _photoRequiredButMissing {
    final fields = _formFields;
    if (fields == null) return false;
    final required = fields.any((f) =>
        f.isRequired && (f.type == FormFieldType.photo || f.id == 'photo'));
    if (!required) return false;
    final path = _photoPath;
    return path == null || path.isEmpty || !File(path).existsSync();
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
        // 創建設備對象
        final updatedDevice = Device(
          id: widget.deviceId,
          name: _nameController.text.trim(),
          deviceModel: _modelController.text.trim(),
          serialNumber: _serialNumberController.text.trim(),
          type: _selectedType,
          status: _selectedStatus,
          // 位置欄位已移除：保留舊資料唔顯示、唔匯出
          buildingName: widget.device.buildingName,
          floor: widget.device.floor,
          room: widget.device.room,
          customFields: widget.device.customFields,
          photoPath: _photoPath,
          dynamicFields: _collectDynamicFields(),
          projectId: widget.device.projectId,
          createdAt: widget.device.createdAt,
          lastUpdated: DateTime.now(),
        );

        // 更新設備到 Hive
        final box = await Hive.openBox<Device>('devices');
        await box.put(updatedDevice.id, updatedDevice);

        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('設備已更新')),
        );
        Navigator.pop(context, true);
      } catch (e) {
        if (!mounted) return;

        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失敗: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _modelController.dispose();
    _serialNumberController.dispose();

    // 釋放動態控制器
    for (var controller in _dynamicControllers.values) {
      controller.dispose();
    }
    _dynamicControllers.clear();

    super.dispose();
  }

  Future<void> _takePhoto() async {
    final ImagePicker picker = ImagePicker();
    try {
      // 顯示選擇對話框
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

      final XFile? photo = await picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (photo != null) {
        // 創建應用程序的文檔目錄
        final appDir = await getApplicationDocumentsDirectory();
        final deviceImagesDir = Directory('${appDir.path}/device_images');
        if (!deviceImagesDir.existsSync()) {
          deviceImagesDir.createSync(recursive: true);
        }

        // 生成唯一的文件名
        final fileName =
            'device_${DateTime.now().millisecondsSinceEpoch}${path.extension(photo.path)}';
        final savedImage = File('${deviceImagesDir.path}/$fileName');

        // 複製照片到應用程序目錄
        await File(photo.path).copy(savedImage.path);

        if (!mounted) return;
        setState(() {
          _photoFile = savedImage;
          _photoPath = savedImage.path;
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
  }

  @override
  Widget build(BuildContext context) {
    if (kDebugMode) {
      print(
          '編輯頁面 build 方法: _isInitializing=$_isInitializing, _isLoading=$_isLoading');
      print(
          '設備數據: 類型: ${_selectedType ?? '未知'}, 狀態: ${_selectedStatus ?? '未知'}');
      print(
          '表單配置: ${_formFields != null ? '已載入，${_formFields!.length} 個字段' : '未載入'}');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('編輯設備'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openFormConfig,
            tooltip: '表單字段設置',
          ),
        ],
      ),
      body: _isInitializing
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: _buildFormFields(),
                  ),
                ),
                if (_isLoading)
                  const Center(
                    child: CircularProgressIndicator(),
                  ),
              ],
            ),
      bottomNavigationBar: _isInitializing
          ? null
          : SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitForm,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('保存修改'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
    );
  }

  List<Widget> _buildFormFields() {
    final List<Widget> fields = [];

    if (_formFields == null) {
      return _buildDefaultFormFields();
    }

    for (final field in _formFields!) {
      // 跳過不可見的欄位
      if (!field.isVisible) {
        print('跳過不可見欄位: ${field.id} (${field.name})');
        continue;
      }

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
          fields.add(_buildDeviceStatusField(field));
          break;

        // 處理動態或自定義字段
        default:
          fields.add(_buildGenericField(field));
          break;
      }
    }

    fields.add(const SizedBox(height: 32));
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
    ];
  }

  Widget _buildNameField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _nameController,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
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

  Widget _buildModelField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _modelController,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: const Icon(Icons.qr_code),
            onPressed: () async {
              final result = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (context) => const BarcodeScannerScreen(),
                ),
              );
              if (result != null && mounted) {
                setState(() {
                  _modelController.text = result;
                });
              }
            },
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

  Widget _buildSerialNumberField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      TextFormField(
        controller: _serialNumberController,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: const Icon(Icons.qr_code),
            onPressed: () async {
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
            },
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

  Widget _buildDeviceTypeField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      _buildTypeDropdown(),
    );
  }

  Widget _buildTypeDropdown() {
    return DropdownButtonFormField<DeviceType>(
      value: _selectedType,
      decoration: const InputDecoration(
        labelText: '設備類型',
        border: OutlineInputBorder(),
      ),
      items: DeviceType.values.map((type) {
        IconData icon;
        Color backgroundColor;
        Color iconColor;
        String label;

        switch (type) {
          case DeviceType.computer:
            icon = Icons.computer;
            backgroundColor = Colors.blue.withOpacity(0.1);
            iconColor = Colors.blue;
            label = '電腦';
            break;
          case DeviceType.printer:
            icon = Icons.print;
            backgroundColor = Colors.purple.withOpacity(0.1);
            iconColor = Colors.purple;
            label = '打印機';
            break;
          case DeviceType.network:
            icon = Icons.router;
            backgroundColor = Colors.teal.withOpacity(0.1);
            iconColor = Colors.teal;
            label = '網絡設備';
            break;
          case DeviceType.pos:
            icon = Icons.point_of_sale;
            backgroundColor = Colors.green.withOpacity(0.1);
            iconColor = Colors.green;
            label = '收銀機';
            break;
          case DeviceType.creditCard:
            icon = Icons.credit_card;
            backgroundColor = Colors.indigo.withOpacity(0.1);
            iconColor = Colors.indigo;
            label = '信用咭機';
            break;
          case DeviceType.octopus:
            icon = Icons.all_inclusive;
            backgroundColor = Colors.orange.withOpacity(0.1);
            iconColor = Colors.orange;
            label = '八達通機';
            break;
          case DeviceType.other:
            icon = Icons.devices_other;
            backgroundColor = Colors.grey.withOpacity(0.1);
            iconColor = Colors.grey;
            label = '其他';
            break;
        }

        return DropdownMenuItem<DeviceType>(
          value: type,
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: type == DeviceType.octopus
                    ? Transform.rotate(
                        angle: -10 * 3.14159 / 180,
                        child: Icon(icon, color: iconColor, size: 20),
                      )
                    : Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(color: iconColor),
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
    );
  }

  Widget _buildDeviceStatusField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      DropdownButtonFormField<DeviceStatus>(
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
                    style: TextStyle(
                        color: iconColor, fontWeight: FontWeight.w500),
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
      ),
    );
  }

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
                          _photoPath = savedImage.path;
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

  // 只做間距，唔再加標題文字，避免同輸入框 labelText 重複顯示兩次
  Widget _buildFormField(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: child,
    );
  }

  void _openFormConfig() async {
    if (kDebugMode) {
      print('打開表單配置畫面...');
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const FormConfigScreen(),
      ),
    );
    if (!mounted) return;
    if (kDebugMode) {
      print('從表單配置畫面返回，重新加載表單配置...');
    }
    // 真係重新讀取最新配置並套用，唔好淨係 setState 重建舊欄位
    await _loadFormConfiguration();
  }

  // 添加通用字段構建方法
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

  // 修改下拉選擇字段的構建方法
  Widget _buildDropdownField(FormFieldConfig field) {
    return _buildFormField(
      field.name,
      DropdownButtonFormField<String>(
        value: (field.options?.contains(_dropdownValues[field.id]) ?? false)
            ? _dropdownValues[field.id]
            : null,
        decoration: InputDecoration(
          labelText: field.name + (field.isRequired ? ' *' : ''),
          border: const OutlineInputBorder(),
        ),
        items: field.options?.map((option) {
          return DropdownMenuItem<String>(
            value: option,
            child: Text(option),
          );
        }).toList(),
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

  Future<void> _loadFormConfiguration() async {
    if (!mounted) return;
    setState(() {
      _isLoadingFormConfig = true;
    });

    try {
      final service = ref.read(formConfigServiceProvider);
      final result = await service.getFormConfiguration();
      if (!mounted) return;

      result.when(
        success: (config) {
          if (!mounted) return;
          setState(() {
            _formFields = config.getVisibleFields();
            _isLoadingFormConfig = false;
            // 新顯示嘅自訂欄位要帶返設備本身儲存嘅值，唔好變空白
            final saved = widget.device.dynamicFields ?? const {};
            for (final field in _formFields!) {
              final value = saved[field.id];
              if (value == null) continue;
              _dynamicControllers.putIfAbsent(
                  field.id, () => TextEditingController(text: value));
              _dropdownValues.putIfAbsent(field.id, () => value);
            }
          });
        },
        failure: (message) {
          if (!mounted) return;
          setState(() {
            _formFields = FormConfiguration.createDefault().getVisibleFields();
            _isLoadingFormConfig = false;
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formFields = FormConfiguration.createDefault().getVisibleFields();
        _isLoadingFormConfig = false;
      });
    }
  }

  String _getTypeLabel(DeviceType type) {
    switch (type) {
      case DeviceType.computer:
        return '電腦';
      case DeviceType.printer:
        return '打印機';
      case DeviceType.network:
        return '網絡設備';
      case DeviceType.pos:
        return '收銀機';
      case DeviceType.creditCard:
        return '信用咭機';
      case DeviceType.octopus:
        return '八達通機';
      case DeviceType.other:
        return '其他';
    }
  }
}
