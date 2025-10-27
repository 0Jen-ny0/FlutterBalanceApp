import 'dart:io';
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_cube/flutter_cube.dart';
import 'package:flutter_blue_plus_windows/flutter_blue_plus_windows.dart';
import 'package:vibration/vibration.dart';
import 'package:torch_light/torch_light.dart';
import 'package:just_audio/just_audio.dart'; // <-- just_audio
import 'package:path_provider/path_provider.dart';

import 'circle_painter.dart';
import 'settings_page.dart';

class ModelPage extends StatefulWidget {
  final BluetoothDevice device;

  const ModelPage({super.key, required this.device});

  @override
  _ModelPageState createState() => _ModelPageState();
}

class _ModelPageState extends State<ModelPage> {
  StreamSubscription? _notificationSubscription;

  Object? _object;
  Scene? _scene;
  String _connectionStatus = 'Connecting...';

  Color _backgroundColor = Colors.white;

  bool _is3DView = true;
  double _dotX = 0.0;
  double _dotY = 0.0;

  double _previousRoll = 0.0;
  double _previousPitch = 0.0;
  double _previousYaw = 0.0;

  // Calibration
  double _calibratedYaw = 0.0;
  double _calibratedPitch = 0.0;
  double _calibratedRoll = 0.0;
  bool _isCalibrated = false;

  // Posture feedback
  double _deviation = 0.0;
  String _postureStatus = '';
  String _previousPostureStatus = '';
  Color _postureColor = Colors.green;

  bool _canVibrate = false;

  bool _vibrationEnabled = true;
  bool _torchEnabled = false;

  bool _isRecording = false;
  List<String> _recordedQuaternionData = [];

  // Torch
  bool _isTorchOn = false;
  Timer? _torchTimer;

  // Posture thresholds
  double _poorPostureThreshold1 = 1.0;
  double _poorPostureThreshold2 = 4.0;
  double _poorPostureThreshold3 = 8.0;
  double _poorPostureThreshold4 = 12.0;

  // Multi-segment session
  bool _isSessionRunning = false;
  int _currentSegment = 0;         // 1, 2, or 3
  int _countdownSeconds = 0;       // 5-second countdown
  int _remainingRecordSeconds = 0; // 20-second recording

  // Which segment has vibration? 0 = none, 1..3 = that segment
  int _vibrationSegment = 0;

  // ------------------------------------
  // just_audio players for beep1 + beep2
  // ------------------------------------
  late AudioPlayer _audioPlayer1; // For beep.mp3
  late AudioPlayer _audioPlayer2; // For beep2.mp3

  @override
  void initState() {
    super.initState();

    _audioPlayer1 = AudioPlayer();
    _audioPlayer2 = AudioPlayer();

    _loadModel();
    _connectToDevice();
    _checkVibrationSupport();
  }

  @override
  void dispose() {
    // Clean up
    widget.device.disconnect();
    _notificationSubscription?.cancel();
    Vibration.cancel();
    _cancelTorchFlashing();
    _turnOffTorch();

    // Dispose audio players
    _audioPlayer1.dispose();
    _audioPlayer2.dispose();

    super.dispose();
  }

  void _checkVibrationSupport() async {
    bool hasVibrator = await Vibration.hasVibrator() ?? false;
    setState(() => _canVibrate = hasVibrator);
  }

  Future<void> _connectToDevice() async {
    try {
      await widget.device.connect();
      setState(() => _connectionStatus = 'Connected');
      _onConnected();
    } catch (e) {
      setState(() => _connectionStatus = 'Connection failed: $e');
      _showSnackBar('Connection failed: $e');
    }

    // Listen for disconnection
    widget.device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _showSnackBar('Device disconnected.');
        setState(() => _connectionStatus = 'Disconnected');
      }
    });
  }

  void _onConnected() async {
    String deviceName = widget.device.platformName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    Guid serviceId;
    Guid characteristicId;

    if (deviceName == 'stbpro') {
      serviceId = Guid('00000000-0001-11E1-9AB4-0002A5D5C51B');
      characteristicId = Guid('00000100-0001-11E1-AC36-0002A5D5C51B');
    } else {
      setState(() => _connectionStatus = 'Unsupported device selected.');
      _showSnackBar('Unsupported device selected.');
      return;
    }

    final services = await widget.device.discoverServices();
    BluetoothCharacteristic? targetCharacteristic;

    for (BluetoothService s in services) {
      if (s.uuid == serviceId) {
        for (BluetoothCharacteristic c in s.characteristics) {
          if (c.uuid == characteristicId) {
            targetCharacteristic = c;
            break;
          }
        }
      }
      if (targetCharacteristic != null) break;
    }

    if (targetCharacteristic == null) {
      setState(() => _connectionStatus = 'Characteristic not found.');
      _showSnackBar('Characteristic not found.');
      return;
    }

    await targetCharacteristic.setNotifyValue(true);
    _notificationSubscription = targetCharacteristic.lastValueStream.listen(
      (data) => _processSensorData(data),
      onError: (error) {
        setState(() => _connectionStatus = 'Subscription failed: $error');
        print('Subscription error: $error');
      },
    );
  }

  void _loadModel() {
    _object = Object(
      fileName: 'assets/my_model_3.obj',
      scale: Vector3(15.0, 15.0, 15.0),
      lighting: true,
      backfaceCulling: false,
    );
    _object!.rotation.setValues(-90, 0, 0);
    _object!.position.setValues(0.0, -3.0, 0.0);
  }

  void _onSceneCreated(Scene scene) {
    _scene = scene;
    scene.camera.position.z = 20;
    if (_object != null) {
      scene.world.add(_object!);
    }
  }

  void _processSensorData(List<int> data) {
    try {
      if (data.length < 20) return;

      final byteData = Uint8List.fromList(data);
      int bytesToInt16(Uint8List bytes, int start) {
        return ByteData.sublistView(bytes).getInt16(start, Endian.little);
      }

      double qi = bytesToInt16(byteData, 2) / 10000.0;
      double qj = bytesToInt16(byteData, 4) / 10000.0;
      double qk = bytesToInt16(byteData, 6) / 10000.0;

      double temp = 1.0 - (qi * qi + qj * qj + qk * qk);
      if (temp < 0) temp = 0;
      double qw = sqrt(temp);

      if (_isRecording) {
        final recordLine = "${DateTime.now().toIso8601String()},$qw,$qi,$qj,$qk";
        _recordedQuaternionData.add(recordLine);
      }

      _convertQuaternionToEulerAngles(qw, qi, qj, qk);

      if (_isCalibrated) {
        double threshold = 0.5;
        double deltaRoll = (_previousRoll - _calibratedRoll).abs();
        double deltaPitch = (_previousPitch - _calibratedPitch).abs();
        double deltaYaw = (_previousYaw - _calibratedYaw).abs();

        if (deltaRoll < threshold) deltaRoll = 0.0;
        if (deltaPitch < threshold) deltaPitch = 0.0;
        if (deltaYaw < threshold) deltaYaw = 0.0;

        deltaRoll = deltaRoll % 360;
        if (deltaRoll > 180) deltaRoll = 360 - deltaRoll;
        deltaPitch = deltaPitch % 360;
        if (deltaPitch > 180) deltaPitch = 360 - deltaPitch;

        _deviation = max(deltaRoll, deltaPitch);

        String newPostureStatus = '';
        if (_deviation < _poorPostureThreshold1) {
          newPostureStatus = 'Good Posture';
        } else if (_deviation < _poorPostureThreshold2) {
          newPostureStatus = 'Poor Posture (Level 1)';
        } else if (_deviation < _poorPostureThreshold3) {
          newPostureStatus = 'Poor Posture (Level 2)';
        } else if (_deviation < _poorPostureThreshold4) {
          newPostureStatus = 'Poor Posture (Level 3)';
        } else {
          newPostureStatus = 'Poor Posture (Level 4)';
        }

        if (newPostureStatus != _previousPostureStatus) {
          _previousPostureStatus = newPostureStatus;
          setState(() {
            _postureStatus = newPostureStatus;
            if (newPostureStatus == 'Good Posture') {
               _postureColor = Colors.green;
               _backgroundColor = Colors.green.withOpacity(0.5);
             if (_vibrationEnabled) {
              _stopVibrationAndTorch();
               }
            } else if (newPostureStatus == 'Poor Posture (Level 1)') {
               _postureColor = Colors.yellow;
               _backgroundColor = Colors.yellow.withOpacity(0.5);
              if (_vibrationEnabled) {
              _triggerPoorPostureFeedbackOncePerSecond();
               }
            } else if (newPostureStatus == 'Poor Posture (Level 2)') {
               _postureColor = Colors.orange;
               _backgroundColor = Colors.orange.withOpacity(0.5);
              if (_vibrationEnabled) {
             _triggerPoorPostureFeedbackTwicePerSecond();
               }
            } else if (newPostureStatus == 'Poor Posture (Level 3)') {
               _postureColor = Colors.deepOrange;
               _backgroundColor = Colors.deepOrange.withOpacity(0.5);
              if (_vibrationEnabled) {
              _triggerPoorPostureFeedbackThreePerSecond();
               }
            } else if (newPostureStatus == 'Poor Posture (Level 4)') {
                _postureColor = Colors.red;
                _backgroundColor = Colors.red.withOpacity(0.5);
              if (_vibrationEnabled) {
              _triggerPoorPostureFeedbackContinuosly();
               }
            }
          });
        }
      }
    } catch (error) {
      print('Error processing sensor data: $error');
      setState(() => _connectionStatus = 'Error processing data');
      _showSnackBar('Error processing sensor data.');
    }
  }

  void _convertQuaternionToEulerAngles(double qw, double qx, double qy, double qz) {
    double sinrCosp = 2 * (qw * qx + qy * qz);
    double cosrCosp = 1 - 2 * (qx * qx + qy * qy);
    double roll = atan2(sinrCosp, cosrCosp);

    double sinp = 2 * (qw * qy - qz * qx);
    double pitch;
    if (sinp.abs() >= 1) {
      pitch = sinp > 0 ? (pi / 2) : (-pi / 2);
    } else {
      pitch = asin(sinp);
    }

    double sinyCosp = 2 * (qw * qz + qx * qy);
    double cosyCosp = 1 - 2 * (qy * qy + qz * qz);
    double yaw = atan2(sinyCosp, cosyCosp);

    double rollDegrees = roll * (180 / pi);
    double pitchDegrees = pitch * (180 / pi);
    double yawDegrees = yaw * (180 / pi);

    double adjustedRoll = rollDegrees - 90;
    double adjustedYaw = yawDegrees + 180;
    if (adjustedYaw > 180) adjustedYaw -= 360;
    if (adjustedYaw < -180) adjustedYaw += 360;

    _previousRoll = adjustedRoll;
    _previousPitch = pitchDegrees;
    _previousYaw = adjustedYaw;

    setState(() {
      _dotX = -(_previousPitch - _calibratedPitch) / 90.0;
      _dotY = (_previousRoll - _calibratedRoll) / 90.0;
    });

    if (_is3DView && _object != null && _scene != null) {
      setState(() {
        _object!.rotation.setValues(-adjustedRoll, 0.0, pitchDegrees);
        _object!.updateTransform();
        _scene!.update();
      });
    }
  }

  void _calibrateOrientation() {
    setState(() {
      _calibratedRoll = _previousRoll;
      _calibratedPitch = _previousPitch;
      _calibratedYaw = _previousYaw;
      _isCalibrated = true;
      _dotX = 0.0;
      _dotY = 0.0;
    });
    _showSnackBar('Orientation calibrated.');
  }

  // ======================= Posture Feedback =======================
  void _stopVibrationAndTorch() {
    if (_canVibrate && _vibrationEnabled) {
      Vibration.cancel();
    }
    if (_torchEnabled) {
      _cancelTorchFlashing();
      _turnOffTorch();
    }
  }

  void _triggerPoorPostureFeedbackOncePerSecond() {
    if (_canVibrate) {
      Vibration.cancel();
      Vibration.vibrate(pattern: [0, 200, 800], repeat: 0);
    }
    if (_torchEnabled) {
      _cancelTorchFlashing();
      _turnOnTorch();
    }
  }

  void _triggerPoorPostureFeedbackTwicePerSecond() {
    if (_canVibrate) {
      Vibration.cancel();
      Vibration.vibrate(pattern: [0, 200, 300, 200, 300], repeat: 0);
    }
    if (_torchEnabled) {
      _cancelTorchFlashing();
      _turnOnTorch();
    }
  }

  void _triggerPoorPostureFeedbackThreePerSecond() {
    if (_canVibrate) {
      Vibration.cancel();
      Vibration.vibrate(pattern: [0, 150, 200, 150, 200, 150, 200], repeat: 0);
    }
    if (_torchEnabled) {
      _cancelTorchFlashing();
      _turnOnTorch();
    }
  }

  void _triggerPoorPostureFeedbackContinuosly() {
    if (_canVibrate) {
      Vibration.cancel();
      Vibration.vibrate(pattern: [0, 300, 20], repeat: 0);
    }
    if (_torchEnabled) {
      _cancelTorchFlashing();
      _turnOnTorch();
    }
  }

  // ======================= Torch Helpers =======================
  void _turnOnTorch() async {
    try {
      await TorchLight.enableTorch();
      _isTorchOn = true;
    } catch (e) {
      print('Could not turn on torch: $e');
    }
  }

  void _turnOffTorch() async {
    try {
      await TorchLight.disableTorch();
      _isTorchOn = false;
    } catch (e) {
      print('Could not turn off torch: $e');
    }
  }

  void _flashTorch({required int times, required int interval}) {
    int flashCount = 0;
    _cancelTorchFlashing();
    _torchTimer = Timer.periodic(Duration(milliseconds: interval * 2), (timer) async {
      if (flashCount >= times) {
        timer.cancel();
        _torchTimer = null;
        _turnOffTorch();
        return;
      }
      try {
        await TorchLight.enableTorch();
        await Future.delayed(Duration(milliseconds: interval));
        await TorchLight.disableTorch();
      } catch (e) {
        print('Error during torch flashing: $e');
        timer.cancel();
        _torchTimer = null;
      }
      flashCount++;
    });
  }

  void _cancelTorchFlashing() {
    if (_torchTimer != null) {
      _torchTimer!.cancel();
      _torchTimer = null;
    }
  }

  // ======================= UI Helpers =======================
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  // ======================= CSV Saving =======================
  Future<void> _saveRecording({required int segmentNumber}) async {
    try {
      final Directory? extDir = await getExternalStorageDirectory();
      if (extDir == null) {
        _showSnackBar("Could not access external storage.");
        return;
      }
      final String downloadsPath = extDir.path.split("Android").first + "Download";
      final Directory downloadsDir = Directory(downloadsPath);

      String formattedDate = DateTime.now().toIso8601String().replaceAll(":", "-");
      final fileName = "quaternion_data_${segmentNumber}_$formattedDate.csv";
      final file = File('${downloadsDir.path}/$fileName');

      String header = "timestamp,qw,qi,qj,qk";
      String content = header + "\n" + _recordedQuaternionData.join("\n");
      await file.writeAsString(content);
      _showSnackBar("$segmentNumber saved to: $fileName in Downloads.");
    } catch (e) {
      _showSnackBar("Error saving recording: $e");
    }
  }

  // ================== Audio Helpers ==================
  // beep1 -> beep.mp3  (start/end of each segment)
  // beep2 -> beep2.mp3 (countdown beep every second)
  Future<void> _playBeep1() async {
    try {
      await _audioPlayer1.setAsset('assets/beep.mp3');
      await _audioPlayer1.play();
    } catch (e) {
      debugPrint('Error playing beep1: $e');
    }
  }

  Future<void> _playBeep2() async {
    try {
      await _audioPlayer2.setAsset('assets/beep2.mp3');
      await _audioPlayer2.play();
    } catch (e) {
      debugPrint('Error playing beep2: $e');
    }
  }

  // ================== 3 Segments ==================
  Future<void> _startSession() async {
    if (_isSessionRunning) return;
    setState(() {
      _isSessionRunning = true;
      _currentSegment = 0;
      _countdownSeconds = 0;
      _remainingRecordSeconds = 0;
    });

    for (int i = 1; i <= 3; i++) {
      if (!_isSessionRunning) break;
      setState(() => _currentSegment = i);

      // 1) 5s countdown -> beep2 each second
      for (int c = 5; c > 0; c--) {
        setState(() => _countdownSeconds = c);

        // beep2 here
        await _playBeep2();

        await Future.delayed(const Duration(seconds: 1));
        if (!_isSessionRunning) break;
      }
      setState(() => _countdownSeconds = 0);
      if (!_isSessionRunning) break;

      // 2) beep1 at the start of 20s record
      await _playBeep1();

      // Start recording
      setState(() {
        _isRecording = true;
        _recordedQuaternionData.clear();
        _remainingRecordSeconds = 20;
      });
      _showSnackBar("$i started. Recording for 20 seconds...");

      // 20-second loop
      for (int s = 20; s > 0; s--) {
        if (!_isSessionRunning) break;
        setState(() => _remainingRecordSeconds = s);
        await Future.delayed(const Duration(seconds: 1));
      }
      setState(() => _isRecording = false);

      // beep1 at the end
      await _playBeep1();

      // Save data
      await _saveRecording(segmentNumber: i);
    }

    // done
    setState(() {
      _isSessionRunning = false;
      _countdownSeconds = 0;
      _remainingRecordSeconds = 0;
    });
    _showSnackBar("All 3 completed.");
  }

  // ================== 2D Circle (Posture Dot) ==================
  Widget _build2DView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double size = min(constraints.maxWidth, constraints.maxHeight) * 0.7;
        final double horizontalMargin = (constraints.maxWidth - size) / 2;
        final double verticalMargin = (constraints.maxHeight - size) / 2;

        return Stack(
          children: [
            Positioned(
              left: horizontalMargin,
              top: verticalMargin,
              child: SizedBox(
                width: size,
                height: size,
                child: CustomPaint(
                  painter: CirclePainter(
                    dotX: _dotX,
                    dotY: _dotY,
                    threshold1: _poorPostureThreshold1,
                    threshold2: _poorPostureThreshold2,
                  ),
                ),
              ),
            ),
            Positioned(
              top: verticalMargin - 20,
              left: constraints.maxWidth / 2 - 20,
              child: const Text('Front', style: TextStyle(fontSize: 16)),
            ),
            Positioned(
              top: verticalMargin + size + 5,
              left: constraints.maxWidth / 2 - 20,
              child: const Text('Back', style: TextStyle(fontSize: 16)),
            ),
            Positioned(
              top: constraints.maxHeight / 2 - 10,
              left: horizontalMargin - 40,
              child: const Text('Left', style: TextStyle(fontSize: 16)),
            ),
            Positioned(
              top: constraints.maxHeight / 2 - 10,
              left: horizontalMargin + size + 5,
              child: const Text('Right', style: TextStyle(fontSize: 16)),
            ),
          ],
        );
      },
    );
  }

  // ================== Build Method ==================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: const Text('Patient Orientation'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SettingsPage(
                    vibrationEnabled: _vibrationEnabled,
                    torchEnabled: _torchEnabled,
                    poorPostureThreshold1: _poorPostureThreshold1,
                    poorPostureThreshold2: _poorPostureThreshold2,
                    poorPostureThreshold3: _poorPostureThreshold3,
                    poorPostureThreshold4: _poorPostureThreshold4,
                    is3DView: _is3DView,
                    onSettingsChanged: (
                      vibration,
                      torch,
                      threshold1,
                      threshold2,
                      threshold3,
                      threshold4,
                      is3DView,
                    ) {
                      setState(() {
                        _vibrationEnabled = vibration;
                        _torchEnabled = torch;
                        _poorPostureThreshold1 = threshold1;
                        _poorPostureThreshold2 = threshold2;
                        _poorPostureThreshold3 = threshold3;
                        _poorPostureThreshold4 = threshold4;

                        if (_is3DView != is3DView) {
                          _is3DView = is3DView;
                          if (_is3DView) {
                            _loadModel();
                            _scene = null;
                          }
                        }
                      });
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          Text(
            _connectionStatus,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _connectionStatus.contains('failed') ||
                      _connectionStatus.contains('Error')
                  ? Colors.red
                  : Colors.black,
            ),
          ),
          if (_connectionStatus.contains('failed') ||
              _connectionStatus.contains('Error'))
            ElevatedButton(
              onPressed: () {
                setState(() => _connectionStatus = 'Reconnecting...');
                _connectToDevice();
              },
              child: const Text('Retry'),
            ),

          ElevatedButton(
            onPressed: _calibrateOrientation,
            child: const Text('Calibrate'),
          ),

        
          ElevatedButton(
            onPressed: _isSessionRunning ? null : _startSession,
            child: const Text('Start 3'),
          ),

          if (_isSessionRunning && _countdownSeconds > 0)
            Text(
              '${_currentSegment}: starting in $_countdownSeconds s...',
              style: const TextStyle(fontSize: 18, color: Colors.red),
            )
          else if (_isSessionRunning && _isRecording)
            Text(
              '${_currentSegment}: $_remainingRecordSeconds s left...',
              style: const TextStyle(fontSize: 18, color: Colors.red),
            ),

          Expanded(
            child: _connectionStatus == 'Connected'
                ? _is3DView
                    ? Cube(
                        key: ValueKey(_is3DView),
                        interactive: false,
                        onSceneCreated: _onSceneCreated,
                      )
                    : Center(
                        child: AspectRatio(
                          aspectRatio: 0.8,
                          child: _build2DView(),
                        ),
                      )
                : const Center(child: CircularProgressIndicator()),
          ),
          const SizedBox(height: 20),
          Text(
            _postureStatus,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: _postureColor,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
