import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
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
import '../models/project.dart';
import '../services/project_service.dart';
import '../services/device_export.dart';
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

// 設備列表提供者
final deviceListProvider = StateNotifierProvider.family<DeviceListNotifier,
    AsyncValue<List<Device>>, String>((ref, projectId) {
  return DeviceListNotifier(projectId);
});

class DeviceListNotifier extends StateNotifier<AsyncValue<List<Device>>> {
  final String projectId;

  DeviceListNotifier(this.projectId) : super(const AsyncValue.loading()) {
    loadDevices();
  }

  List<Device>? get value => state.value;

  Future<void> loadDevices() async {
    try {
      state = const AsyncValue.loading();
      // 舊設備先遷移入預設 Project，再只攞呢個 Project 嘅設備
      final devices = await ProjectService().devicesForProject(projectId);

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

  Future<String> exportDevicesToPdf({String? fileName}) async {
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
        fileName: fileName,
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

  Future<void> exportDevicesToExcel({String? fileName}) async {
    try {
      final devices = value ?? [];

      if (devices.isEmpty) {
        throw Exception('沒有可導出的設備數據');
      }

      final result =
          await ExcelService.exportDevicesToExcel(devices, fileName: fileName);

      await result.when(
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

  /// 回傳匯入數量；null 代表用戶取消選檔（唔係失敗），0 代表無可匯入數據。
  /// Hive 寫入全部 await 完成先回傳，UI 先至可以顯示成功訊息。
  Future<int?> importDevices() async {
    final result = await ExcelService.importDevices(projectId: projectId);
    if (!result.isSuccess) {
      final message = result.error ?? '選擇文件失敗';
      // 用戶取消選檔唔當失敗，唔好彈「導入失敗」
      if (message.contains('取消') || message.contains('未選擇')) {
        return null;
      }
      throw Exception('Excel 導入失敗: $message');
    }
    final devices = result.data ?? const <Device>[];
    if (devices.isEmpty) return 0;
    final box = await Hive.openBox<Device>('devices');
    await box.putAll({for (final device in devices) device.id: device});
    await refresh();
    return devices.length;
  }

  Future<void> deleteAllDevices() async {
    try {
      print('嘗試刪除呢個 Project 嘅所有設備');
      final box = await Hive.openBox<Device>('devices');
      // 只刪呢個 Project，唔好影響其他舖頭
      final keys = box.values
          .where((d) => d.projectId == projectId)
          .map((d) => d.id)
          .toList();
      await box.deleteAll(keys);
      print('所有設備刪除成功');
      await refresh();
    } catch (e, stack) {
      print('刪除所有設備時出錯: $e');
      print('錯誤堆棧: $stack');
      throw Exception('刪除所有設備失敗: $e');
    }
  }
}

class DeviceListScreen extends ConsumerStatefulWidget {
  final Project project;

  const DeviceListScreen({super.key, required this.project});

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
  final FocusNode _searchFocusNode = FocusNode();
  // 滑動刪除進行中嘅設備：先喺列表隱藏，刪除失敗就移除標記還原顯示
  final Set<String> _pendingDeleteIds = {};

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
      ref.read(deviceListProvider(widget.project.id).notifier).loadDevices();
    } catch (e) {
      print('初始化數據時出錯: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedStatus = null;
    });
  }

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty || _selectedStatus != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: '搜尋設備',
            onPressed: () => _searchFocusNode.requestFocus(),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            onSelected: (value) {
              setState(() {
                if (value == 'clear') {
                  _selectedStatus = null;
                } else if (value.startsWith('status_')) {
                  final name = value.substring('status_'.length);
                  for (final status in DeviceStatus.values) {
                    if (status.name == name) {
                      _selectedStatus = status;
                      break;
                    }
                  }
                }
                // 其他值（例如標題）一律忽略，唔會 crash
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
                enabled: false,
                child:
                    Text('狀態篩選', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              ...DeviceStatus.values.map(
                (status) => PopupMenuItem(
                  value: 'status_${status.name}',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildStatusChip(status),
                      if (_selectedStatus == status) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.check, size: 18),
                      ],
                    ],
                  ),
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
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: '搜尋名稱 / 型號 / SN / 自訂欄位',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: '清除搜尋',
                            onPressed: _clearSearch,
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                  onChanged: (value) {
                    setState(() => _searchQuery = value);
                  },
                ),
              ),
              if (_hasActiveFilter) _buildActiveFilterBar(),
              Expanded(child: _buildDeviceList()),
            ],
          ),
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
              builder: (context) =>
                  AddDeviceScreen(projectId: widget.project.id),
            ),
          );

          if (result == true && mounted) {
            // 刷新設備列表
            await ref
                .read(deviceListProvider(widget.project.id).notifier)
                .refresh();
            if (!mounted) return;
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
    _searchFocusNode.dispose();
    super.dispose();
  }

  // 目前生效嘅搜尋/篩選要睇得見，隨時可以逐個或者全部清除，
  // 唔會出現「返嚟列表唔知點解少咗設備」嘅隱形篩選。
  Widget _buildActiveFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (_searchQuery.trim().isNotEmpty)
                  InputChip(
                    avatar: const Icon(Icons.search, size: 16),
                    label: Text('搜尋：${_searchQuery.trim()}'),
                    onDeleted: _clearSearch,
                  ),
                if (_selectedStatus != null)
                  InputChip(
                    avatar: const Icon(Icons.filter_list, size: 16),
                    label: Text('狀態：${_getStatusLabel(_selectedStatus!)}'),
                    onDeleted: () => setState(() => _selectedStatus = null),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: _clearAllFilters,
            child: const Text('清除全部'),
          ),
        ],
      ),
    );
  }

  bool _matchesSearch(Device device, String query) {
    if (query.isEmpty) return true;
    bool hit(String? value) =>
        value != null && value.toLowerCase().contains(query);
    if (hit(device.name) ||
        hit(device.serialNumber) ||
        hit(device.deviceModel)) {
      return true;
    }
    // 自訂欄位值（dynamicFields）同舊 customFields 都搜得到
    if (device.dynamicFields?.values.any(hit) ?? false) return true;
    if (device.customFields?.any((f) => hit(f.value) || hit(f.label)) ??
        false) {
      return true;
    }
    return false;
  }

  Widget _buildDeviceList() {
    final devicesAsync = ref.watch(deviceListProvider(widget.project.id));

    return devicesAsync.when(
      data: (devices) {
        if (devices.isEmpty) {
          return const Center(
            child: Text('尚無設備資料'),
          );
        }

        final query = _searchQuery.trim().toLowerCase();
        var filteredDevices = devices.where((device) {
          if (_pendingDeleteIds.contains(device.id)) return false;
          final statusMatch =
              _selectedStatus == null || device.status == _selectedStatus;
          return statusMatch && _matchesSearch(device, query);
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
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('沒有符合條件的設備'),
                if (_hasActiveFilter) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _clearAllFilters,
                    icon: const Icon(Icons.clear),
                    label: const Text('清除搜尋及篩選'),
                  ),
                ],
              ],
            ),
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
        final confirmed = await showDialog<bool>(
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
        return confirmed ?? false;
      },
      onDismissed: (direction) async {
        // 先隱藏，等 Hive 真係刪完先至顯示成功；失敗就還原顯示
        setState(() => _pendingDeleteIds.add(device.id));
        try {
          await ref
              .read(deviceListProvider(widget.project.id).notifier)
              .deleteDevice(device.id);
          if (!mounted) return;
          setState(() => _pendingDeleteIds.remove(device.id));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('設備「${device.name}」已刪除'),
              duration: const Duration(seconds: 2),
            ),
          );
        } catch (e) {
          if (!mounted) return;
          setState(() => _pendingDeleteIds.remove(device.id));
          await ref
              .read(deviceListProvider(widget.project.id).notifier)
              .refresh();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('刪除失敗: $e'),
              duration: const Duration(seconds: 2),
            ),
          );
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
              await ref
                  .read(deviceListProvider(widget.project.id).notifier)
                  .refresh();
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDeviceLeading(device),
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
          title: const Text('確認刪除此 Project 所有設備'),
          content: Text(
              '確定要刪除「${widget.project.name}」入面所有設備嗎？\n其他 Project 唔受影響，此操作不可恢復！'),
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

    if (result == true && mounted) {
      try {
        await ref
            .read(deviceListProvider(widget.project.id).notifier)
            .deleteAllDevices();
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

  /// 匯出前先俾用戶改檔案名（預設 Project 名），撳「確定」先去下一步。
  /// 回傳 null 代表取消，唔好繼續匯出。
  Future<String?> _askExportFileName(String extension) async {
    final controller = TextEditingController(text: widget.project.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('匯出檔案名稱'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: '檔案名稱',
            suffixText: '.$extension',
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('請輸入檔案名稱')),
                );
                return;
              }
              Navigator.pop(dialogContext, value);
            },
            child: const Text('確定'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null) return null;
    return sanitizeExportFileName(name, fallback: widget.project.name);
  }

  Future<void> _exportToExcel() async {
    final fileName = await _askExportFileName('xlsx');
    if (fileName == null || !mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final devicesAsync = ref.read(deviceListProvider(widget.project.id));
      if (devicesAsync.value != null) {
        final result = await ExcelService.exportDevicesToExcel(
            devicesAsync.value!,
            fileName: fileName);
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
    final fileName = await _askExportFileName('pdf');
    if (fileName == null || !mounted) return;
    setState(() => _isLoading = true);
    try {
      final devicesAsync = ref.read(deviceListProvider(widget.project.id));
      if (devicesAsync.value != null) {
        final result = await PdfService()
            .exportDevices(devicesAsync.value!, fileName: fileName);
        await result.when(
          success: (file) async {
            if (!context.mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PdfViewerScreen(filePath: file.path),
              ),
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
    final fileName = await _askExportFileName('html');
    if (fileName == null || !mounted) return;
    setState(() => _isLoading = true);
    try {
      final devicesAsync = ref.read(deviceListProvider(widget.project.id));
      if (devicesAsync.value != null) {
        final filePath = await HtmlReportService.exportDevicesToHtml(
            devicesAsync.value!,
            fileName: fileName);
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
      final count = await ref
          .read(deviceListProvider(widget.project.id).notifier)
          .importDevices();
      if (!mounted) return;
      if (count == null) {
        // 用戶取消選檔：唔顯示成功，亦唔顯示失敗
        return;
      }
      if (count == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('沒有找到可導入的設備數據'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }
      // Hive 寫入已經 await 完成，先至顯示成功
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              ExcelService.lastImportSummary?.message ?? '成功導入 $count 個設備'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導入失敗: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _importTemplate() async {
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (!mounted) return;
      if (result.isEmpty) {
        // 用戶取消選檔：唔顯示成功，亦唔顯示失敗
        return;
      }
      final filePath = result.single.path;
      if (filePath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('無法獲取文件路徑'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }
      final devices = await ExcelService.importDevicesFromExcel(File(filePath),
          projectId: widget.project.id);
      if (devices.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('沒有找到可導入的設備數據'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }
      final box = await Hive.openBox<Device>('devices');
      await box.putAll({for (final device in devices) device.id: device});
      await ref.read(deviceListProvider(widget.project.id).notifier).refresh();
      if (!mounted) return;
      // Hive 寫入已經 await 完成，先至顯示成功
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ExcelService.lastImportSummary?.message ??
              '成功導入 ${devices.length} 個設備'),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('導入失敗: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
Widget _buildDeviceLeading(Device device) {
  final photoPath = device.photoPath;
  if (photoPath != null &&
      photoPath.isNotEmpty &&
      File(photoPath).existsSync()) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(photoPath),
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 48,
              height: 48,
              color: Colors.grey.withOpacity(0.1),
              child: const Icon(Icons.broken_image, color: Colors.grey),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text('照片', style: TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
  // 無相或者相片檔案唔見咗：顯示類型圖示，唔好出爛圖
  return _buildDeviceIcon(device.type);
}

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
