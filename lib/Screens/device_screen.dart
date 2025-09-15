import 'package:bluetooth_connect_app/Providers/bluetooth_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class DeviceScreen extends StatefulWidget {
  @override
  _DeviceScreenState createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  List<Map<String, TextEditingController>> _fields = [];

  @override
  void initState() {
    super.initState();
    _addField();
  }

  @override
  void dispose() {
    for (var field in _fields) {
      field["key"]!.dispose();
      field["value"]!.dispose();
    }
    super.dispose();
  }

  void _addField() {
    setState(() {
      _fields.add({
        "key": TextEditingController(),
        "value": TextEditingController(),
      });
    });
  }

  void _removeField(int index) {
    setState(() {
      _fields[index]["key"]!.dispose();
      _fields[index]["value"]!.dispose();
      _fields.removeAt(index);
    });
  }

  Map<String, dynamic> _collectJsonData() {
    final Map<String, dynamic> jsonData = {};
    for (var field in _fields) {
      final key = field["key"]!.text.trim();
      final value = field["value"]!.text.trim();
      if (key.isNotEmpty) {
        if (value.toLowerCase() == "true") {
          jsonData[key] = true;
        } else if (value.toLowerCase() == "false") {
          jsonData[key] = false;
        } else if (int.tryParse(value) != null) {
          jsonData[key] = int.parse(value);
        } else if (double.tryParse(value) != null) {
          jsonData[key] = double.parse(value);
        } else {
          jsonData[key] = value;
        }
      }
    }
    return jsonData;
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Connected':
        return Colors.green;
      case 'Connecting...':
      case 'Scanning...':
        return Colors.orange;
      case 'Disconnected':
        return Colors.grey;
      default:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bleService = Provider.of<BLEService>(context, listen: true);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Test Bluetooth Con.',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
        ),
        actions: [
          if (bleService.connectionStatus != 'Bluetooth is off')
            IconButton(
              icon: Icon(Icons.refresh),
              tooltip: "Refresh scan",
              onPressed: () {
                bleService.disconnect();
                bleService.startScan();
              },
            ),
          if (bleService.connectionStatus == "Connected")
            IconButton(
              icon: Icon(Icons.link_off, color: Colors.redAccent),
              tooltip: "Disconnect",
              onPressed: () {
                bleService.disconnect();
              },
            ),
          if (bleService.connectionStatus == "Disconnected")
            IconButton(
              icon: Icon(Icons.link, color: Colors.redAccent),
              tooltip: "Connect",
              onPressed: () {
                bleService.startScan();
              },
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Connection status card
          SliverToBoxAdapter(
            child: Card(
              margin: EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text(
                      'Status: ${bleService.connectionStatus}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(bleService.connectionStatus),
                      ),
                    ),
                    if (bleService.connectedDevice != null &&
                        bleService.connectionStatus != 'Bluetooth is off') ...[
                      SizedBox(height: 8),
                      Text(
                        'Device: ${bleService.connectedDevice!.platformName}',
                        style: TextStyle(fontSize: 14),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // JSON fields list
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                return Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _fields[index]["key"],
                        decoration: InputDecoration(labelText: "Key"),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _fields[index]["value"],
                        decoration: InputDecoration(labelText: "Value"),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.remove_circle, color: Colors.redAccent),
                      onPressed: () => _removeField(index),
                    ),
                  ],
                );
              }, childCount: _fields.length),
            ),
          ),

          // Add field button
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextButton.icon(
                onPressed: _addField,
                icon: Icon(Icons.add, color: Colors.indigoAccent),
                label: Text(
                  "Add field",
                  style: TextStyle(fontSize: 12, color: Colors.indigoAccent),
                ),
              ),
            ),
          ),

          // Send JSON button
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ElevatedButton(
                onPressed: () {
                  final jsonData = _collectJsonData();
                  if (jsonData.isNotEmpty) {
                    bleService.sendJson(jsonData);
                    setState(() {
                      _fields.clear();
                      _addField();
                    });
                  }
                },
                child: Text("Send JSON"),
              ),
            ),
          ),

          // Messages list
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Response From Server",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete, color: Colors.redAccent),
                            tooltip: "Clear messages",
                            onPressed: bleService.clearResponse,
                          ),
                        ],
                      ),
                    ),
                    Divider(),
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        itemCount: bleService.messages.length,
                        itemBuilder: (context, index) {
                          return ListTile(
                            title: Text(bleService.messages[index]),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
