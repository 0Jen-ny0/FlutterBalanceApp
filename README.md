# Patient Orientation Demo

A Flutter-based demonstration app that uses Bluetooth Low Energy (BLE) sensors, i.e. STEVAL-MKBOXPRO SensorTile.box PRO, to track a patient's posture and orientation. This app can connect to specific BLE devices, display posture in either a 3D model or a 2D interface, and optionally provide feedback via vibration or torch light on supported platforms.

## Table of Contents
- [Features](#features)
- [Demo](#demo)
- [Supported Platforms](#supported-platforms)
- [Installation](#installation)
- [Usage](#usage)
- [Known Issues](#known-issues)

## Features
- Connects to BLE devices (tested with STEVAL-MKBOXPRO).
- Displays posture in both 3D and 2D views.
- Calibrates orientation and provides posture feedback.
- Provides optional vibration and torch feedback on supported platforms.
- Settings page to customise posture threshold, enable/disable vibration and torch, and switch between 3D and 2D views.

## Demo
(Will add screenshots later)

## Supported Platforms
- **Android/iOS:** Full BLE functionality, vibration, and torch.
- **Windows:** BLE supported (with appropriate plugin), but no vibration or torch functionalities.
- **Web:** Not currently supported due to lack of BLE capabilities in `flutter_blue_plus_windows`.

## Installation
1. Ensure you have Flutter installed. For instructions, see the official [Flutter Getting Started Guide](https://flutter.dev/docs/get-started).
2. Clone the repository:
   ```bash
   git clone https://github.com/yourusername/yourrepo.git
   cd yourrepo
3. Get dependencies:
   ```bash
   flutter pub get
4. Run the app:
   ```bash
   flutter run
Make sure you run on a supported platform (Android, iOS or Windows).

## Usage
1. On launch, you will see the home page with a "Find BLE Device" button.
2. Tap "Find BLE Device" to open the device scanning page.
3. Select a detected BLE device (e.g., STB_PRO) and connect.
4. Once connected, you will see a 3D model or 2D posture view (configurable in settings).
5. Press "Calibrate" to set the current posture as neutral.
6. If you deviate from the calibrated posture beyond the configured threshold, the app will notify you via the chosen feedback method (vibration, torch).
7. Use the settings page (gear icon in the top right) to adjust thresholds and toggle feedback methods.

## Known Issues
- No BLE support when running in a web browser.
- Torch and vibration features are unavailable on desktop platforms.
