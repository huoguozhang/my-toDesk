import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/device.dart';
import '../../../../domain/use_cases/disconnect_remote_use_case.dart';
import '../../../../platform/models/platform_models.dart';
import '../../../../platform/platform_services.dart';
import '../view_models/remote_session_view_model.dart';
import 'remote_control_surface.dart';

/// 远程会话控制页：展示远端画面并把手势转为控制事件下发。
class RemoteSessionPage extends StatelessWidget {
  const RemoteSessionPage({super.key, required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RemoteSessionViewModel>(
      create: (ctx) => RemoteSessionViewModel(
        device: device,
        disconnectUseCase: ctx.read<DisconnectRemoteUseCase>(),
        platform: ctx.read<PlatformServices>(),
      )..start(),
      child: _RemoteSessionScaffold(device: device),
    );
  }
}

class _RemoteSessionScaffold extends StatefulWidget {
  const _RemoteSessionScaffold({required this.device});

  final Device device;

  @override
  State<_RemoteSessionScaffold> createState() => _RemoteSessionScaffoldState();
}

class _RemoteSessionScaffoldState extends State<_RemoteSessionScaffold> {
  bool _wiredCallback = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_wiredCallback) {
      _wiredCallback = true;
      final vm = context.read<RemoteSessionViewModel>();
      vm.onRemoteDisconnected = () {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('对方已断开连接')),
        );
        Navigator.of(context).pop();
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RemoteSessionViewModel>();
    final remoteView = context.read<PlatformServices>().rtc.buildRemoteVideoView();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.device.name),
        actions: [
          IconButton(
            tooltip: '断开',
            icon: const Icon(Icons.call_end, color: Colors.redAccent),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
      body: _buildBody(context, vm, remoteView),
    );
  }

  Widget _buildBody(
    BuildContext context,
    RemoteSessionViewModel vm,
    Widget remoteView,
  ) {
    final builders = <RtcConnectionState, WidgetBuilder>{
      RtcConnectionState.connecting: (_) => const _CenterHint(
            icon: Icons.sync,
            text: '连接中…',
          ),
      RtcConnectionState.idle: (_) => const _CenterHint(
            icon: Icons.sync,
            text: '连接中…',
          ),
      RtcConnectionState.failed: (_) => _CenterHint(
            icon: Icons.error_outline,
            text: vm.error ?? '连接失败',
          ),
      RtcConnectionState.disconnected: (_) => const _CenterHint(
            icon: Icons.link_off,
            text: '已断开',
          ),
      RtcConnectionState.connected: (_) => RemoteControlSurface(
            remoteView: remoteView,
            onControl: vm.sendControl,
          ),
    };
    return builders[vm.rtcState]!.call(context);
  }
}

/// 居中提示（加载 / 错误 / 断开）。
class _CenterHint extends StatelessWidget {
  const _CenterHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white54, size: 40),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}
