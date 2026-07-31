import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/remote_session.dart';
import '../../controlled_session/view_models/controlled_session_view_model.dart';
import '../../../../platform/interfaces/input_injection_service.dart';
import '../../../../ui/core/widgets/clickable.dart';
import '../../blacklist/views/blacklist_page.dart';
import '../../security/views/permanent_password_dialog.dart';
import '../widgets/connect_request_dialog.dart';
import '../view_models/home_view_model.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _connecting = false;
  String? _connectError;
  bool _wiredCallbacks = false;
  bool _obscureRandom = true;
  bool _obscurePermanent = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_wiredCallbacks) {
      _wiredCallbacks = true;
      final vm = context.read<HomeViewModel>();
      vm.onConnectRequest = _showConnectRequestDialog;
      vm.onConnectResult = _handleConnectResult;
      vm.onWebRtcSignal = (msg) {
        final controlledVm = context.read<ControlledSessionViewModel>();
        controlledVm.handleSignalingMessage(msg);
      };
      vm.onControllerAccepted = (deviceCode, nickname) {
        final controlledVm = context.read<ControlledSessionViewModel>();
        controlledVm.setControllerInfo(deviceCode, nickname);
      };
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<HomeViewModel>().refreshPermissionStatus();
    }
  }

  void _showConnectRequestDialog(Map<String, dynamic> request) {
    if (!mounted) return;
    final vm = context.read<HomeViewModel>();
    final fromDeviceCode = request['fromDeviceCode']?.toString() ?? '';
    final fromNickname = request['fromNickname']?.toString() ?? '未知用户';
    final fromUserId = request['fromUserId'] is int ? request['fromUserId'] as int : null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConnectRequestDialog(
        requestId: fromDeviceCode,
        fromDeviceCode: fromDeviceCode,
        fromNickname: fromNickname,
        onAccept: () => vm.respondToConnectRequest(fromDeviceCode, 'accept', fromNickname: fromNickname),
        onReject: () => vm.respondToConnectRequest(fromDeviceCode, 'reject'),
        onBlock: (blockType) => vm.respondToConnectRequest(
          fromDeviceCode, 'block',
          blockType: blockType, fromUserId: fromUserId,
        ),
      ),
    );
  }

  /// 主控端收到连接结果
  void _handleConnectResult(Map<String, dynamic> result) {
    if (!mounted) return;
    setState(() => _connecting = false);

    final allowed = result['allowed'] == true;
    final reason = result['reason']?.toString() ?? '';

    if (allowed) {
      setState(() => _connectError = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('验证通过，正在建立连接...')),
      );
    } else {
      setState(() {
        _connectError = switch (reason) {
          'need_confirm' => '已发送请求，等待对方确认...',
          'blocked' => '已被对方拉黑',
          'wrong_password' => '密码错误',
          'no_method' => '对方未开启任何连接方式',
          'reject' => '对方拒绝了连接',
          _ => '连接失败',
        };
      });
    }
  }

  Future<void> _connect() async {
    final code = _codeController.text.replaceAll(RegExp(r'[\s\-]'), '').trim();
    if (code.length != 9) {
      setState(() => _connectError = '请输入9位设备码');
      return;
    }
    setState(() { _connecting = true; _connectError = null; });

    final vm = context.read<HomeViewModel>();
    vm.connectToDevice(code, _passwordController.text.trim());

    // 30秒超时
    Future.delayed(const Duration(seconds: 30), () {
      if (mounted && _connecting) {
        setState(() {
          _connecting = false;
          _connectError = '连接超时，对方可能不在线';
        });
      }
    });
  }

  void _saveFlags({bool? random, bool? permanent, bool? confirm}) {
    AppLog.d('HomePage', '_saveFlags called: random=$random, permanent=$permanent, confirm=$confirm');
    final vm = context.read<HomeViewModel>();
    final s = vm.securitySetting;
    vm.setSecurityFlags(
      enableRandom: random ?? s?.enableRandom ?? false,
      enablePermanent: permanent ?? s?.enablePermanent ?? false,
      enableConfirm: confirm ?? s?.enableConfirm ?? false,
    );
  }

  void _showSetPasswordDialog() {
    showDialog(
      context: context,
      builder: (_) => PermanentPasswordDialog(
        onConfirm: (pwd) => context.read<HomeViewModel>().setPermanentPassword(pwd),
      ),
    );
  }

  String _fmtCode(String code) {
    if (code.length == 9) return '${code.substring(0, 3)} ${code.substring(3, 6)} ${code.substring(6)}';
    return code;
  }

  String _fmtTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    final s = vm.securitySetting;
    final controlledVm = context.watch<ControlledSessionViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controlledVm.state == SessionState.connected)
                  _buildControlledBanner(controlledVm),
                _buildLocalCard(vm, s),
                const SizedBox(height: 16),
                _buildRemoteCard(vm),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════
  //  正在被控制横幅
  // ══════════════════════════════════════════
  Widget _buildControlledBanner(ControlledSessionViewModel controlledVm) {
    final nickname = controlledVm.controllerNickname ?? '未知用户';
    final deviceCode = controlledVm.controllerDeviceId ?? '';
    final fmtDeviceCode = deviceCode.length == 9
        ? '${deviceCode.substring(0, 3)} ${deviceCode.substring(3, 6)} ${deviceCode.substring(6)}'
        : deviceCode;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F7FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF91D5FF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.screen_share, size: 18, color: Color(0xFF1890FF)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '正在被 $nickname (设备码: $fmtDeviceCode) 控制',
              style: const TextStyle(fontSize: 13, color: Color(0xFF1A2332)),
            ),
          ),
          Clickable(
            onTap: () => controlledVm.stop(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4D4F),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text('断开',
                  style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  卡片1：允许控制本设备
  // ══════════════════════════════════════════
  Widget _buildLocalCard(HomeViewModel vm, dynamic s) {
    final enabled = s != null && (s.enableRandom || s.enablePermanent || s.enableConfirm);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                const Text('允许控制本设备',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF1A2332))),
                const SizedBox(width: 8),
                _MiniSwitch(
                  value: enabled,
                  onChanged: (v) {
                    if (v) {
                      _saveFlags(random: true);
                    } else {
                      _saveFlags(random: false, permanent: false, confirm: false);
                    }
                  },
                ),
                if (vm.permissionStatus != AccessibilityPermissionStatus.granted) ...[
                  const SizedBox(width: 8),
                  Clickable(
                    onTap: () => vm.requestPermission(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7E6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning_amber_rounded, size: 12, color: Colors.amber.shade800),
                          const SizedBox(width: 4),
                          Text('需要辅助功能权限',
                            style: TextStyle(fontSize: 11, color: Colors.amber.shade800)),
                        ],
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.shield_outlined, size: 18, color: Color(0xFF8A99A9)),
                  tooltip: '黑名单',
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: vm.connectionCode.isEmpty ? null : () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => BlacklistPage(deviceCode: vm.connectionCode))),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFF0F2F5)),

          _rowItem(
            label: '设备代码',
            child: Row(
              children: [
                Text(_fmtCode(vm.connectionCode),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF1A2332), letterSpacing: 1)),
                const SizedBox(width: 8),
                _tapIcon(Icons.copy_outlined, () {
                  Clipboard.setData(ClipboardData(text: vm.connectionCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制'), duration: Duration(seconds: 1)));
                }),
              ],
            ),
          ),

          const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFF0F2F5)),

          _rowItem(
            label: '临时密码',
            child: Row(
              children: [
                _MiniSwitch(
                  value: s?.enableRandom ?? false,
                  onChanged: (v) => _saveFlags(random: v),
                ),
                const SizedBox(width: 4),
                if (s != null && s.enableRandom)
                  Text(
                    _obscureRandom ? '••••••' : (s.randomPassword ?? ''),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFF1A2332), letterSpacing: 1),
                  )
                else
                  const Text('已关闭', style: TextStyle(fontSize: 13, color: Color(0xFFB0B8C4))),
                const SizedBox(width: 8),
                if (s != null && s.enableRandom) ...[
                  _tapIcon(
                    _obscureRandom ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    () => setState(() => _obscureRandom = !_obscureRandom),
                  ),
                  const SizedBox(width: 8),
                  _tapIcon(Icons.refresh, () => vm.refreshRandomPassword()),
                ],
              ],
            ),
            trailing: s != null && s.enableRandom && (s.randomExpiresIn ?? 0) > 0
                ? Text('${_fmtTime(s.randomExpiresIn!)} 后刷新',
                    style: const TextStyle(fontSize: 11, color: Colors.orange))
                : null,
          ),

          const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFF0F2F5)),

          _rowItem(
            label: '长期密码',
            child: Row(
              children: [
                _MiniSwitch(
                  value: s?.enablePermanent ?? false,
                  onChanged: (v) => _saveFlags(permanent: v),
                ),
                const SizedBox(width: 4),
                if (s != null && s.enablePermanent)
                  Text(
                    _obscurePermanent ? '••••••' : (s.permanentPassword ?? '未设置'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFF1A2332), letterSpacing: 1),
                  )
                else
                  const Text('已关闭', style: TextStyle(fontSize: 13, color: Color(0xFFB0B8C4))),
                const SizedBox(width: 8),
                if (s != null && s.enablePermanent) ...[
                  _tapIcon(
                    _obscurePermanent ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    () => setState(() => _obscurePermanent = !_obscurePermanent),
                  ),
                  const SizedBox(width: 8),
                  Clickable(
                    onTap: _showSetPasswordDialog,
                    child: Text(s.hasPermanent ? '修改' : '设置',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF2B6FF2))),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowItem({required String label, required Widget child, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 64, child: Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7A8F)))),
              Expanded(child: child),
            ],
          ),
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(left: 64, top: 2), child: trailing),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════
  //  卡片2：远程控制设备
  // ══════════════════════════════════════════
  Widget _buildRemoteCard(HomeViewModel vm) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('远程控制设备',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF1A2332))),
              const SizedBox(width: 8),
              if (vm.status == ConnectionStatus.connected || vm.status == ConnectionStatus.connecting)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 6, height: 6,
                    decoration: const BoxDecoration(color: Color(0xFF52C41A), shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  const Text('已准备好连接', style: TextStyle(fontSize: 12, color: Color(0xFF52C41A))),
                ])
              else
                Clickable(
                  onTap: vm.retry,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.error_outline, size: 14, color: Colors.orange),
                    const SizedBox(width: 4),
                    const Text('连接断开，点击重试', style: TextStyle(fontSize: 12, color: Colors.orange)),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _codeController,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '请输入9位设备码',
                      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFB0B8C4)),
                      filled: true,
                      fillColor: const Color(0xFFF5F7FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFD9DEE3)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFD9DEE3)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF2B6FF2), width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 11,
                    buildCounter: (_, {required int currentLength, required bool isFocused, required int? maxLength}) => null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 40,
                width: 120,
                child: TextField(
                  controller: _passwordController,
                  obscureText: true,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '密码（可选）',
                    hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFB0B8C4)),
                    filled: true,
                    fillColor: const Color(0xFFF5F7FA),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD9DEE3)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD9DEE3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF2B6FF2), width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 40,
                width: 72,
                child: FilledButton(
                  onPressed: _connecting ? null : _connect,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2B6FF2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: EdgeInsets.zero,
                    elevation: 0,
                  ),
                  child: _connecting
                      ? const SizedBox(width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('连接', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),

          if (_connectError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_connectError!,
                style: TextStyle(fontSize: 12,
                  color: _connectError!.contains('等待') ? Colors.orange : Colors.red)),
            ),
        ],
      ),
    );
  }

  // ══════ 工具 ══════
  Widget _tapIcon(IconData icon, VoidCallback onTap) {
    return Clickable(
      onTap: onTap,
      child: Icon(icon, size: 16, color: const Color(0xFF8A99A9)),
    );
  }
}

/// 自定义小开关，36x20，点击区域完整
class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Clickable(
      onTap: () {
        AppLog.d('MiniSwitch', 'tapped, current value=$value, will change to ${!value}');
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 36,
        height: 20,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: value ? const Color(0xFF2B6FF2) : const Color(0xFFD9DEE3),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 16,
            height: 16,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
