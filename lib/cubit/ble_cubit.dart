import 'dart:convert';
import 'dart:typed_data';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jni_flutter/jni_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:jni/jni.dart';

// Import generated bindings
import '../src/generated/ble_coded_manager.dart';

part 'ble_state.dart';

class BleCubit extends Cubit<BleState> {
  BleCodedManager? _manager;

  BleCubit() : super(BleInitial());

  Future<void> initializeAndScan() async {
    emit(BlePermissionPending());

    // Request granular Android Bluetooth permissions
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location, // Often required for BLE scanning on Android
    ].request();

    final allGranted = statuses.values.every((status) => status.isGranted);

    if (!allGranted) {
      emit(BlePermissionDenied());
      return;
    }

    // Initialize the Native Bridge
    if (_manager == null) {
      final context = androidApplicationContext;

      // Instantiate the generated factory directly with named arguments
      // matching your Java interface method names.
      final listenerImpl = $BleEventListener(
        onDeviceFound: (JString? address, JString? name, int rssi) {
          final addressStr = address?.toDartString() ?? 'Unknown_Address';
          final rawName = name?.toDartString();
          final nameStr = (rawName != null && rawName.isNotEmpty)
              ? rawName
              : 'Unknown';

          final newDevice = DiscoveredDevice(
            address: addressStr,
            name: nameStr,
            rssi: rssi,
          );

          // Check if we are currently scanning
          if (state is BleScanning) {
            // Make a copy of the current list of devices
            final currentDevices = List<DiscoveredDevice>.from(
              (state as BleScanning).devices,
            );

            // Check if we already found this device
            final existingIndex = currentDevices.indexWhere(
              (d) => d.address == addressStr,
            );

            if (existingIndex >= 0) {
              // Update the RSSI if it already exists
              currentDevices[existingIndex] = newDevice;
            } else {
              // Add the new device to the list
              currentDevices.add(newDevice);
            }

            // Emit the new list back to the UI
            emit(BleScanning(devices: currentDevices));
          }
        },
        onConnected: (JString? address) {
          final addressStr = address?.toDartString();
          if (addressStr != null) {
            emit(BleConnected(addressStr));
          }
        },
        onDisconnected: (JString? address) {
          emit(BleDisconnected());
        },
        onServicesDiscovered: (JString? address, JString? servicesJson) {
          final addressStr = address?.toDartString();
          final jsonStr = servicesJson?.toDartString();

          if (addressStr != null && jsonStr != null) {
            try {
              final List<dynamic> parsedList = jsonDecode(jsonStr);

              final services = parsedList.map((s) {
                final chars = (s['characteristics'] as List<dynamic>).map((c) {
                  return DiscoveredCharacteristic(
                    uuid: c['uuid'],
                    properties: List<String>.from(c['properties']),
                  );
                }).toList();

                return DiscoveredService(
                  uuid: s['uuid'],
                  characteristics: chars,
                );
              }).toList();

              // Emit the full tree to the UI
              emit(BleServicesReady(addressStr, services));
            } catch (e) {
              print("Failed to parse services JSON: $e");
            }
          }
        },
        onCharacteristicChanged:
            (JString? address, JString? uuid, JByteArray? value) {
              final charUuid = uuid?.toDartString();

              if (value != null && charUuid != null) {
                final length = value.length;
                final bytes = Uint8List(length);
                for (int i = 0; i < length; i++) {
                  bytes[i] = value[i];
                }

                // Update the state map without losing the GATT tree
                if (state is BleServicesReady) {
                  final currentState = state as BleServicesReady;

                  // Clone the current data map
                  final updatedValues = Map<String, List<int>>.from(
                    currentState.characteristicValues,
                  );

                  // Update with the newest bytes
                  updatedValues[charUuid] = bytes;

                  // Emit the new state
                  emit(
                    BleServicesReady(
                      currentState.address,
                      currentState.services,
                      characteristicValues: updatedValues,
                    ),
                  );
                }
              }
            },
      );

      // Pass the implementation into the generated .implement() method
      final listener = BleEventListener.implement(listenerImpl);

      _manager = BleCodedManager(context, listener);
    }

    // HARDWARE CHECK: Verify the Android device physically supports LE Coded PHY
    if (!_manager!.isCodedPhySupported) {
      emit(BleHardwareNotSupported());
      return; // Abort the scan
    }

    // Start Scanning for the LE Coded PHY
    emit(BleScanning());
    _manager!.startScan();
  }

  void connectToDevice(String address) {
    if (_manager != null) {
      emit(BleConnecting(address));
      _manager!.stopScan(); // Good practice to stop scanning before connecting
      _manager!.connect(address.toJString());
    }
  }

  void stopScan() {
    if (state is BleScanning) {
      _manager?.stopScan();
      // Emitting BleInitial will clear the list and bring back the "Start Coded Scan" button.
      // If you prefer to keep the list of found devices visible after stopping,
      // you would create a new state like BleScanStopped(devices) instead.
      emit(BleInitial());
    }
  }

  void disconnect() {
    _manager?.disconnect();
  }

  void subscribeToSensorData(String serviceUuid, String charUuid) {
    if (_manager != null) {
      final success = _manager!.subscribeToCharacteristic(
        serviceUuid.toJString(),
        charUuid.toJString(),
      );
      print("Subscription request sent: $success");
    }
  }

  void writeCommand(String serviceUuid, String charUuid, List<int> data) {
    if (_manager != null) {
      // Initialize the specialized JByteArray
      final jByteArray = JByteArray(data.length);

      // Populate it with your Dart data
      for (int i = 0; i < data.length; i++) {
        jByteArray[i] = data[i];
      }

      // Send it across the JNI bridge
      _manager!.writeCharacteristic(
        serviceUuid.toJString(),
        charUuid.toJString(),
        jByteArray,
      );
    }
  }

  @override
  Future<void> close() {
    _manager?.stopScan();
    _manager?.disconnect();
    return super.close();
  }
}
