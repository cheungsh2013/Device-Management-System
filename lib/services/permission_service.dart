import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  /// 檢查並請求應用所需的所有權限
  static Future<bool> requestAllPermissions(BuildContext context) async {
    try {
      print('檢查所需權限...');
      
      // 檢查相機權限
      bool cameraPermission = await requestCameraPermission(context);
      if (!cameraPermission) {
        print('相機權限被拒絕');
        return false;
      }
      
      // 檢查照片權限
      bool photosPermission = await requestPhotosPermission(context);
      if (!photosPermission) {
        print('照片權限被拒絕');
        return false;
      }
      
      return true;
    } catch (e) {
      print('請求權限時出錯: $e');
      return false;
    }
  }
  
  /// 請求相機權限
  static Future<bool> requestCameraPermission(BuildContext context) async {
    return await _requestPermission(
      Permission.camera,
      '相機權限',
      '需要相機權限來拍攝設備照片',
      context
    );
  }
  
  /// 請求照片權限
  static Future<bool> requestPhotosPermission(BuildContext context) async {
    if (Platform.isAndroid) {
      return await _requestPermission(
        Permission.photos,
        '照片權限',
        '需要訪問照片權限來管理設備圖片',
        context
      );
    }
    return true;
  }
  
  /// 請求單個權限的通用方法
  static Future<bool> _requestPermission(
    Permission permission,
    String permissionName,
    String rationale,
    BuildContext context
  ) async {
    try {
      PermissionStatus status = await permission.status;
      
      if (status.isGranted) {
        print('$permissionName 已授權');
        return true;
      }
      
      if (status.isPermanentlyDenied) {
        print('$permissionName 被永久拒絕');
        bool shouldOpenSettings = await _showPermissionDialog(
          context, 
          '$permissionName已被拒絕',
          '$rationale，請在設置中啟用。'
        );
        
        if (shouldOpenSettings) {
          await openAppSettings();
          // 重新檢查權限狀態
          status = await permission.status;
          return status.isGranted;
        }
        return false;
      }
      
      if (status.isDenied) {
        print('請求$permissionName...');
        bool shouldRequest = await _showPermissionDialog(
          context,
          '需要$permissionName',
          rationale
        );
        
        if (shouldRequest) {
          status = await permission.request();
          return status.isGranted;
        }
        return false;
      }
      
      // 對於受限狀態，也顯示提示
      if (status.isRestricted || status.isLimited) {
        print('$permissionName 受限');
        bool shouldOpenSettings = await _showPermissionDialog(
          context, 
          '$permissionName受限',
          '$rationale，請在設置中啟用完整權限。'
        );
        
        if (shouldOpenSettings) {
          await openAppSettings();
          // 重新檢查權限狀態
          status = await permission.status;
          return status.isGranted || status.isLimited;
        }
        return status.isLimited; // 有限的權限也可以接受
      }
      
      return false;
    } catch (e) {
      print('請求$permissionName時出錯: $e');
      return false;
    }
  }
  
  /// 顯示權限請求對話框
  static Future<bool> _showPermissionDialog(
    BuildContext context, 
    String title, 
    String message
  ) async {
    if (context.mounted) {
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
              child: const Text('確定'),
            ),
          ],
        ),
      ) ?? false;
    }
    return false;
  }
} 