import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/scan_history_service.dart';
import 'barcode_scanner_screen.dart';

/// 純 QR code / 條碼掃描（似影字通）：撳入嚟直接掃，
/// 掃完顯示內容可複製/開連結，下面有最近 20 次掃描歷史。
/// 同設備資料、Project 完全無關。
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _historyService = ScanHistoryService();
  List<ScanHistoryEntry> _history = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await _historyService.load();
    if (!mounted) return;
    setState(() => _history = history);
  }

  bool _isUrl(String text) {
    final uri = Uri.tryParse(text.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _startScan() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    try {
      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
      );
      if (!mounted) return;
      final content = result?.trim() ?? '';
      if (content.isEmpty) return; // 用戶取消掃描
      final history = await _historyService.add(content);
      if (!mounted) return;
      setState(() => _history = history);
      await _showResult(content, allowRescan: true);
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _showResult(String content, {bool allowRescan = false}) async {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('掃描結果'),
        content: SingleChildScrollView(
          child: SelectableText(content, style: const TextStyle(fontSize: 16)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'copy'),
            child: const Text('複製'),
          ),
          if (_isUrl(content))
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'open'),
              child: const Text('開啟連結'),
            ),
          if (allowRescan)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'rescan'),
              child: const Text('再掃描一次'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('確定'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: content));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('已複製')),
          );
        }
        break;
      case 'open':
        await launchUrl(Uri.parse(content.trim()),
            mode: LaunchMode.externalApplication);
        break;
      case 'rescan':
        await _startScan();
        break;
    }
  }

  Future<void> _deleteEntry(int index) async {
    final history = await _historyService.removeAt(index);
    if (!mounted) return;
    setState(() => _history = history);
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清除掃描歷史'),
        content: const Text('確定要清除全部掃描歷史嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('清除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _historyService.clear();
    if (!mounted) return;
    setState(() => _history = []);
  }

  String _timeLabel(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.month}月${t.day}日 ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('掃描設備'),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: '清除歷史',
              onPressed: _clearHistory,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('開始掃描'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _isScanning ? null : _startScan,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '掃描歷史（最近 20 次）',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _history.isEmpty
                ? const Center(
                    child: Text(
                      '未有掃描歷史\n撳「開始掃描」掃 QR code / 條碼',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _history.length,
                    itemBuilder: (context, index) {
                      final entry = _history[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        child: ListTile(
                          leading: Icon(
                            _isUrl(entry.content)
                                ? Icons.link
                                : Icons.qr_code_2,
                            color: Colors.orange,
                          ),
                          title: Text(
                            entry.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(_timeLabel(entry.scannedAt)),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: '刪除',
                            onPressed: () => _deleteEntry(index),
                          ),
                          onTap: () => _showResult(entry.content),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
