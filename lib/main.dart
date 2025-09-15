import 'package:bluetooth_connect_app/Providers/bluetooth_provider.dart';
import 'package:bluetooth_connect_app/Screens/device_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => BLEService()..init(),
      child: MaterialApp(
        title: 'Test Bluetooth Connection',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          visualDensity: VisualDensity.adaptivePlatformDensity,
        ),
        home: DeviceScreen(),
      ),
    );
  }
}
