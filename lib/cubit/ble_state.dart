part of 'ble_cubit.dart';

class DiscoveredDevice extends Equatable {
  final String address;
  final String name;
  final int rssi;

  const DiscoveredDevice({
    required this.address,
    required this.name,
    required this.rssi,
  });

  @override
  List<Object?> get props => [address, name, rssi];
}

class DiscoveredCharacteristic {
  final String uuid;
  final List<String> properties;
  DiscoveredCharacteristic({required this.uuid, required this.properties});
}

class DiscoveredService {
  final String uuid;
  final List<DiscoveredCharacteristic> characteristics;
  DiscoveredService({required this.uuid, required this.characteristics});
}

abstract class BleState extends Equatable {
  const BleState();
  @override
  List<Object?> get props => [];
}

class BleInitial extends BleState {}

class BleHardwareNotSupported extends BleState {}

class BlePermissionPending extends BleState {}

class BlePermissionDenied extends BleState {}

class BleDisconnected extends BleState {}

class BleConnecting extends BleState {
  final String address;
  const BleConnecting(this.address);
  @override
  List<Object?> get props => [address];
}

class BleConnected extends BleState {
  final String address;
  const BleConnected(this.address);
  @override
  List<Object?> get props => [address];
}

// Updated to hold the accumulated list of devices
class BleScanning extends BleState {
  final List<DiscoveredDevice> devices;
  const BleScanning({this.devices = const []});

  @override
  List<Object?> get props => [devices];
}

class BleServicesReady extends BleState {
  final String address;
  final List<DiscoveredService> services;
  // A map of Characteristic UUID -> Latest Raw Bytes
  final Map<String, List<int>> characteristicValues;

  const BleServicesReady(
    this.address,
    this.services, {
    this.characteristicValues = const {},
  });

  @override
  List<Object?> get props => [address, services, characteristicValues];
}
