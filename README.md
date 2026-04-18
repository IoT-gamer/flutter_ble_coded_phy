# Flutter BLE Coded PHY (Long Range)

A specialized Flutter application designed to interface with **Bluetooth 5.0 Long Range (LE Coded PHY)** devices. This project uses a hybrid architecture, leveraging Java-based Android Bluetooth APIs via `jnigen` to access low-level PHY settings not typically available in standard Flutter BLE plugins.

## 📷 Screenshots

<img src="docs/images/1.jpg" alt="drawing" height="300"/> <img src="docs/images/2.jpg" alt="drawing" height="300"/> <img src="docs/images/3.jpg" alt="drawing" height="300"/>

## 🚀 Overview

Standard Bluetooth Low Energy (BLE) typically operates on a **1M PHY**. This project enables communication over the **Coded PHY**, which uses Forward Error Correction (FEC) to significantly increase range (up to 4x) at the cost of data throughput.

This app only scans for devices using extended advertising with the **Coded PHY** on both **Primary** and **Secondary** channels.

### Key Features
- **Hardware Compatibility Check:** Automatically detects if the Android handset supports LE Coded PHY
- **Deep PHY Integration:** Explicitly scans and connects using `PHY_LE_CODED` for both Primary and Secondary advertising channels.
- **Real-time Service Discovery:** Dynamically parses GATT services and characteristics into a UI tree.
- **Interactive Data Exchange:**
    - **Write:** Send comma-separated byte payloads to specific characteristics.
    - **Notify:** Subscribe to live data streams with a hex-viewer UI.
- **State Management:** Built with flutter_bloc for predictable UI transitions.

## 🛠️ Tech Stack
- **Framework:** Flutter (Dart)
- **Native Bridge:** `jnigen` & `jni_flutter` (High-performance JNI bindings)
- **State Management:** Bloc/Cubit
- **Android APIs:** `android.bluetooth.le`
- **Permissions:** `permission_handler`

## 📋 Prerequisites
- **Android Device:** Must support Bluetooth 5.0 and LE Coded PHY (Android 8.0+ / API 26).
- **Development Environment:** Flutter SDK latest stable version

## 🏗️ Project Structure
```
android/app/src/main/java/.../
├── BleCodedManager.java    # Native Android Bluetooth logic
└── BleEventListener.java   # Interface for callbacks to Dart
lib/
├── cubit/
│   ├── ble_cubit.dart      # Logic for scanning, connecting, and data 
│   └── ble_state.dart      # App states (Scanning, Ready, etc.)
├── screens/
│   └── ble_scanner_screen.dart # Main UI with Service/Char list
├── src/generated/
│   └── ble_coded_manager.dart # Auto-generated JNI bindings
└── tool/
    └── jnigen.dart          # Configuration for JNI code generation
```

## 🚦 Getting Started

**1.** Generate JNI Bindings

If you modify the Java code, you must rebuild and regenerate the Dart bindings:
```bash
flutter build apk
dart run tool/jnigen.dart
```
**2.** Permissions
The app requests the following permissions at runtime:
- `Bluetooth Scan`
- `Bluetooth Connect`
- `Fine Location`

**3.** Usage

    1. Tap **"Start Coded Scan"** to look for LE Coded devices.
    2. The manager filters for devices where both Primary and Secondary PHYs are coded.
    3. Select a device and tap **"Connect"**.
    4. Expand **Services** to view **Characteristics**.
    5. Use the **Send** icon to write data or the **Notification** icon to stream data.

## 📝 Notes
* **Hardware Limit:** If your phone does not support Coded PHY, the app will display a "Hardware Incompatible" warning.
* **Filtering:** Currently, the `BleCodedManager.java` is configured to only show devices that meet strict Coded PHY criteria to ensure long-range stability.

## 📚 References & Acknowledgments
- [Android Bluetooth LE Documentation](https://developer.android.com/reference/android/bluetooth/le/package-summary)
- [jnigen](https://pub.dev/packages/jnigen)


## 📄 License
This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details
