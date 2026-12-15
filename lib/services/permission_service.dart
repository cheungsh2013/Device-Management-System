import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// 權限請求：邊個功能用邊個權限，唔好一嚟就要齊相機+照片。
///
/// 拍照只需要相機權限；揀相只需要照片/儲存權限。
/// 永久拒絕時會俾用戶去系統設定，返嚟之後自動重新檢查，
/// caller 嘅 await 會等到用戶返嚟先完成，之後可以即刻繼續原本動作。
class PermissionService {
  /// 請求相機權限（拍照用，唔需要照片權限）。
  static Future<bool> requestCameraPermission(BuildContext context) {
    return _requestPermission(
      Permission.camera,
      '相機權限',
      '需要相機權限來拍攝照片',
      context,
    );
  }

  /// 請求照片權限（相簿揀相用，唔需要相機權限）。
  ///
  /// Android 13+ 用照片權限，舊版用儲存權限；
  /// iOS 相簿揀相用系統 picker，唔需要權限。
  static Future<bool> requestPhotosPermission(BuildContext context) async {
    final permission = await _photosPermission();
    if (permission == null) return true;
    if (!context.mounted) return false;
    return _requestPermission(
      permission,
      '照片權限',
      '需要照片權限來從相簿選擇圖片',
      context,
    );
  }

  /// 只檢查相機權限狀態，唔彈任何對話框（例如由設定返嚟時重新檢查）。
  static Future<bool> hasCameraPermission() async {
    final status = await Permission.camera.status;
    return status.isGranted || status.isLimited;
  }

  /// 只檢查照片權限狀態，唔彈任何對話框。
  static Future<bool> hasPhotosPermission() async {
    final permission = await _photosPermission();
    if (permission == null) return true;
    final status = await permission.status;
    return status.isGranted || status.isLimited;
  }

  /// 開系統設定頁俾用戶手動授權。
  static Future<bool> openSettings() => openAppSettings();

  /// 相機同照片權限都要（保留俾真係兩個都要嘅功能；一般功能請用上面
  /// 分開嘅 request，唔好因為其中一個未授權就用唔到另一個）。
  static Future<bool> requestAllPermissions(BuildContext context) async {
    final camera = await requestCameraPermission(context);
    if (!context.mounted) return false;
    final photos = await requestPhotosPermission(context);
    return camera && photos;
  }

  static int? _androidSdkInt;

  static Future<Permission?> _photosPermission() async {
    if (!Platform.isAndroid) return null;
    _androidSdkInt ??= (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    // Android 13 (API 33) 起相片改用 READ_MEDIA_IMAGES，
    // 之前係 READ_EXTERNAL_STORAGE。
    return _androidSdkInt! >= 33 ? Permission.photos : Permission.storage;
  }

  static Future<bool> _requestPermission(
    Permission permission,
    String permissionName,
    String rationale,
    BuildContext context,
  ) async {
    try {
      var status = await permission.status;
      if (status.isGranted || status.isLimited) return true;

      if (status.isDenied) {
        // 直接彈系統授權對話框，唔使先彈一層自家對話框。
        status = await permission.request();
        if (status.isGranted || status.isLimited) return true;
      }

      if (status.isPermanentlyDenied || status.isRestricted) {
        if (!context.mounted) return false;
        final shouldOpenSettings = await _showPermissionDialog(
          context,
          '$permissionName已被拒絕',
          '$rationale，請在設置中啟用。',
        );
        if (!shouldOpenSettings) return false;
        // 等用戶由設定返嚟先重新檢查，唔好開完設定即刻查（一定仲係拒絕）。
        await _openSettingsAndWaitForResume();
        status = await permission.status;
        return status.isGranted || status.isLimited;
      }

      return false;
    } catch (e) {
      debugPrint('請求$permissionName時出錯: $e');
      return false;
    }
  }

  /// 開系統設定，並等 app 返到前景（用戶由設定返嚟）先完成。
  static Future<void> _openSettingsAndWaitForResume() async {
    final resumed = Completer<void>();
    final observer = _ResumeObserver(resumed);
    WidgetsBinding.instance.addObserver(observer);
    try {
      final opened = await openAppSettings();
      if (!opened) return;
      // 用戶可能喺設定停留好耐，俾足時間；超時就照樣重新檢查一次。
      await resumed.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () {},
      );
      // 返到前景後俾系統少少時間更新權限狀態。
      await Future<void>.delayed(const Duration(milliseconds: 300));
    } finally {
      WidgetsBinding.instance.removeObserver(observer);
    }
  }

  static Future<bool> _showPermissionDialog(
    BuildContext context,
    String title,
    String message,
  ) async {
    if (!context.mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('去設定'),
              ),
            ],
          ),
        ) ??
        false;
  }
}

class _ResumeObserver extends WidgetsBindingObserver {
  _ResumeObserver(this._resumed);

  final Completer<void> _resumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_resumed.isCompleted) {
      _resumed.complete();
    }
  }
}
