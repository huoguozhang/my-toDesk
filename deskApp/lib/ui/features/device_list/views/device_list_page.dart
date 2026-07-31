import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_service.dart';

class DeviceListPage extends StatefulWidget {
  const DeviceListPage({super.key});

  @override
  State<DeviceListPage> createState() => _DeviceListPageState();
}

class _DeviceListPageState extends State<DeviceListPage> {
  List<dynamic> _devices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _loading = true);
    try {
      final api = context.read<ApiService>();
      final data = await api.getMyDevices();
      setState(() {
        _devices = (data['list'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '设备列表',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              IconButton(
                onPressed: _loadDevices,
                icon: const Icon(Icons.refresh),
                tooltip: '刷新',
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_devices.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 60),
                child: Text('暂无连接记录', style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _devices.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, index) {
                  final device = _devices[index] as Map<String, dynamic>;
                  return ListTile(
                    leading: _platformIcon(device['platform'] ?? ''),
                    title: Text(device['deviceName'] ?? '未命名设备'),
                    subtitle: Text('设备码: ${device['deviceCode'] ?? ''}'),
                    trailing: Text(
                      device['platform'] ?? '',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _platformIcon(String platform) {
    switch (platform) {
      case 'macos':
        return const Icon(Icons.desktop_mac, color: Colors.blueAccent);
      case 'windows':
        return const Icon(Icons.desktop_windows, color: Colors.blue);
      case 'ios':
        return const Icon(Icons.phone_iphone, color: Colors.grey);
      case 'android':
        return const Icon(Icons.phone_android, color: Colors.green);
      default:
        return const Icon(Icons.devices, color: Colors.grey);
    }
  }
}