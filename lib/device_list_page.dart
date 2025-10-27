import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus_windows/flutter_blue_plus_windows.dart';
import 'model_page.dart';

class DeviceListPage extends StatefulWidget {
  const DeviceListPage({super.key});

  @override
  _DeviceListPageState createState() => _DeviceListPageState();
}

class _DeviceListPageState extends State<DeviceListPage> {
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  List<BluetoothDevice> _foundDevices = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  void _startScan() {
    setState(() {
      _isScanning = true;
      _foundDevices = [];
    });

    FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
    _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
      for (ScanResult r in results) {
        String normalizedDeviceName = r.device.platformName
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '');

        if ((normalizedDeviceName.contains('stbpro') || normalizedDeviceName.contains('arduinobleimu')) &&
            !_foundDevices.any((d) => d.remoteId.str == r.device.remoteId.str)) {
          setState(() {
            _foundDevices.add(r.device);
          });
        }
      }
    });

    Future.delayed(const Duration(seconds: 5), () {
      FlutterBluePlus.stopScan();
      setState(() {
        _isScanning = false;
      });
    });
  }

  Future<void> _navigateToModelPage(BluetoothDevice device) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ModelPage(device: device)),
    );
    // Re-scan once coming back
    _startScan();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select BLE Device'),
      ),
      body: _isScanning
          ? const Center(child: CircularProgressIndicator())
          : _foundDevices.isEmpty
              ? const Center(child: Text('No devices found'))
              : ListView.builder(
                  itemCount: _foundDevices.length,
                  itemBuilder: (context, index) {
                    final device = _foundDevices[index];
                    return ListTile(
                      title: Text(device.platformName.isNotEmpty ? device.platformName : 'Unknown Device'),
                      subtitle: Text(device.remoteId.str),
                      trailing: ElevatedButton(
                        onPressed: () => _navigateToModelPage(device),
                        child: const Text('Connect'),
                      ),
                    );
                  },
                ),
    );
  }
}