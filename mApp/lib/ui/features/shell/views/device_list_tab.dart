import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/device_history_service.dart';
import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/device.dart';
import '../../../features/auth/view_models/auth_view_model.dart';
import '../../../features/home/view_models/home_view_model.dart';
import '../../../features/remote_session/views/remote_session_page.dart';

class DeviceListTab extends StatefulWidget {
  const DeviceListTab({super.key});

  @override
  State<DeviceListTab> createState() => _DeviceListTabState();
}

class _DeviceListTabState extends State<DeviceListTab> {
  List<Device> _devices = [];
  bool _loading = true;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    final service = context.read<DeviceHistoryService>();
    final list = await service.getHistory();
    if (mounted) {
      setState(() {
        _devices = list;
        _loading = false;
      });
    }
  }

  Future<void> _deleteDevice(String code) async {
    final service = context.read<DeviceHistoryService>();
    await service.remove(code);
    await _loadDevices();
  }

  Future<void> _quickConnect(Device device) async {
    if (_connecting) return;
    setState(() => _connecting = true);

    final vm = context.read<HomeViewModel>();
    final authVm = context.read<AuthViewModel>();
    final user = authVm.user;

    final prefs = await SharedPreferences.getInstance();
    final localDeviceId = prefs.getString(AppConstants.keyDeviceCode) ??
        'mapp-${DateTime.now().millisecondsSinceEpoch}';

    AppLog.d('DeviceList', 'quickConnect code=${device.code}');

    await vm.connectToDevice(
      device.code,
      device.lastPassword ?? '',
      localDeviceId: localDeviceId,
      fromNickname: user?.nickname,
      fromUserId: user?.id,
    );

    // 监听状态变化
    void listener() {
      if (!mounted) return;
      if (vm.status == HomeConnectionStatus.connected &&
          vm.connectedDevice != null) {
        vm.removeListener(listener);
        final connectedDevice = vm.connectedDevice!;
        vm.reset();
        setState(() => _connecting = false);
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RemoteSessionPage(device: connectedDevice),
          ),
        );
      } else if (vm.status == HomeConnectionStatus.failed) {
        vm.removeListener(listener);
        setState(() => _connecting = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(vm.error ?? '连接失败')),
          );
        }
      }
    }

    // 如果已经是终态（同步响应），直接处理
    if (vm.status == HomeConnectionStatus.connected &&
        vm.connectedDevice != null) {
      final connectedDevice = vm.connectedDevice!;
      vm.reset();
      setState(() => _connecting = false);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RemoteSessionPage(device: connectedDevice),
        ),
      );
    } else if (vm.status == HomeConnectionStatus.failed) {
      setState(() => _connecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vm.error ?? '连接失败')),
      );
    } else {
      vm.addListener(listener);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的设备'),
        centerTitle: false,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _devices.isEmpty
              ? const Center(
                  child: Text(
                    '暂无连接记录',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                )
              : Stack(
                  children: [
                    ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _devices.length,
                      itemBuilder: (context, index) {
                        final device = _devices[index];
                        return _DeviceListItem(
                          device: device,
                          onDelete: () => _deleteDevice(device.code),
                          onTap: () => _quickConnect(device),
                        );
                      },
                    ),
                    if (_connecting)
                      Container(
                        color: Colors.black26,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 12),
                              Text(
                                '正在连接...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _DeviceListItem extends StatelessWidget {
  const _DeviceListItem({
    required this.device,
    required this.onDelete,
    required this.onTap,
  });

  final Device device;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final timeStr = device.lastConnectedAt != null
        ? _formatTime(device.lastConnectedAt!)
        : '';

    return Dismissible(
      key: Key(device.code),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: ListTile(
        leading: Icon(
          device.platform == 'desktop'
              ? Icons.desktop_windows
              : Icons.phone_iphone,
          size: 32,
          color: const Color(0xFF2B6FF2),
        ),
        title: Text(
          device.name,
          style: const TextStyle(fontSize: 14),
        ),
        subtitle: Text(
          '设备码: ${device.code}${timeStr.isNotEmpty ? ' · $timeStr' : ''}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7A8F)),
        ),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF6B7A8F)),
        onTap: onTap,
        onLongPress: () => _showDeleteConfirm(context),
      ),
    );
  }

  void _showDeleteConfirm(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除设备'),
        content: Text('确定删除 ${device.name} 的连接记录？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onDelete();
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes}分钟前';
    if (diff.inDays < 1) return '${diff.inHours}小时前';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    return '${dt.month}/${dt.day}';
  }
}
