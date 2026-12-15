import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'screens/welcome_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/project_list_screen.dart';
import 'adapters/hive_adapters.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/screens/form_config_screen.dart';
import 'package:device_management_new/screens/ocr_screen.dart';
import 'package:device_management_new/services/pdf_service.dart';
import 'package:device_management_new/services/permission_handler_widget.dart';
import 'firebase_options.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  print('開始應用程序初始化...');

  // 準備應用圖標
  if (kDebugMode && !Platform.isAndroid && !Platform.isIOS) {
    try {
      // 嘗試直接複製圖標
      final success = await copyIconFromAssets();
      if (success) {
        print('應用圖標準備完成');
      } else {
        print('應用圖標準備失敗，將使用默認圖標');
      }
    } catch (e) {
      print('處理應用圖標時發生錯誤: $e');
    }
  }

  try {
    print('開始初始化 Hive...');
    // 只初始化一次 Hive
    await Hive.initFlutter();

    // 註冊 Hive 適配器
    print('註冊 Hive 適配器...');
    await registerAdapters();

    // 初始化默認表單配置
    print('初始化默認表單配置...');
    final formConfigBox = await Hive.openBox<FormConfiguration>('formConfig');
    if (!formConfigBox.containsKey('default')) {
      print('創建默認表單配置...');
      final defaultConfig = FormConfiguration(
        fields: [
          FormFieldConfig(
            id: 'photo',
            name: '照片',
            order: 0,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.photo,
          ),
          FormFieldConfig(
            id: 'name',
            name: '設備名稱',
            order: 1,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'model',
            name: '型號',
            order: 2,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'serialNumber',
            name: 'SN碼',
            order: 3,
            isRequired: false,
            isVisible: true,
            type: FormFieldType.text,
          ),
          FormFieldConfig(
            id: 'deviceType',
            name: '設備類型',
            order: 4,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.dropdown,
          ),
          FormFieldConfig(
            id: 'deviceStatus',
            name: '設備狀態',
            order: 5,
            isRequired: true,
            isVisible: true,
            type: FormFieldType.status,
          ),
        ],
      );
      await formConfigBox.put('default', defaultConfig);
      print('默認表單配置已創建');
    }

    // 初始化 Firebase
    try {
      print('初始化 Firebase...');
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      print('Firebase 初始化完成');
    } catch (e, stackTrace) {
      print('Firebase 初始化錯誤: $e');
      print('錯誤堆棧: $stackTrace');
    }

    // 預加載PDF中文字體資源
    try {
      print('預加載PDF中文字體資源...');
      await PdfService.initChineseFontResource();
      print('PDF中文字體資源預加載完成');
    } catch (e) {
      print('PDF中文字體資源預加載失敗: $e');
    }

    print('應用程序初始化完成，啟動應用...');
  } catch (e, stackTrace) {
    print('應用程序初始化過程中發生錯誤: $e');
    print('錯誤堆棧: $stackTrace');
  }

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '設備管理系統',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF007AFF), // Apple 藍色
          brightness: Brightness.light,
        ),
        fontFamily: '.SF Pro Text', // Apple San Francisco 字體
        scaffoldBackgroundColor: const Color(0xFFF2F2F7), // Apple 背景色
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF2F2F7),
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Color(0xFF007AFF)),
          titleTextStyle: TextStyle(
            color: Color(0xFF000000),
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF007AFF),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            minimumSize: const Size(double.infinity, 44),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE5E5EA), width: 1),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF007AFF),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 16,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFEBEBF0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF007AFF), width: 1),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
      home: const PermissionHandler(child: WelcomeScreen()),
      routes: {
        '/form-config': (context) => const FormConfigScreen(),
        '/ocr': (context) => const OCRScreen(),
        '/scan': (context) => const ProjectListScreen(scanMode: true),
        '/notes': (context) => const NotesScreen(),
        // No '/device' route: scan lookup pushes EditDeviceScreen directly.
      },
    );
  }
}

class SimpleTestScreen extends StatelessWidget {
  const SimpleTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('測試界面'),
        backgroundColor: Colors.blue.shade100,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.phone_android, size: 100, color: Colors.blue),
            const SizedBox(height: 30),
            const Text(
              '測試應用',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Text(
              '當前時間: ${DateTime.now().toString()}',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 40),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('按鈕點擊成功！')),
                );
              },
              child: const Text('點擊我', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }
}
