import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BLEService with ChangeNotifier {
  static final BLEService _instance = BLEService._internal();
  factory BLEService() => _instance;
  BLEService._internal();

  // UUIDs matching
  final String serviceUuid = "0000FEED-0000-1000-8000-00805F9B34FB";
  final String rxUuid = "0000BEEF-0000-1000-8000-00805F9B34FB";
  final String txUuid = "0000FACE-0000-1000-8000-00805F9B34FB";

  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _rxCharacteristic;
  BluetoothCharacteristic? _txCharacteristic;
  String _connectionStatus = 'Disconnected';
  List<String> _messages = [];
  StreamSubscription<List<int>>? _notificationSubscription;

  void init() {
    FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.on) {
        startScan();
      } else {
        _connectionStatus = 'Bluetooth is off';
        notifyListeners();
      }
    });
  }

  void startScan() {
    _connectionStatus = 'Scanning...';
    notifyListeners();

    // Start scanning for devices
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

    FlutterBluePlus.scanResults.listen((results) {
      for (ScanResult result in results) {
        print(
          "Found: name=${result.device.platformName}, "
          "advName=${result.advertisementData.advName}, "
          "serviceUuids=${result.advertisementData.serviceUuids}, "
          "id=${result.device.remoteId}",
        );

        // Check if device has our service UUID
        bool hasOurService = result.advertisementData.serviceUuids.any((uuid) {
          String scannedUuid = uuid.toString().toLowerCase();
          String targetUuid = serviceUuid.toLowerCase();

          // Check if either UUID contains the other
          return scannedUuid.contains(targetUuid) ||
              targetUuid.contains(scannedUuid);
        });

        if (hasOurService) {
          print("Found our service on device: ${result.device.platformName}");
          connectToDevice(result.device);
          FlutterBluePlus.stopScan();
          break; // Stop after finding first matching device
        }
      }
    });

    // Stop scanning after timeout
    Future.delayed(const Duration(seconds: 10), () {
      FlutterBluePlus.stopScan();
      if (_connectionStatus == 'Scanning...') {
        _connectionStatus = 'Device not found';
        notifyListeners();
      }
    });
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      _connectionStatus = 'Connecting...';
      notifyListeners();

      // Connect to device
      await device.connect();
      _connectedDevice = device;

      // Discover services
      List<BluetoothService> services = await device.discoverServices();

      // Find our service and characteristics
      for (BluetoothService service in services) {
        String serviceUuidStr = service.uuid.toString().toLowerCase();

        // Use the same flexible UUID comparison
        bool isOurService =
            serviceUuidStr.contains(serviceUuid.toLowerCase()) ||
            serviceUuid.toLowerCase().contains(serviceUuidStr);

        if (isOurService) {
          print("Found our service: ${service.uuid}");

          for (BluetoothCharacteristic characteristic
              in service.characteristics) {
            String charUuid = characteristic.uuid.toString().toLowerCase();
            print("Found characteristic: $charUuid");

            if (charUuid.contains(rxUuid.toLowerCase()) ||
                rxUuid.toLowerCase().contains(charUuid)) {
              _rxCharacteristic = characteristic;
              print("Found RX characteristic");
            } else if (charUuid.contains(txUuid.toLowerCase()) ||
                txUuid.toLowerCase().contains(charUuid)) {
              _txCharacteristic = characteristic;
              print("Found TX characteristic");

              // Enable notifications
              try {
                await characteristic.setNotifyValue(true);
                print("Notifications enabled successfully");

                // Listen for notifications
                _notificationSubscription = characteristic.lastValueStream
                    .listen((value) {
                      if (value.isNotEmpty) {
                        try {
                          String message = utf8.decode(value);
                          _messages.add("Received: $message");
                          notifyListeners();
                        } catch (e) {
                          _messages.add("Received data: ${value.toString()}");
                          notifyListeners();
                        }
                      }
                    });
              } catch (e) {
                print("Error enabling notifications: $e");
              }
            }
          }
        }
      }

      if (_rxCharacteristic != null) {
        _connectionStatus = 'Connected';
        if (_txCharacteristic == null) {
          _messages.add("Connected but TX notifications not available");
        }
        notifyListeners();
      } else {
        _connectionStatus = 'Failed to find required characteristics';
        notifyListeners();
        disconnect();
      }
    } catch (e) {
      print("Connection error: $e");
      _connectionStatus = 'Connection failed: $e';
      notifyListeners();
      disconnect();
    }
  }

  Future<void> sendMessage(String message) async {
    if (_rxCharacteristic == null) {
      _messages.add("Cannot send - not connected");
      notifyListeners();
      return;
    }

    try {
      String messageWithNewline = '$message\n';
      await _rxCharacteristic!.write(utf8.encode(messageWithNewline));
      _messages.add("Sent: $message");
      notifyListeners();
    } catch (e) {
      _messages.add("Failed to send: $e");
      notifyListeners();
    }
  }

  Future<void> sendJson(Map<String, dynamic> jsonData) async {
    String jsonString = json.encode(jsonData);
    await sendMessage(jsonString);
  }

  void disconnect() {
    _notificationSubscription?.cancel();
    _notificationSubscription = null;

    if (_connectedDevice != null) {
      _connectedDevice!.disconnect();
      _connectedDevice = null;
    }

    _rxCharacteristic = null;
    _txCharacteristic = null;
    _connectionStatus = 'Disconnected';
    notifyListeners();
  }

  void clearResponse() {
    _messages.clear();
    notifyListeners();
  }

  BluetoothDevice? get connectedDevice => _connectedDevice;
  String get connectionStatus => _connectionStatus;
  List<String> get messages => _messages;
}
