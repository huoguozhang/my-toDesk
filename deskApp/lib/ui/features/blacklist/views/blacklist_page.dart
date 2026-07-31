import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/local_security_service.dart';
import '../view_models/blacklist_view_model.dart';

class BlacklistPage extends StatelessWidget {
  const BlacklistPage({super.key, required this.deviceCode});
  final String deviceCode;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => BlacklistViewModel(
        localSecurity: context.read<LocalSecurityService>(),
      ),
      child: const _BlacklistBody(),
    );
  }
}

class _BlacklistBody extends StatelessWidget {
  const _BlacklistBody();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BlacklistViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('黑名单管理')),
      body: vm.loading
          ? const Center(child: CircularProgressIndicator())
          : vm.items.isEmpty
              ? const Center(child: Text('暂无黑名单', style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: vm.items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final item = vm.items[index];
                    return ListTile(
                      leading: Icon(
                        item.blockType == 1 ? Icons.person_off : Icons.devices_other,
                        color: Colors.red,
                      ),
                      title: Text(item.blockTarget),
                      subtitle: Text(item.blockTypeLabel),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        tooltip: '解除拉黑',
                        onPressed: () => _confirmRemove(context, vm, item.id),
                      ),
                    );
                  },
                ),
    );
  }

  void _confirmRemove(BuildContext context, BlacklistViewModel vm, String id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('确认解除'),
        content: const Text('确定要解除拉黑吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              vm.remove(id);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}
