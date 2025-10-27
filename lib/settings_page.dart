import 'dart:io' show Platform;
import 'package:flutter/material.dart';

class SettingsPage extends StatefulWidget {
  final bool vibrationEnabled;
  final bool torchEnabled;
  final double poorPostureThreshold1;
  final double poorPostureThreshold2;
  final double poorPostureThreshold3;
  final double poorPostureThreshold4;
  final bool is3DView;
  final Function(bool, bool, double, double, double, double, bool) onSettingsChanged;

  const SettingsPage({
    super.key,
    required this.vibrationEnabled,
    required this.torchEnabled,
    required this.poorPostureThreshold1,
    required this.poorPostureThreshold2,
    required this.poorPostureThreshold3,
    required this.poorPostureThreshold4,
    required this.is3DView,
    required this.onSettingsChanged,
  });

  @override
  _SettingsPageState createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _vibrationEnabled;
  late bool _torchEnabled;
  late double _poorPostureThreshold1;
  late double _poorPostureThreshold2;
  late double _poorPostureThreshold3;
  late double _poorPostureThreshold4;
  late bool _is3DView;

  @override
  void initState() {
    super.initState();
    _vibrationEnabled = widget.vibrationEnabled;
    _torchEnabled = widget.torchEnabled;
    _poorPostureThreshold1 = widget.poorPostureThreshold1;
    _poorPostureThreshold2 = widget.poorPostureThreshold2;
    _poorPostureThreshold3 = widget.poorPostureThreshold3;
    _poorPostureThreshold4 = widget.poorPostureThreshold4;
    _is3DView = widget.is3DView;
  }

  void _onVibrationChanged(bool value) {
    setState(() {
      _vibrationEnabled = value;
    });
    _notifySettingsChanged();
  }

  void _onTorchChanged(bool value) {
    setState(() {
      _torchEnabled = value;
    });
    _notifySettingsChanged();
  }

// For adjusting threshold 1
  void _onThreshold1Changed(double value) {
    setState(() {
      _poorPostureThreshold1 = value;
    });
    _notifySettingsChanged();
  }
// For adjusting threshold 2
  void _onThreshold2Changed(double value) {
    setState(() {
      _poorPostureThreshold2 = value;
    });
    _notifySettingsChanged();
  }
// For adjusting threshold 3
  void _onThreshold3Changed(double value) {
    setState(() {
      _poorPostureThreshold3 = value;
    });
    _notifySettingsChanged();
  }
// For adjusting threshold 4
  void _onThreshold4Changed(double value) {
    setState(() {
      _poorPostureThreshold4 = value;
    });
    _notifySettingsChanged();
  }

  void _notifySettingsChanged() {
    widget.onSettingsChanged(
      _vibrationEnabled, 
      _torchEnabled, 
      _poorPostureThreshold1, 
      _poorPostureThreshold2,
      _poorPostureThreshold3,
      _poorPostureThreshold4,
      _is3DView
      );
  }

  bool isMobilePlatform = Platform.isAndroid || Platform.isIOS;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Use 3D View'),
            value: _is3DView,
            onChanged: (value) {
              setState(() {
                _is3DView = value;
              });
              _notifySettingsChanged();
            },
          ),
          if (isMobilePlatform) ...[
            SwitchListTile(
              title: const Text('Vibration'),
              value: _vibrationEnabled,
              onChanged: _onVibrationChanged,
            ),
            SwitchListTile(
              title: const Text('Torch'),
              value: _torchEnabled,
              onChanged: _onTorchChanged,
            ),
          ],
          //Threshold 1
          ListTile(
            title: const Text('Threshold 1'),
            subtitle: Text('${_poorPostureThreshold1.toInt()} degrees'),
          ),
          Slider(
            value: _poorPostureThreshold1,
            min: 0,
            max: 90,
            divisions: 90,
            label: _poorPostureThreshold1.toInt().toString(),
            onChanged: _onThreshold1Changed,
          ),
          //Threshold 2
          ListTile(
            title: const Text('Threshold 2'),
            subtitle: Text('${_poorPostureThreshold2.toInt()} degrees'),
          ),
          Slider(
            value: _poorPostureThreshold2,
            min: 0,
            max: 90,
            divisions: 90,
            label: _poorPostureThreshold2.toInt().toString(),
            onChanged: _onThreshold2Changed,
          ),
          //Threshold 3
          ListTile(
            title: const Text('Threshold 3'),
            subtitle: Text('${_poorPostureThreshold3.toInt()} degrees'),
          ),
          Slider(
            value: _poorPostureThreshold3,
            min: 0,
            max: 90,
            divisions: 90,
            label: _poorPostureThreshold3.toInt().toString(),
            onChanged: _onThreshold3Changed,
          ),
          //Threshold 4
          ListTile(
            title: const Text('Threshold 4'),
            subtitle: Text('${_poorPostureThreshold4.toInt()} degrees'),
          ),
          Slider(
            value: _poorPostureThreshold4,
            min: 0,
            max: 90,
            divisions: 90,
            label: _poorPostureThreshold4.toInt().toString(),
            onChanged: _onThreshold4Changed,
          ),
        ],
      ),
    );
  }
}