import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'screens/welcome_screen.dart';  // 導入新的AppIcon組件

/// 用於生成應用圖標的工具類
class AppIconGenerator {
  /// 創建應用圖標並保存到文件
  static Future<void> generateAndSaveAppIcon() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final tempDir = Directory('${directory.path}/temp_icons');
      
      // 確保臨時目錄存在
      if (!await tempDir.exists()) {
        await tempDir.create(recursive: true);
      }
      
      final appIconPath = '${tempDir.path}/app_icon.png';
      final foregroundIconPath = '${tempDir.path}/app_icon_foreground.png';
      final splashIconPath = '${tempDir.path}/splash_icon.png';
      
      // 獲取項目目錄
      final currentDir = Directory.current;
      print('當前目錄: ${currentDir.path}');
      
      // 確保assets目錄存在
      final assetsDir = Directory('${currentDir.path}/assets');
      if (!await assetsDir.exists()) {
        await assetsDir.create(recursive: true);
      }
      
      print('資產目錄: ${assetsDir.path}');
      
      // 設置最終保存路徑
      final finalAppIconPath = '${assetsDir.path}/app_icon.png';
      final finalForegroundIconPath = '${assetsDir.path}/app_icon_foreground.png';
      final finalSplashIconPath = '${assetsDir.path}/splash_icon.png';
      
      // 生成完整圖標
      await _generateIconFromAppIcon(appIconPath, withBackground: true);
      
      // 生成前景圖標 (僅適配型圖標的前景部分)
      await _generateIconFromAppIcon(foregroundIconPath, withBackground: false);
      
      // 生成啟動圖標
      await _generateSplashIconFromAppIcon(splashIconPath);
      
      // 複製到應用目錄
      await File(appIconPath).copy(finalAppIconPath);
      await File(foregroundIconPath).copy(finalForegroundIconPath);
      await File(splashIconPath).copy(finalSplashIconPath);
      
      print('應用圖標已生成:');
      print('完整圖標: $finalAppIconPath');
      print('前景圖標: $finalForegroundIconPath');
      print('啟動圖標: $finalSplashIconPath');
    } catch (e) {
      print('生成應用圖標時發生錯誤: $e');
      rethrow;  // 重新拋出異常以便調用者可以處理
    }
  }

  /// 使用AppIcon組件生成圖標
  static Future<void> _generateIconFromAppIcon(String path, {required bool withBackground}) async {
    // 使用AppIcon組件，大小設置為1024確保高清
    final size = withBackground ? 1024.0 : 768.0;
    final iconSize = size * 0.4;
    final indicatorSize = size * 0.12;
    
    final iconWidget = RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: withBackground 
            ? AppIcon(size: size, iconSize: iconSize, indicatorSize: indicatorSize) 
            : _buildForegroundOnly(size, iconSize, indicatorSize)
      ),
    );

    await _saveWidgetToFile(iconWidget, path, Size(size, size));
  }
  
  /// 僅構建前景部分（適用於自適應圖標）
  static Widget _buildForegroundOnly(double size, double iconSize, double indicatorSize) {
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: SizedBox(
          width: size * 0.85,
          height: size * 0.85,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 藍色背景圓形
              Container(
                width: size * 0.8,
                height: size * 0.8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF007AFF), // 淺藍色
                      Color(0xFF0050C8), // 深藍色
                    ],
                  ),
                ),
              ),
              
              // 設備圖標
              Icon(
                CupertinoIcons.device_laptop,
                size: iconSize,
                color: Colors.white,
              ),
              
              // 狀態指示點
              Positioned(
                top: size * 0.25,
                right: size * 0.23,
                child: Container(
                  width: indicatorSize,
                  height: indicatorSize,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CD964), // 綠色
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: indicatorSize * 0.17,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 生成啟動圖標 (更大尺寸)
  static Future<void> _generateSplashIconFromAppIcon(String path) async {
    // 創建一個全尺寸的控件 (啟動圖標通常需要更大尺寸)
    final size = 1500.0; // 更大的尺寸，確保在高分辨率設備上顯示清晰
    final iconSize = size * 0.45;
    final indicatorSize = size * 0.12;
    
    final iconWidget = RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: AppIcon(
            size: size * 0.8, 
            iconSize: iconSize, 
            indicatorSize: indicatorSize
          ),
        ),
      ),
    );

    await _saveWidgetToFile(iconWidget, path, Size(size, size));
  }

  /// 將Widget保存為圖片 - 使用新版Flutter API
  static Future<void> _saveWidgetToFile(Widget widget, String path, Size size) async {
    final renderObject = _RenderToImageObject(widget, size);
    final image = await renderObject.capture();
    
    if (image != null) {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        final buffer = byteData.buffer.asUint8List();
        final file = File(path);
        await file.writeAsBytes(buffer);
      }
    }
  }
}

/// 渲染到圖像的輔助類
class _RenderToImageObject {
  final Widget widget;
  final Size size;

  _RenderToImageObject(this.widget, this.size);

  Future<ui.Image?> capture() async {
    final RenderRepaintBoundary boundary = RenderRepaintBoundary();
    
    // 創建並布局元素
    final BuildOwner buildOwner = BuildOwner();
    final RenderObjectToWidgetElement<RenderBox> element = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: widget,
    ).attachToRenderTree(buildOwner);
    
    try {
      // 佈局階段
      buildOwner.buildScope(element);
      boundary.layout(BoxConstraints.tight(size));
      buildOwner.buildScope(element);
      buildOwner.finalizeTree();
      
      // 獲取圖像
      return await boundary.toImage(pixelRatio: 1.0);
    } catch (e) {
      print('渲染圖像時發生錯誤: $e');
      return null;
    }
  }
} 