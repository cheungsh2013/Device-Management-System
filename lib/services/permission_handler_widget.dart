import 'package:flutter/material.dart';
import 'permission_service.dart';

class PermissionHandler extends StatefulWidget {
  final Widget child;
  
  const PermissionHandler({
    Key? key, 
    required this.child,
  }) : super(key: key);

  @override
  State<PermissionHandler> createState() => _PermissionHandlerState();
}

class _PermissionHandlerState extends State<PermissionHandler> {
  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
} 