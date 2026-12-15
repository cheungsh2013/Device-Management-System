import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:syncfusion_flutter_pdf/pdf.dart' as syncfusion_pdf;
import '../models/device.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';
import '../services/excel_service.dart';
import '../services/pdf_service.dart';
import '../services/html_report_service.dart';
import '../services/report_service.dart';
import '../core/result.dart';
import 'add_device_screen.dart';
import 'edit_device_screen.dart';
import 'device_card.dart';
import 'pdf_viewer_screen.dart';
import 'report_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../adapters/hive_adapters.dart';
import 'package:html/parser.dart' as html;
import '../providers/device_list_provider.dart';

// 設備列表提供者
final deviceListProvider = StateNotifierProvider<DeviceListNotifier, AsyncValue<List<Device>>>((ref) {
  return DeviceListNotifier();
});

class DeviceListNotifier extends StateNotifier<AsyncValue<List<Device>>> {
  DeviceListNotifier() : super(const AsyncValue.loading()) {
    loadDevices();
  }

  List<Device>? get value => state.value;

  Future<void> loadDevices() async {
    try {
      state = const AsyncValue.loading();
      final box = await Hive.openBox<Device>('devices');
      
      // 使用 getAll 方法獲取所有設備
      final devices = box.values.toList();
      
      state = AsyncValue.data(devices);
    } catch (e, stack) {
      print('獲取設備列表時出錯: $e');
      print('錯誤堆棧: $stack');
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> refresh() async {
    await loadDevices();
  }

  Future<void> deleteDevice(String deviceId) async {
    try {
      print('嘗試刪除設備 ID: $deviceId');
      final box = await Hive.openBox<Device>('devices');
      await box.delete(deviceId);
      print('設備刪除成功');
      await refresh();
    } catch (e, stack) {
      print('刪除設備時出錯: $e');
      print('錯誤堆棧: $stack');
      throw Exception('刪除設備失敗: $e');
    }
  }

  Future<String> exportDevicesToPdf() async {
    try {
      final pdfService = PdfService();
      final devices = value ?? [];
      
      if (devices.isEmpty) {
        throw Exception('沒有可導出的設備數據');
      }
      
      print('準備導出 ${devices.length} 個設備');
      final result = await pdfService.exportDevices(
        devices,
        theme: '設備清單',
      );
      
      if (!mounted) {
        print('Widget 已卸載，取消導出');
        throw Exception('Widget 已卸載，取消導出');
      }
      
      String filePath = '';
      result.when(
        success: (file) {
          print('PDF 導出成功，文件路徑: ${file.path}');
          filePath = file.path;
        },
        failure: (message) {
          print('PDF 導出失敗: $message');
          throw Exception('PDF 導出失敗: $message');
        },
      );
      
      return filePath;
    } catch (e, stack) {
      print('PDF 導出過程中發生異常: $e');
      print('錯誤堆棧: $stack');
      throw Exception('PDF 導出過程中發生異常: $e');
    }
  }

  Future<void> exportDevicesToExcel() async {
    try {
      final devices = value ?? [];
      
      if (devices.isEmpty) {
        throw Exception('沒有可導出的設備數據');
      }
      
      final result = await ExcelService.exportDevicesToExcel(devices);
      
      result.when(
        success: (file) async {
          await Share.shareXFiles([XFile(file.path)]);
        },
        failure: (message) {
          throw Exception('Excel 導出失敗: $message');
        },
      );
    } catch (e) {
      throw Exception('Excel 導出失敗: $e');
    }
  }

  Future<void> importDevices() async {
    try {
      final result = await ExcelService.importDevices();
      
      result.when(
        success: (devices) async {
          final box = await Hive.openBox<Device>('devices');
          for (var device in devices) {
            await box.put(device.id, device);
          }
          await refresh();
        },
        failure: (message) {
          throw Exception('Excel 導入失敗: $message');
        },
      );
    } catch (e, stack) {
      print('Excel 導入過程中發生異常: $e');
      print('錯誤堆棧: $stack');
      throw Exception('Excel 導入過程中發生異常: $e');
    }
  }

  Future<void> deleteAllDevices() async {
    try {
      print('嘗試刪除所有設備');
      final box = await Hive.openBox<Device>('devices');
      await box.clear(); // 清空整個box
      print('所有設備刪除成功');
      await refresh();
    } catch (e, stack) {
      print('刪除所有設備時出錯: $e');
      print('錯誤堆棧: $stack');
      throw Exception('刪除所有設備失敗: $e');
    }
  }
}

class DeviceSearchDelegate extends SearchDelegate<String> {
  final Function(String) onSearch;

  DeviceSearchDelegate({required this.onSearch});

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, '');
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    onSearch(query);
    return Container();
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return Container();
  }
}

class DeviceListScreen extends ConsumerStatefulWidget {
  const DeviceListScreen({super.key});

  @override
  ConsumerState<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends ConsumerState<DeviceListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = '全部';
  String _selectedSort = '名稱';
  bool _isLoading = false;
  String _searchQuery = '';
  String _sortBy = 'name';
  DeviceStatus? _selectedStatus;
  
  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    setState(() => _isLoading = true);
    try {
      await registerAdapters();
      await Hive.openBox<Device>('devices');
      ref.read(deviceListProvider.notifier).loadDevices();
    } catch (e) {
      print('初始化數據時出錯: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('設備列表'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              showSearch(
                context: context,
                delegate: DeviceSearchDelegate(
                  onSearch: (query) {
                    setState(() {
                      _searchQuery = query;
                    });
                  },
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            onSelected: (value) {
              setState(() {
                if (value == 'clear') {
                  _selectedStatus = null;
                } else if (value.startsWith('status_')) {
                  _selectedStatus = DeviceStatus.values.firstWhere(
                    (status) => status.toString() == 'DeviceStatus.${value.replaceAll('status_', '')}'
                  );
                }
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear',
                child: Text('清除篩選'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'status_header',
                child: Text('狀態篩選', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              ...DeviceStatus.values.map(
                (status) => PopupMenuItem(
                  value: 'status_${status.name}',
                  child: _buildStatusChip(status),
                ),
              ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (value) {
              setState(() {
                _sortBy = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'name',
                child: Text('按名稱排序'),
              ),
              const PopupMenuItem(
                value: 'type',
                child: Text('按類型排序'),
              ),
              const PopupMenuItem(
                value: 'status',
                child: Text('按狀態排序'),
              ),
              const PopupMenuItem(
                value: 'date',
                child: Text('按日期排序'),
              ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              switch (value) {
                case 'export_excel':
                  await _exportToExcel();
                  break;
                case 'import_excel':
                  await _importFromExcel();
                  break;
                case 'import_template':
                  await _importTemplate();
                  break;
                case 'export_pdf':
                  await _exportToPdf();
                  break;
                case 'export_html':
                  await _exportToHtml();
                  break;
                case 'delete_all':
                  await _showDeleteAllConfirmation();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'export_excel',
                child: ListTile(
                  leading: Icon(Icons.file_download, color: Colors.green),
                  title: Text('導出到 Excel'),
                ),
              ),
              const PopupMenuItem(
                value: 'import_excel',
                child: ListTile(
                  leading: Icon(Icons.file_upload, color: Colors.green),
                  title: Text('從 Excel 導入'),
                ),
              ),
              const PopupMenuItem(
                value: 'import_template',
                child: ListTile(
                  leading: Icon(Icons.file_upload, color: Colors.blue),
                  title: Text('導入 Excel 模板'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'export_pdf',
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf, color: Colors.red),
                  title: Text('導出到 PDF'),
                ),
              ),
              const PopupMenuItem(
                value: 'export_html',
                child: ListTile(
                  leading: Icon(Icons.html, color: Colors.orange),
                  title: Text('導出到 HTML'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete_all',
                child: ListTile(
                  leading: Icon(Icons.delete_forever, color: Colors.red),
                  title: Text('刪除所有設備'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildDeviceList(),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddDeviceScreen(),
            ),
          );
          
          if (result == true && mounted) {
            // 刷新設備列表
            await ref.read(deviceListProvider.notifier).refresh();
            
            // 顯示成功消息
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('設備已成功添加'),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('添加設備'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildDeviceList() {
    final devicesAsync = ref.watch(deviceListProvider);
    
    return devicesAsync.when(
      data: (devices) {
        if (devices.isEmpty) {
          return const Center(
            child: Text('尚無設備資料'),
          );
        }

        var filteredDevices = devices.where((device) {
          final searchMatch = device.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              device.serialNumber.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              device.deviceModel.toLowerCase().contains(_searchQuery.toLowerCase());

          final statusMatch = _selectedStatus == null ||
              device.status == _selectedStatus;

          return searchMatch && statusMatch;
        }).toList();

        // 排序
        filteredDevices.sort((a, b) {
          switch (_sortBy) {
            case 'name':
              return a.name.compareTo(b.name);
            case 'type':
              return a.type.index.compareTo(b.type.index);
            case 'status':
              return a.status.index.compareTo(b.status.index);
            case 'date':
              return (b.lastUpdated ?? DateTime.now())
                  .compareTo(a.lastUpdated ?? DateTime.now());
            default:
              return 0;
          }
        });

        if (filteredDevices.isEmpty) {
          return const Center(
            child: Text('沒有符合條件的設備'),
          );
        }

        return ListView.builder(
          itemCount: filteredDevices.length,
          itemBuilder: (context, index) {
            final device = filteredDevices[index];
            return _buildDeviceListItem(device);
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stack) => Center(
        child: Text('載入失敗: $error'),
      ),
    );
  }

  Widget _buildDeviceListItem(Device device) {
    return Dismissible(
      key: Key(device.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20.0),
        color: Colors.red,
        child: const Icon(
          Icons.delete,
          color: Colors.white,
        ),
      ),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        return await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('確認刪除'),
              content: Text('確定要刪除設備「${device.name}」嗎？\n此操作不可恢復。'),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('刪除', style: TextStyle(color: Colors.red)),
                ),
              ],
            );
          },
        );
      },
      onDismissed: (direction) {
        try {
          ref.read(deviceListProvider.notifier).deleteDevice(device.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('設備「${device.name}」已刪除'),
              duration: const Duration(seconds: 2),
            ),
          );
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('刪除失敗: $e'),
              duration: const Duration(seconds: 2),
            ),
          );
          ref.read(deviceListProvider.notifier).refresh();
        }
      },
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EditDeviceScreen(
                  deviceId: device.id,
                  device: device,
                ),
              ),
            );
            
            if (result == true && mounted) {
              ref.read(deviceListProvider.notifier).refresh();
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDeviceIcon(device.type),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              device.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          _buildStatusChip(device.status),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'SN: ${device.serialNumber}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Model: ${device.deviceModel}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDeleteAllConfirmation() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('確認刪除所有設備'),
          content: const Text('確定要刪除所有設備嗎？\n此操作不可恢復！'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('刪除全部', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
    
    if (result == true) {
      try {
        await ref.read(deviceListProvider.notifier).deleteAllDevices();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('所有設備已刪除'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('刪除失敗: $e'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  Future<void> _exportToExcel() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final devicesAsync = ref.watch(deviceListProvider);
      if (devicesAsync.value != null) {
        final result = await ExcelService.exportDevicesToExcel(devicesAsync.value!);
        if (result.isSuccess && result.data != null) {
          // 使用 share_plus 分享文件
          await Share.shareXFiles(
            [XFile(result.data!.path)],
            text: '設備清單',
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.error ?? '導出失敗'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導出失敗: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportToPdf() async {
    setState(() => _isLoading = true);
    try {
      final devicesAsync = ref.watch(deviceListProvider);
      if (devicesAsync.value != null) {
        final result = await PdfService().exportDevices(devicesAsync.value!);
        result.when(
          success: (file) async {
            // 使用 share_plus 分享文件
            await Share.shareXFiles(
              [XFile(file.path)],
              text: '設備清單',
            );
          },
          failure: (error) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('匯出失敗: $error'),
                backgroundColor: Colors.red,
              ),
            );
          },
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('匯出設備數據時出錯: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _exportToHtml() async {
    setState(() => _isLoading = true);
    try {
      final devicesAsync = ref.watch(deviceListProvider);
      if (devicesAsync.value != null) {
        final filePath = await HtmlReportService.exportDevicesToHtml(devicesAsync.value!);
        // 使用 share_plus 分享文件
        await Share.shareXFiles(
          [XFile(filePath)],
          text: '設備清單',
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導出 HTML 報告失敗: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _importFromExcel() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(deviceListProvider.notifier).importDevices();
      setState(() => _isLoading = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('設備數據已成功導入'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      setState(() => _isLoading = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導入失敗: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _importFromPdf() async {
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.single.path!);
        // TODO: 實現 PDF 導入邏輯
        setState(() => _isLoading = false);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF 導入功能正在開發中'),
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導入失敗: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _importTemplate() async {
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.single.path!);
        final devices = await ExcelService.importDevicesFromExcel(file);
        
        if (devices.isNotEmpty) {
          final box = await Hive.openBox<Device>('devices');
          for (var device in devices) {
            await box.put(device.id, device);
          }
          await ref.read(deviceListProvider.notifier).refresh();
          
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('成功導入 ${devices.length} 個設備'),
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('沒有找到可導入的設備數據'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導入失敗: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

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

  Color _getStatusColor(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.active:
        return Colors.green;
      case DeviceStatus.keepByBu:
        return Colors.purple;
      case DeviceStatus.collectByIt:
        return Colors.brown;
      case DeviceStatus.writeOff:
        return Colors.red;
      case DeviceStatus.returnToWarehouse:
        return Colors.blue;
      case DeviceStatus.maintenance:
        return Colors.orange;
      case DeviceStatus.inactive:
        return Colors.red;
    }
  }
}

// 輔助方法保持在類外部
Widget _buildDeviceIcon(DeviceType type) {
  IconData icon = Icons.devices_other;
  Color backgroundColor = Colors.grey.withOpacity(0.1);
  Color iconColor = Colors.grey;
  String label = '其他';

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

  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: type == DeviceType.octopus
          ? Transform.rotate(
              angle: -10 * 3.14159 / 180,
              child: Icon(
                icon,
                color: iconColor,
                size: 24,
              ),
            )
          : Icon(
              icon,
              color: iconColor,
              size: 24,
            ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: iconColor,
        ),
      ),
    ],
  );
}

Widget _buildStatusChip(DeviceStatus status) {
  Color backgroundColor = Colors.grey.withOpacity(0.1);
  Color textColor = Colors.grey;
  String label = '未知';

  switch (status) {
    case DeviceStatus.active:
      backgroundColor = Colors.green.withOpacity(0.1);
      textColor = Colors.green;
      label = '使用中';
      break;
    case DeviceStatus.keepByBu:
      backgroundColor = Colors.purple.withOpacity(0.1);
      textColor = Colors.purple;
      label = 'Keep By BU';
      break;
    case DeviceStatus.collectByIt:
      backgroundColor = Colors.blue.withOpacity(0.1);
      textColor = Colors.blue;
      label = 'Collect By IT';
      break;
    case DeviceStatus.writeOff:
      backgroundColor = Colors.red.withOpacity(0.1);
      textColor = Colors.red;
      label = 'Write-Off';
      break;
    case DeviceStatus.returnToWarehouse:
      backgroundColor = Colors.orange.withOpacity(0.1);
      textColor = Colors.orange;
      label = 'Return to warehouse';
      break;
    case DeviceStatus.maintenance:
      backgroundColor = Colors.orange.withOpacity(0.1);
      textColor = Colors.orange;
      label = '維修中';
      break;
    case DeviceStatus.inactive:
      backgroundColor = Colors.red.withOpacity(0.1);
      textColor = Colors.red;
      label = '未使用';
      break;
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: textColor,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
} 