import 'package:flutter/material.dart';

/// 无密码模式下，被控端收到连接请求时弹出的确认对话框
class ConnectRequestDialog extends StatelessWidget {
  const ConnectRequestDialog({
    super.key,
    required this.requestId,
    required this.fromDeviceCode,
    required this.fromNickname,
    required this.onAccept,
    required this.onReject,
    required this.onBlock,
  });

  final String requestId;
  final String fromDeviceCode;
  final String fromNickname;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final void Function(int blockType) onBlock;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('连接请求'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('来自: $fromNickname'),
          const SizedBox(height: 4),
          Text('设备码: $fromDeviceCode', style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 12),
          const Text('是否允许对方连接到你的设备？'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            _showBlockOptions(context);
          },
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('拉黑'),
        ),
        OutlinedButton(
          onPressed: () {
            Navigator.pop(context);
            onReject();
          },
          child: const Text('拒绝'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            onAccept();
          },
          child: const Text('接受'),
        ),
      ],
    );
  }

  void _showBlockOptions(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('选择拉黑方式'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_off),
              title: const Text('按用户拉黑'),
              subtitle: const Text('该用户的所有设备都无法连接'),
              onTap: () {
                Navigator.pop(context);
                onBlock(1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.devices_other),
              title: const Text('按设备拉黑'),
              subtitle: const Text('仅拉黑该设备码'),
              onTap: () {
                Navigator.pop(context);
                onBlock(2);
              },
            ),
          ],
        ),
      ),
    );
  }
}
