import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/device.dart';
import 'pdf_service.dart';
import 'html_report_service.dart';

enum ReportFormat {
  pdf,
  html
}

class ReportService {
  /// 導出設備報告
  static Future<String?> exportDevicesReport({
    required List<Device> devices,
    required ReportFormat format,
    bool shareAfterExport = false,
    BuildContext? context,
  }) async {
    if (devices.isEmpty) {
      print('沒有設備數據，無法生成報告');
      return null;
    }
    
    try {
      late String filePath;
      late String formatName;
      
      print('開始導出${format == ReportFormat.pdf ? 'PDF' : 'HTML'}報告');
      
      // 根據格式選擇不同的導出服務
      if (format == ReportFormat.pdf) {
        formatName = 'PDF';
        final result = await PdfService().exportDevices(devices);
        if (!result.isSuccess) {
          print('PDF導出失敗: ${result.error}');
          throw Exception(result.error);
        }
        filePath = result.data!.path;
        print('PDF報告已生成: $filePath');
      } else {
        formatName = 'HTML';
        filePath = await HtmlReportService.exportDevicesToHtml(devices);
        print('HTML報告已生成: $filePath');
      }
      
      // 驗證文件是否存在
      final file = File(filePath);
      if (!await file.exists()) {
        print('生成的報告文件不存在: $filePath');
        throw Exception('報告文件生成後不存在');
      }
      
      if (shareAfterExport && context != null) {
        await _shareFile(filePath, formatName, context);
      }
      
      return filePath;
    } catch (e) {
      print('導出報告過程中發生錯誤: $e');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('導出報告失敗: $e')),
        );
      }
      return null;
    }
  }
  
  /// 打開報告文件
  static Future<bool> openReport(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        print('報告文件不存在: $filePath');
        return false;
      }
      
      print('嘗試打開文件: $filePath');
      
      // 檢查文件類型
      final isHtml = filePath.toLowerCase().endsWith('.html');
      final isPdf = filePath.toLowerCase().endsWith('.pdf');
      
      // 嘗試使用URL啟動器打開
      try {
        // 創建正確的URI
        final uri = Uri.file(filePath);
        print('文件URI: $uri');
        
        if (await canLaunchUrl(uri)) {
          // 對於HTML文件強制使用外部瀏覽器
          final LaunchMode mode = isHtml 
              ? LaunchMode.externalApplication 
              : LaunchMode.platformDefault;
              
          print('使用模式打開: $mode');
          
          await launchUrl(
            uri,
            mode: mode,
            webViewConfiguration: isHtml 
                ? const WebViewConfiguration(enableJavaScript: true)
                : const WebViewConfiguration(),
          );
          
          return true;
        }
      } catch (e) {
        print('URL啟動器發生錯誤: $e，嘗試備用方法');
      }
      
      // 備用方法: 使用分享菜單打開
      print('嘗試使用分享菜單打開文件');
      
      final xFile = XFile(filePath);
      final String mimeType = isHtml ? 'text/html' : (isPdf ? 'application/pdf' : '*/*');
      final String subject = isHtml ? 'HTML報告' : (isPdf ? 'PDF報告' : '設備報告');
      
      await Share.shareXFiles(
        [xFile], 
        subject: subject,
        text: '請選擇應用打開此${isHtml ? 'HTML' : (isPdf ? 'PDF' : '')}報告',
      );
      
      // 由於我們觸發了分享，所以返回true
      return true;
    } catch (e) {
      print('打開報告時出錯: $e');
      return false;
    }
  }
  
  /// 分享報告文件
  static Future<void> _shareFile(String filePath, String formatName, BuildContext context) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        print('要分享的文件不存在: $filePath');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('要分享的文件不存在')),
        );
        return;
      }
      
      final fileName = filePath.split('/').last;
      final xFile = XFile(filePath);
      
      print('準備分享文件: $filePath');
      // 分享文件
      await Share.shareXFiles(
        [xFile],
        text: '設備報告 ($formatName)',
        subject: fileName,
      );
      print('文件分享完成');
    } catch (e) {
      print('分享文件時出錯: $e');
      
      // 顯示錯誤提示
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('分享文件失敗: $e')),
        );
      }
    }
  }
} 