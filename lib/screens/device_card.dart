import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../models/device.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';
import '../services/dropdown_options.dart';
import '../widgets/device_option_visuals.dart';

class DeviceCard extends StatelessWidget {
  final Device device;
  final VoidCallback onTap;

  const DeviceCard({super.key, required this.device, required this.onTap});

  // 自訂類型/狀態值（dynamicFields）優先，冇先用 enum 預設標籤
  String get _typeLabel =>
      device.dynamicFields?['deviceType'] ?? deviceTypeOptionLabel(device.type);
  String get _statusLabel =>
      device.dynamicFields?['deviceStatus'] ??
      deviceStatusOptionLabel(device.status);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 左側圖標與設備類型
              SizedBox(
                width: 65,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color:
                            cardTypeVisual(_typeLabel).color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _buildPhotoOrIcon(),
                    ),
                    const SizedBox(height: 4),
                    // 設備類型標籤
                    Text(
                      _typeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        color: cardTypeVisual(_typeLabel).color,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // 中間內容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 設備名稱
                    Text(
                      device.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // 序列號
                    Row(
                      children: [
                        const Text(
                          'SN: ',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          device.serialNumber,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // 型號
                    Row(
                      children: [
                        const Text(
                          'Model: ',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          device.deviceModel,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 右側狀態標籤
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Transform.translate(
                    offset: const Offset(0, -14), // 向上偏移14個單位
                    child: DeviceStatusChip(label: _statusLabel),
                  ),
                  const SizedBox(height: 12),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 16,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 有相片而且檔案仲喺度就顯示相片縮圖；冇相、檔案唔見咗或者讀唔到
  /// （例如匯入嘅相片路徑係另一部機嘅）就顯示類型圖標，唔好出紅色錯誤畫面。
  Widget _buildPhotoOrIcon() {
    final photoPath = device.photoPath?.trim();
    if (photoPath != null && photoPath.isNotEmpty) {
      final file = File(photoPath);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            file,
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _buildTypeIcon(),
          ),
        );
      }
    }
    return _buildTypeIcon();
  }

  Widget _buildTypeIcon() {
    final v = cardTypeVisual(_typeLabel);
    final icon = Icon(v.icon, color: v.color, size: 26);
    return Center(
      child: _typeLabel.trim() == '八達通機'
          ? Transform.rotate(
              angle: -10 * 3.14159 / 180, // 負10度，轉換為弧度
              child: icon,
            )
          : icon,
    );
  }

}
