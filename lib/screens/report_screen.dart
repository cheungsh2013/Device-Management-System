import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:share_plus/share_plus.dart';

import '../models/device.dart';
import '../models/project.dart';
import '../services/project_service.dart';
import '../services/report_service.dart';
import '../widgets/text_input_dialog.dart';

class ReportScreen extends ConsumerStatefulWidget {
  final List<Device> devices;

  const ReportScreen({
    Key? key,
    required this.devices,
  }) : super(key: key);

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  ReportFormat _selectedFormat = ReportFormat.html;
  bool _isLoading = false;
  String? _reportPath;
  late WebViewController _webViewController;
  String _error = '';
  String _htmlContent = '';
  List<Project> _projects = [];
  String? _selectedProjectId;

  List<Device> get _scopedDevices => _selectedProjectId == null
      ? widget.devices
      : ProjectService.scopeDevices(widget.devices, _selectedProjectId!);

  Project? get _selectedProject {
    for (final project in _projects) {
      if (project.id == _selectedProjectId) return project;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();

    // 初始化WebView控制器
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            print('頁面開始載入: $url');
          },
          onPageFinished: (String url) {
            print('頁面載入完成: $url');
            if (!mounted) return;
            setState(() {
              _isLoading = false;
            });
          },
          onWebResourceError: (WebResourceError error) {
            print('WebView錯誤: ${error.description}, 錯誤碼: ${error.errorCode}');
            if (!mounted) return;
            setState(() {
              _error = '載入錯誤: ${error.description}';
              _isLoading = false;
            });
          },
        ),
      );

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProjects());
  }

  Future<void> _loadProjects() async {
    try {
      final projects = await ProjectService().ensureMigrated();
      if (!mounted) return;
      setState(() {
        _projects = projects;
        // 預設揀第一個有設備嘅 Project，冇就第一個
        _selectedProjectId = projects
            .where((p) => ProjectService.scopeDevices(widget.devices, p.id).isNotEmpty)
            .map((p) => p.id)
            .firstOrNull ?? projects.firstOrNull?.id;
      });
    } catch (_) {
      // 攞唔到 Project 就照用全部設備，唔好阻住報告
    }
    _generateReport();
  }

  Future<void> _generateReport() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _reportPath = null;
      _error = '';
      _htmlContent = '';
    });

    if (_scopedDevices.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = '';
        _reportPath = null;
      });
      return;
    }
    try {
      print('開始生成報告，格式: $_selectedFormat');
      final path = await ReportService.exportDevicesReport(
        devices: _scopedDevices,
        format: _selectedFormat,
        fileName: _selectedProject?.name,
      );

      if (path == null) {
        throw Exception('報告生成失敗');
      }

      print('報告生成完成，路徑: $path');
      if (!mounted) return;
      setState(() {
        _reportPath = path;
      });

      if (_selectedFormat == ReportFormat.html && _reportPath != null) {
        // 使用直接加載HTML內容而不是URL，避免file://協議問題
        await _loadHtmlFile(_reportPath!);
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('生成報告時發生錯誤: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = '生成報告失敗: $e';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('生成報告失敗: $e')),
      );
    }
  }

  Future<void> _loadHtmlFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        print('HTML檔案存在，路徑: $filePath');

        // 直接讀取HTML內容
        final content = await file.readAsString();

        if (content.isNotEmpty) {
          print('HTML內容讀取成功，長度: ${content.length}');
          if (!mounted) return;
          setState(() {
            _htmlContent = content;
          });

          // 直接加載HTML內容而不是URL
          await _webViewController.loadHtmlString(content);
          print('WebView已加載HTML內容');
        } else {
          throw Exception('HTML文件內容為空');
        }
      } else {
        print('HTML檔案不存在: $filePath');
        if (!mounted) return;
        setState(() {
          _error = 'HTML檔案不存在: $filePath';
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('報告檔案不存在')),
        );
      }
    } catch (e) {
      print('載入HTML檔案時發生錯誤: $e');
      if (!mounted) return;
      setState(() {
        _error = '載入HTML失敗: $e';
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('載入報告失敗: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('設備報告'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '重新生成',
            onPressed: _isLoading ? null : _generateReport,
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: '分享報告',
            onPressed: _reportPath == null || _isLoading
                ? null
                : () {
                    _shareReport();
                  },
          ),
        ],
      ),
      body: Column(
        children: [
          // 選擇報告格式
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Project',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _selectedProjectId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: '選擇 Project',
                      ),
                      items: [
                        for (final project in _projects)
                          DropdownMenuItem(
                            value: project.id,
                            child: Text(
                              '${project.name}（${ProjectService.scopeDevices(widget.devices, project.id).length} 部設備）',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _isLoading
                          ? null
                          : (id) {
                              if (id == null) return;
                              setState(() => _selectedProjectId = id);
                              _generateReport();
                            },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '報告格式',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<ReportFormat>(
                            title: const Text('HTML'),
                            value: ReportFormat.html,
                            groupValue: _selectedFormat,
                            onChanged: _isLoading
                                ? null
                                : (format) {
                                    if (format == null) return;
                                    print('選擇HTML格式');
                                    setState(() {
                                      _selectedFormat = format;
                                    });
                                    _generateReport();
                                  },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<ReportFormat>(
                            title: const Text('PDF'),
                            value: ReportFormat.pdf,
                            groupValue: _selectedFormat,
                            onChanged: _isLoading
                                ? null
                                : (format) {
                                    if (format == null) return;
                                    print('選擇PDF格式');
                                    setState(() {
                                      _selectedFormat = format;
                                    });
                                    _generateReport();
                                  },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('重新生成'),
                        onPressed: _isLoading
                            ? null
                            : () {
                                print('點擊重新生成按鈕');
                                _generateReport();
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 內容區域 - 使用Expanded包裹顯示區域
          Expanded(
            child: _buildReportContent(),
          ),
        ],
      ),
    );
  }

  // 根據狀態構建報告內容區域
  Widget _buildReportContent() {
    // 加載指示器
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('生成報告中...'),
          ],
        ),
      );
    }

    // 錯誤信息顯示
    if (_error.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            Text(
              _error,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                print('點擊錯誤頁面重試按鈕');
                _generateReport();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('重試'),
            ),
          ],
        ),
      );
    }

    // HTML內容直接顯示 (如果WebView不工作)
    if (_selectedFormat == ReportFormat.html &&
        _htmlContent.isNotEmpty &&
        _reportPath != null) {
      return WebViewWidget(controller: _webViewController);
    }

    // PDF預覽
    if (_selectedFormat == ReportFormat.pdf && _reportPath != null) {
      return PDFView(
        filePath: _reportPath!,
        enableSwipe: true,
        swipeHorizontal: true,
        autoSpacing: false,
        pageFling: false,
        pageSnap: true,
        defaultPage: 0,
      );
    }

    if (_scopedDevices.isEmpty) {
      return const Center(child: Text('此 Project 暫無設備'));
    }
    return const Center(
      child: Text('尚未生成報告或報告生成中'),
    );
  }

  // 分享報告
  void _shareReport() async {
    if (_reportPath == null || !mounted) return;

    final ext = _selectedFormat == ReportFormat.pdf ? '.pdf' : '.html';
    final fileName = await showTextInputDialog(
      context,
      title: '匯出檔案名稱',
      label: '檔案名',
      initial: _selectedProject?.name ?? '設備清單',
      suffixText: ext,
      emptyMessage: '請輸入檔案名',
    );
    if (fileName == null || !mounted) return;
    try {
      print('準備分享報告: $_reportPath');
      await ReportService.exportDevicesReport(
        devices: _scopedDevices,
        format: _selectedFormat,
        shareAfterExport: true,
        context: context,
        fileName: fileName,
      );
    } catch (e) {
      print('分享報告時出錯: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('分享報告失敗: $e')),
        );
      }
    }
  }
}
