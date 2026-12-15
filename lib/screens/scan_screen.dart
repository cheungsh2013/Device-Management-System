import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project.dart';
import '../view_models/device_view_model.dart';
import 'barcode_scanner_screen.dart';
import 'edit_device_screen.dart';

class ScanScreen extends ConsumerStatefulWidget {
  final Project project;

  const ScanScreen({super.key, required this.project});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  bool _isScanning = false;
  String? _scannedSN;
  String? _error;

  Future<void> _startScan() async {
    if (_isScanning) return;
    setState(() {
      _isScanning = true;
      _error = null;
    });

    try {
      final barcodeScanRes = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
      );
      if (!mounted) return;

      final sn = barcodeScanRes?.trim() ?? '';
      if (sn.isEmpty) return; // User cancelled the scanner.

      setState(() => _scannedSN = sn);

      final device = await ref
          .read(deviceViewModelProvider.notifier)
          .findDeviceBySN(sn, projectId: widget.project.id);
      if (!mounted) return;

      if (device == null) {
        setState(() => _error = '喺「${widget.project.name}」找不到序列號為 $sn 的設備');
        return;
      }

      // There is no '/device' named route; go straight to the existing
      // device detail/edit screen (same target as tapping a list item).
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => EditDeviceScreen(
            deviceId: device.id,
            device: device,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '掃描失敗: $e');
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('掃描設備 · ${widget.project.name}'),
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
