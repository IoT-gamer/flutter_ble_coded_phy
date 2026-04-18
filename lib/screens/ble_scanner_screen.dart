// ble_scanner_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../cubit/ble_cubit.dart';

class BleScannerScreen extends StatelessWidget {
  const BleScannerScreen({super.key});

  void _showWriteDialog(
    BuildContext context,
    String serviceUuid,
    String charUuid,
  ) {
    final textController = TextEditingController();

    // CAPTURE THE CUBIT from the screen's context BEFORE opening the dialog
    final bleCubit = context.read<BleCubit>();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Write to Characteristic'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(charUuid, style: const TextStyle(fontSize: 10)),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                decoration: const InputDecoration(
                  labelText: 'Payload (comma-separated bytes)',
                  hintText: 'e.g. 255, 0, 128',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.text,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                List<int> bytes = [];

                try {
                  final input = textController.text;
                  bytes = input
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .map((s) => int.parse(s))
                      .where((b) => b >= 0 && b <= 255)
                      .toList();
                } catch (e) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Invalid format. Use numbers 0-255 separated by commas.',
                      ),
                    ),
                  );
                  return;
                }

                if (bytes.isNotEmpty) {
                  try {
                    bleCubit.writeCommand(serviceUuid, charUuid, bytes);

                    Navigator.of(dialogContext).pop();

                    // Note: If you want the snackbar to appear on the main screen,
                    // use the original 'context', not 'dialogContext'
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Command sent successfully'),
                      ),
                    );
                  } catch (e) {
                    print("🚨 NATIVE WRITE ERROR: $e");
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text('Failed to send: $e')),
                    );
                  }
                }
              },
              child: const Text('Send'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Long-Range BLE Scanner'),
        actions: [
          BlocBuilder<BleCubit, BleState>(
            builder: (context, state) {
              if (state is BleScanning) {
                return IconButton(
                  icon: const Icon(Icons.stop),
                  onPressed: () => context.read<BleCubit>().stopScan(),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: BlocConsumer<BleCubit, BleState>(
        listener: (context, state) {
          if (state is BlePermissionDenied) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Bluetooth & Location permissions are required.',
                ),
                action: SnackBarAction(
                  label: 'Settings',
                  onPressed: () => openAppSettings(),
                ),
              ),
            );
          } else if (state is BleConnected) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Successfully connected to ${state.address}'),
              ),
            );
          } else if (state is BleDisconnected) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Device disconnected.')),
            );
          }
        },
        builder: (context, state) {
          if (state is BlePermissionPending) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is BleConnecting) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('Connecting to ${state.address}...'),
                ],
              ),
            );
          }

          if (state is BleConnected) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.bluetooth_connected,
                    size: 80,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Connected: ${state.address}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: () => context.read<BleCubit>().disconnect(),
                    child: const Text('Disconnect'),
                  ),
                ],
              ),
            );
          }

          if (state is BleHardwareNotSupported) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 80,
                      color: Colors.orange,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Hardware Incompatible',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'This phone\'s Bluetooth chip does not support Bluetooth 5.0 Long Range (LE Coded PHY). '
                      'You cannot connect to the extended-range microcontrollers with this device.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          if (state is BleScanning) {
            if (state.devices.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Scanning for LE Coded PHY devices...'),
                  ],
                ),
              );
            }

            return ListView.builder(
              itemCount: state.devices.length,
              itemBuilder: (context, index) {
                final device = state.devices[index];
                return ListTile(
                  leading: const Icon(Icons.bluetooth),
                  title: Text(device.name),
                  subtitle: Text(device.address),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${device.rssi} dBm'),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => context
                            .read<BleCubit>()
                            .connectToDevice(device.address),
                        child: const Text('Connect'),
                      ),
                    ],
                  ),
                );
              },
            );
          }

          if (state is BleServicesReady) {
            return Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.green.withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.bluetooth_connected,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Connected: ${state.address}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.read<BleCubit>().disconnect(),
                        child: const Text('Disconnect'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: state.services.length,
                    itemBuilder: (context, index) {
                      final service = state.services[index];

                      return ExpansionTile(
                        leading: const Icon(Icons.account_tree),
                        title: const Text('Service'),
                        subtitle: Text(
                          service.uuid,
                          style: const TextStyle(fontSize: 12),
                        ),
                        children: service.characteristics.map((char) {
                          // Extract the live data for this specific characteristic
                          final liveData =
                              state.characteristicValues[char.uuid];

                          // Helper to format bytes to Hex (e.g., [255, 0] -> "FF 00")
                          final hexString = liveData != null
                              ? liveData
                                    .map(
                                      (b) => b
                                          .toRadixString(16)
                                          .padLeft(2, '0')
                                          .toUpperCase(),
                                    )
                                    .join(' ')
                              : 'No data yet';
                          return ListTile(
                            contentPadding: const EdgeInsets.only(
                              left: 40,
                              right: 16,
                            ),
                            title: const Text('Characteristic'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  char.uuid,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: char.properties
                                      .map(
                                        (prop) => Container(
                                          margin: const EdgeInsets.only(
                                            right: 4,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.withValues(
                                              alpha: 0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            prop,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.blue,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                                // Display the live streaming data
                                if (char.properties.contains('Notify') ||
                                    char.properties.contains('Read'))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.black87,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'Payload: $hexString',
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          color: Colors.greenAccent,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // SHOW WRITE BUTTON IF SUPPORTED
                                if (char.properties.contains('Write') ||
                                    char.properties.contains(
                                      'Write No Response',
                                    ))
                                  IconButton(
                                    icon: const Icon(
                                      Icons.send,
                                      color: Colors.blue,
                                    ),
                                    tooltip: 'Write Data',
                                    onPressed: () {
                                      _showWriteDialog(
                                        context,
                                        service.uuid,
                                        char.uuid,
                                      );
                                    },
                                  ),

                                // SHOW NOTIFY BUTTON IF SUPPORTED
                                if (char.properties.contains('Notify'))
                                  IconButton(
                                    icon: const Icon(
                                      Icons.notifications_active,
                                      color: Colors.orange,
                                    ),
                                    tooltip: 'Subscribe to Notifications',
                                    onPressed: () {
                                      context
                                          .read<BleCubit>()
                                          .subscribeToSensorData(
                                            service.uuid,
                                            char.uuid,
                                          );
                                    },
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),
              ],
            );
          }

          // Default state (BleInitial, BleDisconnected, BlePermissionDenied)
          return Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.bluetooth_searching),
              label: const Text('Start Coded Scan'),
              onPressed: () => context.read<BleCubit>().initializeAndScan(),
            ),
          );
        },
      ),
    );
  }
}
