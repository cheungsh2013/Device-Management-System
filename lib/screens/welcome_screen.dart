import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'project_list_screen.dart';
import 'notes_screen.dart';
import 'report_screen.dart';
import '../services/device_service.dart';
import '../widgets/weather_header.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 從資源複製圖標到應用圖標
Future<bool> copyIconFromAssets() async {
  try {
    // 獲取應用目錄
    final appDir = Directory.current;
    print('應用目錄: ${appDir.path}');

    // 確保assets目錄存在
    final assetsDir = Directory('${appDir.path}/assets');
    if (!await assetsDir.exists()) {
      await assetsDir.create(recursive: true);
    }

    // 圖標路徑
    final targetIconPath = '${assetsDir.path}/app_icon.png';
    final targetForegroundPath = '${assetsDir.path}/app_icon_foreground.png';
    final targetSplashPath = '${assetsDir.path}/splash_icon.png';

    // 使用相對路徑
    const sourceDir = 'assets/icon_templates/';
    try {
      // 將內置資源文件複製到目標位置
      await _copyAssetToFile('${sourceDir}app_icon.png', targetIconPath);
      await _copyAssetToFile(
          '${sourceDir}app_icon_foreground.png', targetForegroundPath);
      await _copyAssetToFile('${sourceDir}splash_icon.png', targetSplashPath);

      print('圖標文件已成功複製到目標位置');
      return true;
    } catch (e) {
      print('嘗試從內置資源複製圖標時出錯: $e');
      // 在此處無需重拋異常，讓我們嘗試下一種方法
    }

    // 如果資源複製失敗，生成新的圖標
    return await generateAndSaveAppIcon();
  } catch (e) {
    print('複製或生成圖標時發生錯誤: $e');
    return false;
  }
}

/// 將asset資源複製到文件
Future<void> _copyAssetToFile(String assetPath, String filePath) async {
  try {
    final data = await rootBundle.load(assetPath);
    final bytes = data.buffer.asUint8List();
    final file = File(filePath);
    await file.writeAsBytes(bytes);
  } catch (e) {
    print('從資源複製到文件時出錯: $e');
    throw Exception('無法從資源加載文件: $assetPath');
  }
}

/// 生成並保存應用圖標到assets目錄
Future<bool> generateAndSaveAppIcon() async {
  try {
    final appIcon = AppIcon(
      size: 1024,
      iconSize: 410,
      indicatorSize: 120,
    );

    // 使用RepaintBoundary包裝圖標以便捕獲
    final iconWidget = RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: appIcon,
      ),
    );

    // 獲取應用文件夾路徑
    final appDir = Directory.current;
    print('應用目錄: ${appDir.path}');

    // 確保assets目錄存在
    final assetsDir = Directory('${appDir.path}/assets');
    if (!await assetsDir.exists()) {
      await assetsDir.create(recursive: true);
    }

    // 圖標保存路徑
    final iconPath = '${assetsDir.path}/app_icon.png';

    // 捕獲圖標為圖像並保存
    final recorder = _WidgetToImageRecorder();
    final image = await recorder.captureImage(iconWidget, Size(1024, 1024));

    if (image != null) {
      await _saveImageToFile(image, iconPath);
      print('圖標已成功保存到: $iconPath');
      return true;
    } else {
      print('無法生成圖標圖像');
      return false;
    }
  } catch (e) {
    print('生成或保存圖標時發生錯誤: $e');
    return false;
  }
}

/// 將圖像保存為文件
Future<void> _saveImageToFile(ui.Image image, String path) async {
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData != null) {
    final buffer = byteData.buffer.asUint8List();
    final file = File(path);
    await file.writeAsBytes(buffer);
  }
}

/// 用於將小部件轉換為圖像的輔助類
class _WidgetToImageRecorder {
  Future<ui.Image?> captureImage(Widget widget, Size size) async {
    // 創建一個邊界以包含小部件
    final RenderRepaintBoundary boundary = RenderRepaintBoundary();

    // 創建並設置布局所有者
    final BuildOwner buildOwner = BuildOwner();
    final element = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: widget,
    ).attachToRenderTree(buildOwner);

    try {
      // 強制佈局並繪製
      buildOwner.buildScope(element);
      boundary.layout(BoxConstraints.tight(size));
      buildOwner.buildScope(element);
      buildOwner.finalizeTree();

      // 捕獲為圖像
      return await boundary.toImage(pixelRatio: 1.0);
    } catch (e) {
      print('渲染圖像時發生錯誤: $e');
      return null;
    }
  }
}

/// 獲取與歡迎頁面一致的圖標設計的Image Widget
Image getAppIconImage({double size = 1024}) {
  return Image(
    image: ResizeImage(
      ExactAssetImage('assets/app_icon.png'),
      width: size.toInt(),
      height: size.toInt(),
    ),
    width: size,
    height: size,
  );
}

/// 提供應用程序圖標組件，方便其他地方復用
class AppIcon extends StatelessWidget {
  final double size;
  final double iconSize;
  final double indicatorSize;

  const AppIcon({
    super.key,
    this.size = 110.0,
    this.iconSize = 40.0,
    this.indicatorSize = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.09),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 藍色背景圓形
          Container(
            width: size * 0.73,
            height: size * 0.73,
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

          // 添加一個小的狀態指示點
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
    );
  }
}

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _isExpanded = false;
  final GlobalKey _heroKey = GlobalKey();
  String _version = '';
  String _buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _isExpanded = true;
      });
    });
  }

  Future<void> _loadAppInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _version = packageInfo.version;
      _buildNumber = packageInfo.buildNumber;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          _buildBackgroundDecoration(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Hero(
                        tag: 'appTitle',
                        key: _heroKey,
                        child: Text(
                          '設備管理系統',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '輕鬆高效地管理你的設備',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const WeatherHeader(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: _buildMainContentArea(),
                ),
                _buildAppInfo(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundDecoration() {
    return Stack(
      children: [
        Positioned(
          right: -100,
          top: -100,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          left: -80,
          bottom: 100,
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainContentArea() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      transform: Matrix4.translationValues(
        0,
        _isExpanded ? -50 : 0,
        0,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 0.85,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 42),
              mainAxisSpacing: 18,
              crossAxisSpacing: 18,
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              children: [
                _buildFeatureCard(
                  title: '設備管理',
                  description: '添加、編輯和管理設備',
                  icon: Icons.devices,
                  color: Colors.blue,
                  onTap: () => _navigateToDeviceListScreen(),
                ),
                _buildFeatureCard(
                  title: 'OCR 文字識別',
                  description: '相機掃描識別文字',
                  icon: Icons.document_scanner,
                  color: Colors.green,
                  onTap: () => _navigateToOCRScreen(),
                ),
                _buildFeatureCard(
                  title: '掃描設備',
                  description: '掃描 SN 碼查找設備',
                  icon: Icons.qr_code_scanner,
                  color: Colors.orange,
                  onTap: () => _navigateToScanScreen(),
                ),
                _buildFeatureCard(
                  title: '我的筆記',
                  description: '查看和管理筆記',
                  icon: Icons.note_alt_outlined,
                  color: Colors.teal,
                  onTap: () => _navigateToNotesScreen(),
                ),
                _buildFeatureCard(
                  title: '報表統計',
                  description: '查看設備統計數據',
                  icon: Icons.bar_chart,
                  color: Colors.purple,
                  onTap: () => _navigateToReportScreen(),
                ),
                _buildFeatureCard(
                  title: '表單設置',
                  description: '自定義設備表單字段',
                  icon: Icons.tune,
                  color: Colors.indigo,
                  onTap: () => Navigator.pushNamed(context, '/form-config'),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard({
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 500),
      opacity: _isExpanded ? 1.0 : 0.0,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.8, end: 1.0),
        curve: Curves.elasticOut,
        duration: const Duration(milliseconds: 1200),
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: child,
          );
        },
        child: Card(
          elevation: 2,
          margin: const EdgeInsets.all(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: color,
                      size: 56,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      width: double.infinity,
      alignment: Alignment.center,
      child: Text(
        '版本 $_version ($_buildNumber) © ${DateTime.now().year} 設備管理系統 Powered by saimedia',
        style: TextStyle(
          fontSize: 11,
          color: Colors.grey[500],
          fontWeight: FontWeight.w300,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  void _navigateToDeviceListScreen() {
    // 先入 Project 列表，揀咗舖頭先入嗰間嘅設備列表
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ProjectListScreen(),
      ),
    );
  }

  void _navigateToScanScreen() {
    // 掃描都先揀 Project，只喺嗰間舖頭入面搵設備
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ProjectListScreen(scanMode: true),
      ),
    );
  }

  void _navigateToNotesScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NotesScreen()),
    );
  }

  Future<void> _navigateToReportScreen() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final result = await DeviceService().getDevices();
      if (!mounted) return;
      final devices = result.data ?? [];
      if (result.error != null) {
        messenger.showSnackBar(
          SnackBar(content: Text('載入設備失敗: ${result.error}')),
        );
        return;
      }
      if (devices.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('暫無設備數據，未能生成報表')),
        );
        return;
      }
      await navigator.push(
        MaterialPageRoute(
          builder: (context) => ReportScreen(devices: devices),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('載入設備失敗: $e')),
      );
    }
  }

  void _navigateToOCRScreen() {
    Navigator.pushNamed(context, '/ocr');
  }
}
