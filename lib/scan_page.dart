import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'device_list_page.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  _ScanPageState createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    int sdkInt = 0;

    if (Platform.isAndroid) {
      AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      sdkInt = androidInfo.version.sdkInt ?? 0;
    }

    List<Permission> permissions = [];
    if (Platform.isAndroid) {
      if (sdkInt >= 33) {
        permissions = [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.bluetooth];
      } else if (sdkInt >= 31) {
        permissions = [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.bluetooth];
      } else {
        permissions = [Permission.location, Permission.bluetooth];
      }
    }

    await permissions.request();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patient Orientation Demo'),
      ),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            // Navigate to the DeviceListPage
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const DeviceListPage()),
            );
          },
          child: const Text('Find BLE Device'),
        ),
      ),
    );
  }
}