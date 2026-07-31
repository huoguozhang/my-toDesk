import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/remote_session.dart';
import '../view_models/controlled_session_view_model.dart';

/// 被控端会话页：显示"正在被控制"状态，提供断开按钮
class ControlledSessionPage extends StatelessWidget {
  const ControlledSessionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ControlledSessionViewModel>();

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStateIcon(context, vm.state),
                const SizedBox(height: 24),
                Text(
                  _stateLabel(vm.state),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (vm.session != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '主控端：${vm.session!.controllerDeviceId}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 32),
                if (vm.state == SessionState.connected ||
                    vm.state == SessionState.connecting)
                  OutlinedButton.icon(
                    onPressed: () => vm.stop(),
                    icon: const Icon(Icons.call_end),
                    label: const Text('断开连接'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStateIcon(BuildContext context, SessionState state) {
    switch (state) {
      case SessionState.connected:
        return Icon(
          Icons.screen_share,
          size: 72,
          color: Theme.of(context).colorScheme.primary,
        );
      case SessionState.connecting:
        return const SizedBox(
          width: 72,
          height: 72,
          child: CircularProgressIndicator(strokeWidth: 3),
        );
      default:
        return Icon(Icons.screen_share_outlined, size: 72,
            color: Theme.of(context).colorScheme.outline);
    }
  }

  String _stateLabel(SessionState state) {
    switch (state) {
      case SessionState.connected:
        return '正在被远程控制';
      case SessionState.connecting:
        return '连接中...';
      case SessionState.error:
        return '连接出错';
      default:
        return '等待连接';
    }
  }
}
