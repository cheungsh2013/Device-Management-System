import 'package:flutter/material.dart';
import 'barcode_scanner_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../view_models/device_view_model.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  bool _isScanning = false;
  String? _scannedSN;
  String? _error;

  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
      _error = null;
    });

    try {
      final barcodeScanRes = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
      );

      if (barcodeScanRes != null && barcodeScanRes.isNotEmpty) {
        setState(() {
          _scannedSN = barcodeScanRes;
        });

        final device = await ref.read(deviceViewModelProvider.notifier)
            .findDeviceBySN(barcodeScanRes);

        if (device == null) {
          setState(() {
            _error = '找不到設備';
          });
        } else {
          if (!mounted) return;
          Navigator.pushNamed(context, '/device', arguments: device);
        }
      }
    } catch (e) {
      setState(() {
        _error = '掃描失敗: $e';
      });
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('掃描設備'),
      ),
      body: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          if (_scannedSN != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('掃描到序列號: $_scannedSN'),
            ),
          Expanded(
            child: Center(
              child: _isScanning
                  ? const CircularProgressIndicator()
                  : const Text('點擊下方按鈕開始掃描'),
            ),
          ),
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
        ],
      ),
    );
  }
} 