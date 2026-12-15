import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../models/device.dart';
import '../models/device_type.dart';
import '../models/device_status.dart';

class DeviceCard extends StatelessWidget {
  final Device device;
  final VoidCallback onTap;

  const DeviceCard({Key? key, required this.device, required this.onTap}) : super(key: key);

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
                        color: _getTypeColor(device.type).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: device.type == DeviceType.octopus
                          ? Transform.rotate(
                              angle: -10 * 3.14159 / 180, // 負10度，轉換為弧度
                              child: Icon(
                                _getTypeIcon(device.type),
                                color: _getTypeColor(device.type),
                                size: 26,
                              ),
                            )
                          : Icon(
                              _getTypeIcon(device.type),
                              color: _getTypeColor(device.type),
                              size: 26,
                            ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    // 設備類型標籤
                    Text(
                      _getTypeLabel(device.type),
                      style: TextStyle(
                        fontSize: 11,
                        color: _getTypeColor(device.type),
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
                    child: _buildStatusLabel(device.status),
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

  IconData _getTypeIcon(DeviceType type) {
    switch (type) {
      case DeviceType.computer:
        return Icons.computer;
      case DeviceType.printer:
        return Icons.print;
      case DeviceType.network:
        return Icons.router;
      case DeviceType.pos:
        return Icons.point_of_sale;
      case DeviceType.creditCard:
        return Icons.credit_card;
      case DeviceType.octopus:
        return Icons.all_inclusive;
      case DeviceType.other:
        return Icons.devices_other;
    }
  }

  Color _getTypeColor(DeviceType type) {
    switch (type) {
      case DeviceType.computer:
        return Colors.blue;
      case DeviceType.printer:
        return Colors.purple;
      case DeviceType.network:
        return Colors.teal;
      case DeviceType.pos:
        return Colors.green;
      case DeviceType.creditCard:
        return Colors.indigo;
      case DeviceType.octopus:
        return Colors.amber;
      case DeviceType.other:
        return Colors.orange;
    }
  }

  String _getTypeLabel(DeviceType type) {
    switch (type) {
      case DeviceType.computer:
        return '電腦';
      case DeviceType.printer:
        return '打印機';
      case DeviceType.network:
        return '網絡設備';
      case DeviceType.pos:
        return '收銀機';
      case DeviceType.creditCard:
        return '信用咭機';
      case DeviceType.octopus:
        return '八達通機';
      case DeviceType.other:
        return '其他';
    }
  }

  Widget _buildStatusLabel(DeviceStatus status) {
    Color bgColor;
    Color textColor;
    String label;
    
    switch (status) {
      case DeviceStatus.active:
        bgColor = const Color(0xFFE1F5EC);
        textColor = const Color(0xFF34C759);
        label = '使用中';
        break;
      case DeviceStatus.keepByBu:
        bgColor = const Color(0xFFF2E5FF);
        textColor = const Color(0xFF6C00F0);
        label = 'Keep By BU';
        break;
      case DeviceStatus.collectByIt:
        bgColor = const Color(0xFFE5FFF0);
        textColor = const Color(0xFF00B347);
        label = 'Collect By IT';
        break;
      case DeviceStatus.writeOff:
        bgColor = const Color(0xFFFFE5E5);
        textColor = const Color(0xFFFF3333);
        label = 'Write-Off';
        break;
      case DeviceStatus.returnToWarehouse:
        bgColor = const Color(0xFFE5F2FF);
        textColor = const Color(0xFF007AFF);
        label = 'Return to warehouse';
        break;
      case DeviceStatus.maintenance:
        bgColor = const Color(0xFFFFF9E5);
        textColor = const Color(0xFFFF9500);
        label = '維修中';
        break;
      case DeviceStatus.inactive:
        bgColor = const Color(0xFFFFEBEB);
        textColor = const Color(0xFFFF3B30);
        label = '未使用';
        break;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: textColor,
          height: 1.0,
        ),
      ),
    );
  }

  Color _getStatusColor(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.active:
        return Colors.green;
      case DeviceStatus.keepByBu:
        return Colors.purple;
      case DeviceStatus.collectByIt:
        return Colors.brown;
      case DeviceStatus.writeOff:
        return Colors.red;
      case DeviceStatus.returnToWarehouse:
        return Colors.blue;
      case DeviceStatus.maintenance:
        return Colors.orange;
      case DeviceStatus.inactive:
        return Colors.red;
    }
  }

  String _getStatusLabel(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.active:
        return '使用中';
      case DeviceStatus.keepByBu:
        return 'Keep By BU';
      case DeviceStatus.collectByIt:
        return 'Collect By IT';
      case DeviceStatus.writeOff:
        return 'Write-Off';
      case DeviceStatus.returnToWarehouse:
        return 'Return to warehouse';
      case DeviceStatus.maintenance:
        return '維修中';
      case DeviceStatus.inactive:
        return '未使用';
    }
  }
} 