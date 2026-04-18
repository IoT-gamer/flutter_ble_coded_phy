package com.example.flutter_ble_coded_phy;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.Context;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.List;
import java.util.UUID;

@SuppressLint("MissingPermission")
public class BleCodedManager {

    // Standard BLE CCCD UUID for enabling notifications
    private static final UUID CCCD_UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");
    private final Context context;
    private final BleEventListener listener;
    private final BluetoothAdapter adapter;
    private final BluetoothLeScanner scanner;
    private BluetoothGatt activeGatt;

    public BleCodedManager(Context context, BleEventListener listener) {
        this.context = context;
        this.listener = listener;
        BluetoothManager bluetoothManager = (BluetoothManager) context.getSystemService(Context.BLUETOOTH_SERVICE);
        this.adapter = bluetoothManager.getAdapter();
        this.scanner = adapter.getBluetoothLeScanner();
    }

    public boolean isCodedPhySupported() {
        if (adapter == null) return false;
        // isLeCodedPhySupported was introduced in Android O (API 26)
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            return adapter.isLeCodedPhySupported();
        }
        return false;
    }

    private final ScanCallback scanCallback = new ScanCallback() {
        @Override
        public void onScanResult(int callbackType, ScanResult result) {
            // Explicitly check both Primary and Secondary PHYs
            boolean isPrimaryCoded = result.getPrimaryPhy() == BluetoothDevice.PHY_LE_CODED;
            boolean isSecondaryCoded = result.getSecondaryPhy() == BluetoothDevice.PHY_LE_CODED;

            // Only pass the device to Flutter if it meets your strict criteria
            if (isPrimaryCoded && isSecondaryCoded) {
                String name = result.getDevice().getName();
                listener.onDeviceFound(result.getDevice().getAddress(), name, result.getRssi());
            } else {
                // Optional: Log discarded devices for debugging your microcontroller's advertising configuration
                // android.util.Log.d("BleCodedManager", "Discarded device: " + result.getDevice().getAddress() + 
                //    " | Primary PHY: " + result.getPrimaryPhy() + " | Secondary PHY: " + result.getSecondaryPhy());
            }
        }
    };

    private final BluetoothGattCallback gattCallback = new BluetoothGattCallback() {
        @Override
        public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                listener.onConnected(gatt.getDevice().getAddress());
                // Automatically discover services upon connection
                gatt.discoverServices();
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                listener.onDisconnected(gatt.getDevice().getAddress());
                gatt.close();
                activeGatt = null;
            }
        }

        @Override
        public void onServicesDiscovered(BluetoothGatt gatt, int status) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                try {
                    JSONArray servicesArray = new JSONArray();
                    List<BluetoothGattService> services = gatt.getServices();
                    
                    for (BluetoothGattService service : services) {
                        JSONObject serviceObj = new JSONObject();
                        serviceObj.put("uuid", service.getUuid().toString());
                        
                        JSONArray charsArray = new JSONArray();
                        for (BluetoothGattCharacteristic characteristic : service.getCharacteristics()) {
                            JSONObject charObj = new JSONObject();
                            charObj.put("uuid", characteristic.getUuid().toString());
                            
                            // Parse the properties so the UI knows if it can Read/Write/Notify
                            int props = characteristic.getProperties();
                            JSONArray propsArray = new JSONArray();
                            if ((props & BluetoothGattCharacteristic.PROPERTY_READ) != 0) propsArray.put("Read");
                            if ((props & BluetoothGattCharacteristic.PROPERTY_WRITE) != 0) propsArray.put("Write");
                            if ((props & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0) propsArray.put("Write No Response");
                            if ((props & BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0) propsArray.put("Notify");
                            if ((props & BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0) propsArray.put("Indicate");
                            
                            charObj.put("properties", propsArray);
                            charsArray.put(charObj);
                        }
                        serviceObj.put("characteristics", charsArray);
                        servicesArray.put(serviceObj);
                    }
                    
                    // Pass the JSON string to Dart
                    listener.onServicesDiscovered(gatt.getDevice().getAddress(), servicesArray.toString());
                    
                } catch (Exception e) {
                    e.printStackTrace();
                }
            }
        }

        @Override
        public void onCharacteristicChanged(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic) {
            // Forward the raw byte array payload to Dart
            listener.onCharacteristicChanged(
                gatt.getDevice().getAddress(),
                characteristic.getUuid().toString(),
                characteristic.getValue()
            );
        }
    };

    public void startScan() {
        ScanSettings settings = new ScanSettings.Builder()
                .setLegacy(false)
                .setPhy(BluetoothDevice.PHY_LE_CODED)
                .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                .build();

        scanner.startScan(null, settings, scanCallback);
    }

    public void stopScan() {
        if (scanner != null) {
            scanner.stopScan(scanCallback);
        }
    }

    public void connect(String address) {
        BluetoothDevice device = adapter.getRemoteDevice(address);
        activeGatt = device.connectGatt(
                context,
                false,
                gattCallback,
                BluetoothDevice.TRANSPORT_LE,
                BluetoothDevice.PHY_LE_CODED
        );
    }

    public void disconnect() {
        if (activeGatt != null) {
            activeGatt.disconnect();
        }
    }

    public boolean subscribeToCharacteristic(String serviceUuid, String charUuid) {
        if (activeGatt == null) return false;
        
        BluetoothGattService service = activeGatt.getService(UUID.fromString(serviceUuid));
        if (service == null) return false;

        BluetoothGattCharacteristic characteristic = service.getCharacteristic(UUID.fromString(charUuid));
        if (characteristic == null) return false;

        // Enable local notifications
        activeGatt.setCharacteristicNotification(characteristic, true);

        // Enable remote notifications on the peripheral via the CCCD descriptor
        BluetoothGattDescriptor descriptor = characteristic.getDescriptor(CCCD_UUID);
        if (descriptor != null) {
            descriptor.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
            return activeGatt.writeDescriptor(descriptor);
        }
        return false;
    }

    public boolean writeCharacteristic(String serviceUuid, String charUuid, byte[] payload) {
        if (activeGatt == null) return false;

        BluetoothGattService service = activeGatt.getService(UUID.fromString(serviceUuid));
        if (service == null) return false;

        BluetoothGattCharacteristic characteristic = service.getCharacteristic(UUID.fromString(charUuid));
        if (characteristic == null) return false;

        characteristic.setValue(payload);
        // Use WRITE_TYPE_DEFAULT for acknowledged writes, or WRITE_TYPE_NO_RESPONSE for fast streaming
        characteristic.setWriteType(BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT);
        return activeGatt.writeCharacteristic(characteristic);
    }
}