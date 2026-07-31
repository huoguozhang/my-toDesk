import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/device.dart';
import '../../../features/auth/view_models/auth_view_model.dart';
import '../../remote_session/views/remote_session_page.dart';
import '../view_models/home_view_model.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 格式化设备码：只允许数字，最多 9 位
  String _formatCode(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > AppConstants.connectionCodeLength) {
      return digits.substring(0, AppConstants.connectionCodeLength);
    }
    return digits;
  }

  Future<void> _connect(HomeViewModel vm) async {
    final code = _codeController.text.trim();
    AppLog.d('HomePage', '_connect called, code="$code"');
    if (code.isEmpty) {
      vm.setError('请输入设备码');
      return;
    }

    // 在 async 操作前读取 BuildContext 依赖
    final authVm = context.read<AuthViewModel>();
    final user = authVm.user;

    final prefs = await SharedPreferences.getInstance();
    final localDeviceId = prefs.getString(AppConstants.keyDeviceCode) ?? 'mapp-${DateTime.now().millisecondsSinceEpoch}';
    AppLog.d('HomePage', 'localDeviceId=$localDeviceId');

    await vm.connectToDevice(
      code,
      _passwordController.text.trim(),
      localDeviceId: localDeviceId,
      fromNickname: user?.nickname,
      fromUserId: user?.id,
    );
  }

  void _handleConnected(Device device) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RemoteSessionPage(device: device),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.APP_NAME),
        centerTitle: true,
      ),
      body: Consumer<HomeViewModel>(
        builder: (context, vm, _) {
          // 连接成功后跳转
          if (vm.status == HomeConnectionStatus.connected &&
              vm.connectedDevice != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _handleConnected(vm.connectedDevice!);
              vm.reset();
            });
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 设备码输入框
                TextField(
                  controller: _codeController,
                  enabled: !vm.isConnecting,
                  keyboardType: TextInputType.number,
                  maxLength: AppConstants.connectionCodeLength,
                  decoration: const InputDecoration(
                    labelText: '设备码',
                    hintText: '输入 9 位设备码',
                    prefixIcon: Icon(Icons.desktop_windows),
                    counterText: '',
                  ),
                  onChanged: (v) {
                    final formatted = _formatCode(v);
                    if (formatted != v) {
                      _codeController.value = TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(
                          offset: formatted.length,
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 16),

                // 密码输入框
                TextField(
                  controller: _passwordController,
                  enabled: !vm.isConnecting,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '密码',
                    hintText: '输入连接密码（可选）',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 24),

                // 连接中状态
                if (vm.isConnecting)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('正在连接...', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),

                // 连接按钮
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: vm.isConnecting
                      ? OutlinedButton(
                          onPressed: () => vm.cancelConnect(),
                          child: const Text('取消连接', style: TextStyle(fontSize: 16)),
                        )
                      : FilledButton(
                          onPressed: () => _connect(vm),
                          child: const Text('连接', style: TextStyle(fontSize: 16)),
                        ),
                ),
                const SizedBox(height: 16),

                // 错误提示
                if (vm.error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vm.error!,
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

