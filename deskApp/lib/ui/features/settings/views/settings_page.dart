import 'package:flutter/material.dart';

import '../widgets/log_upload_dialog.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '高级设置',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('上传日志'),
            subtitle: const Text('将本地日志上传至服务端，供技术支持排查问题'),
            onTap: () => showLogUploadDialog(context),
          ),
        ],
      ),
    );
  }
}
