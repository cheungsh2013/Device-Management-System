import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'dart:io';

class PdfViewerScreen extends StatelessWidget {
  final String filePath;

  const PdfViewerScreen({
    Key? key,
    required this.filePath,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF 預覽'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () async {
              try {
                await Share.shareXFiles(
                  [XFile(filePath)],
                  text: '設備清單 PDF',
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('分享失敗: $e')),
                );
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.picture_as_pdf,
              size: 100,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              'PDF 文件已生成',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              '文件大小: ${(File(filePath).lengthSync() / 1024).toStringAsFixed(1)} KB',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                try {
                  await Share.shareXFiles(
                    [XFile(filePath)],
                    text: '設備清單 PDF',
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('分享失敗: $e')),
                  );
                }
              },
              icon: const Icon(Icons.share),
              label: const Text('分享 PDF'),
            ),
          ],
        ),
      ),
    );
  }
} 