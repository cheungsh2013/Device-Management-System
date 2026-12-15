import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:share_plus/share_plus.dart';

/// In-app PDF preview (previously a stub that only offered sharing).
/// Imported by device_list_screen, so it must stay; now it actually
/// renders the PDF with the existing flutter_pdfview dependency.
class PdfViewerScreen extends StatefulWidget {
  final String filePath;

  const PdfViewerScreen({
    super.key,
    required this.filePath,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  int _totalPages = 0;
  int _currentPage = 0;
  String? _error;

  bool get _fileExists => File(widget.filePath).existsSync();

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Share.shareXFiles(
        [XFile(widget.filePath)],
        text: '設備清單 PDF',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('分享失敗: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _totalPages > 0
              ? 'PDF 預覽（${_currentPage + 1}/$_totalPages）'
              : 'PDF 預覽',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _fileExists ? _share : null,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!_fileExists) {
      return _buildMessage('找不到 PDF 文件', Icons.error_outline);
    }
    if (_error != null) {
      return _buildMessage('無法開啟 PDF：$_error', Icons.picture_as_pdf);
    }
    return PDFView(
      filePath: widget.filePath,
      enableSwipe: true,
      swipeHorizontal: false,
      autoSpacing: true,
      pageFling: true,
      pageSnap: true,
      defaultPage: 0,
      onRender: (pages) {
        if (!mounted) return;
        setState(() => _totalPages = pages ?? 0);
      },
      onPageChanged: (page, total) {
        if (!mounted) return;
        setState(() {
          _currentPage = page ?? 0;
          _totalPages = total ?? _totalPages;
        });
      },
      onError: (error) {
        if (!mounted) return;
        setState(() => _error = error.toString());
      },
      onPageError: (page, error) {
        if (!mounted) return;
        setState(() => _error = '第 ${(page ?? 0) + 1} 頁：$error');
      },
    );
  }

  Widget _buildMessage(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (_fileExists) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _share,
                icon: const Icon(Icons.share),
                label: const Text('分享 PDF'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
