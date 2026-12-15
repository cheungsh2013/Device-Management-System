import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> with WidgetsBindingObserver {
  MobileScannerController? controller;
  String? _scannedCode;
  bool _isScanning = true;
  String? _selectedImagePath;
  final GlobalKey _imageKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    } else if (state == AppLifecycleState.paused) {
      controller?.dispose();
      controller = null;
    }
  }

  Future<void> _initializeCamera() async {
    try {
      if (controller != null) {
        controller?.dispose();
        controller = null;
      }
      
      controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: false,
        formats: [BarcodeFormat.all],
      );

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('初始化相機時發生錯誤: $e')),
        );
      }
    }
  }

  Future<void> _scanFromImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100, // 使用最高品質
      );
      
      if (pickedFile == null) return;

      setState(() {
        _selectedImagePath = pickedFile.path;
        _isScanning = false;
      });

      // 創建新的掃描器控制器用於圖片掃描
      final imageScannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: [
          BarcodeFormat.qrCode,
          BarcodeFormat.code128,
          BarcodeFormat.code39,
          BarcodeFormat.ean8,
          BarcodeFormat.ean13,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
        ],
        returnImage: true,
      );
      
      try {
        // 開始分析圖片
        final result = await imageScannerController.analyzeImage(pickedFile.path);
        
        if (!mounted) return;
        
        if (result == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('無法分析圖片')),
          );
          return;
        }

        // 監聽條碼檢測結果
        bool hasProcessedResult = false;
        final subscription = imageScannerController.barcodes.listen(
          (capture) {
            if (!mounted || hasProcessedResult) return;
            
            final barcodes = capture.barcodes;
            if (barcodes.isEmpty) return;

            hasProcessedResult = true;
            
            if (barcodes.length > 1) {
              // 如果檢測到多個條碼，讓用戶選擇
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (context) => AlertDialog(
                  title: const Text('選擇條碼'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: barcodes.map((barcode) => 
                        ListTile(
                          title: Text(barcode.rawValue ?? '未知條碼'),
                          subtitle: Text('類型: ${barcode.format.name}'),
                          onTap: () {
                            setState(() {
                              _scannedCode = barcode.rawValue;
                            });
                            Navigator.pop(context);
                          },
                        ),
                      ).toList(),
                    ),
                  ),
                ),
              );
            } else {
              // 如果只有一個條碼，直接顯示
              final barcode = barcodes.first;
              if (barcode.rawValue != null) {
                setState(() {
                  _scannedCode = barcode.rawValue;
                });
                print('檢測到條碼: ${barcode.rawValue} (${barcode.format.name})');
              }
            }
          },
          onError: (error) {
            if (!mounted) return;
            print('掃描錯誤: $error');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('條碼掃描錯誤: $error')),
            );
          },
          cancelOnError: true,
        );

        // 等待一段時間，如果沒有檢測到條碼就顯示提示
        await Future.delayed(const Duration(seconds: 5));
        
        if (mounted && !hasProcessedResult) {
          print('未檢測到條碼');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未在圖片中檢測到條碼')),
          );
        }

        // 取消訂閱
        await subscription.cancel();

      } finally {
        // 確保釋放掃描器控制器資源
        imageScannerController.dispose();
      }
    } catch (e) {
      if (!mounted) return;
      print('掃描錯誤: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('掃描圖片時發生錯誤: $e')),
      );
    }
  }

  Widget _buildImagePreview() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Image.file(
              File(_selectedImagePath!),
              key: _imageKey,
              fit: BoxFit.contain,
            ),
          ),
        ),
        if (_scannedCode != null)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '掃描到條碼:',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _scannedCode!,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _scannedCode != null
                      ? () => Navigator.pop(context, _scannedCode)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    '使用此條碼',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedImagePath = null;
                    _scannedCode = null;
                    _isScanning = true;
                  });
                },
                child: const Text(
                  '重新掃描',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.blue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('掃描條碼'),
        actions: [
          // 從圖片掃描按鈕
          IconButton(
            icon: const Icon(Icons.image),
            onPressed: _scanFromImage,
            tooltip: '從圖片掃描',
          ),
          if (_selectedImagePath == null && controller != null) ...[
            // 閃光燈按鈕
            IconButton(
              icon: ValueListenableBuilder<MobileScannerState>(
                valueListenable: controller!,
                builder: (context, state, child) {
                  switch (state.torchState) {
                    case TorchState.off:
                      return const Icon(Icons.flash_off);
                    case TorchState.on:
                      return const Icon(Icons.flash_on);
                    case TorchState.auto:
                      return const Icon(Icons.flash_auto);
                    case TorchState.unavailable:
                      return const Icon(Icons.flash_off);
                  }
                },
              ),
              onPressed: () => controller?.toggleTorch(),
            ),
            // 切換相機按鈕
            IconButton(
              icon: const Icon(Icons.cameraswitch),
              onPressed: () => controller?.switchCamera(),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _selectedImagePath != null
                ? _buildImagePreview()
                : _isScanning
                    ? MobileScanner(
                        controller: controller!,
                        onDetect: (capture) {
                          if (!mounted) return;
                          
                          final List<Barcode> barcodes = capture.barcodes;
                          if (barcodes.isEmpty) return;

                          if (barcodes.length > 1) {
                            // 如果檢測到多個條碼，讓用戶選擇
                            showDialog<void>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('選擇條碼'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: barcodes.map((barcode) => 
                                      ListTile(
                                        title: Text(barcode.rawValue ?? '未知條碼'),
                                        onTap: () {
                                          setState(() {
                                            _scannedCode = barcode.rawValue;
                                            _isScanning = false;
                                          });
                                          Navigator.pop(context);
                                        },
                                      ),
                                    ).toList(),
                                  ),
                                ),
                              ),
                            );
                          } else {
                            // 如果只有一個條碼，直接顯示
                            final barcode = barcodes.first;
                            if (barcode.rawValue != null) {
                              setState(() {
                                _scannedCode = barcode.rawValue;
                                _isScanning = false;
                              });
                            }
                          }
                        },
                      )
                    : Center(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: const BoxDecoration(
                                          color: Colors.green,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              '掃描到條碼:',
                                              style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _scannedCode ?? '',
                                              style: const TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.pop(context, _scannedCode);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    '使用此條碼',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16.0),
                              child: TextButton(
                                onPressed: () {
                                  setState(() {
                                    _isScanning = true;
                                    _scannedCode = null;
                                  });
                                },
                                child: const Text(
                                  '重新掃描',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.blue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
} 