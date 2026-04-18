package com.example.flutter_ble_coded_phy;

public interface BleEventListener {
    void onDeviceFound(String address, String name, int rssi);
    void onConnected(String address);
    void onDisconnected(String address);
    void onServicesDiscovered(String address, String servicesJson); 
    void onCharacteristicChanged(String address, String characteristicUuid, byte[] value);
}