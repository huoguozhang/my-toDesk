import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/config/app_config.dart';
import '../../../../platform/platform_services.dart';
import '../widgets/log_upload_dialog.dart';

/// 我的（tab 3）：账号信息与平台能力展示。
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final platform = context.read<PlatformServices>();
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        children: [
          const _SectionHeader('账号'),
          const ListTile(
            leading: CircleAvatar(child: Icon(Icons.person)),
            title: Text('未登录'),
            subtitle: Text('点击登录以同步设备'),
          ),
          const Divider(),
          const _SectionHeader('运行信息'),
          ListTile(
            leading: const Icon(Icons.settings_ethernet),
            title: const Text('环境'),
            trailing: Text(AppConfig.isDev ? '开发' : '生产'),
          ),
          ListTile(
            leading: const Icon(Icons.extension_outlined),
            title: const Text('平台能力实现'),
            trailing: Text(platform.implementationName),
          ),
          ListTile(
            leading: const Icon(Icons.checklist),
            title: const Text('支持的能力'),
            subtitle: Text(
              platform.capabilities.map((c) => c.name).join('、'),
            ),
          ),
          const Divider(),
          const _SectionHeader('工具'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('上传日志'),
            subtitle: const Text('上传本地日志供技术支持排查'),
            onTap: () => showLogUploadDialog(context),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
