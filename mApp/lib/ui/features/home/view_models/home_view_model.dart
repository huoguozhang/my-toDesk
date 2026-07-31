import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/services/device_history_service.dart';
import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/device.dart';
import '../../../../platform/interfaces/signaling_service.dart';
import '../../../../platform/platform_services.dart';

enum HomeConnectionStatus { idle, connecting, connected, failed }

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required PlatformServices platform,
    required DeviceHistoryService deviceHistory,
  })  : _platform = platform,
        _deviceHistory = deviceHistory;

  final PlatformServices _platform;
  final DeviceHistoryService _deviceHistory;
  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<SignalingState>? _stateSub;
  Timer? _timeoutTimer;
  String? _pendingTargetCode; // 记住发起连接时的目标设备码
  String _pendingPassword = ''; // 记住发起连接时的密码

  HomeConnectionStatus _status = HomeConnectionStatus.idle;
  HomeConnectionStatus get status => _status;

  String? _error;
  String? get error => _error;

  Device? _connectedDevice;
  Device? get connectedDevice => _connectedDevice;

  bool get isConnecting => _status == HomeConnectionStatus.connecting;

  /// 发起连接
  Future<void> connectToDevice(String targetCode, String password, {
    required String localDeviceId,
    String? fromNickname,
    int? fromUserId,
  }) async {
    // 正在连接中，忽略重复调用
    if (_status == HomeConnectionStatus.connecting) {
      AppLog.d('HomeVM', 'already connecting, ignore duplicate call');
      return;
    }

    // 取消旧的订阅，防止残留 listener
    _msgSub?.cancel();
    _stateSub?.cancel();
    _timeoutTimer?.cancel();

    _error = null;
    _status = HomeConnectionStatus.connecting;
    notifyListeners();

    AppLog.d('HomeVM', 'connectToDevice target=$targetCode localDevice=$localDeviceId password=${password.isEmpty ? "(empty→授权模式)" : "(has password)"}');

    _pendingTargetCode = targetCode;
    _pendingPassword = password;

    try {
      // 订阅连接状态
      _stateSub = _platform.signaling.onStateChange.listen((state) {
        AppLog.d('HomeVM', 'signaling state: $state');
        if (state == SignalingState.error || state == SignalingState.disconnected) {
          if (_status == HomeConnectionStatus.connecting) {
            _error = '信令连接断开';
            _status = HomeConnectionStatus.failed;
            notifyListeners();
          }
        }
      });

      await _platform.signaling.connect(
        deviceId: localDeviceId,
        connectionCode: targetCode,
      );

      AppLog.d('HomeVM', 'signaling connected, sending connect_request');

      _msgSub = _platform.signaling.onMessage.listen(_handleMessage);

      // 构建连接请求：不输入密码时走授权模式（不发 password 字段）
      final Map<String, dynamic> request = {
        'type': 'connect_request',
        'targetDeviceCode': targetCode,
        'fromDeviceCode': localDeviceId,
        if (fromNickname != null && fromNickname.isNotEmpty)
          'fromNickname': fromNickname,
        if (fromUserId != null && fromUserId > 0)
          'fromUserId': fromUserId,
      };
      if (password.isNotEmpty) {
        request['password'] = password;
      }
      _platform.signaling.send(request);

      // 60s 超时
      _timeoutTimer = Timer(const Duration(seconds: 60), () {
        if (_status == HomeConnectionStatus.connecting) {
          AppLog.d('HomeVM', 'connection timeout');
          _error = '连接超时，未收到响应';
          _status = HomeConnectionStatus.failed;
          notifyListeners();
          _platform.signaling.disconnect();
        }
      });
    } catch (e) {
      AppLog.e('HomeVM', 'connect failed', e);
      _error = '连接失败: $e';
      _status = HomeConnectionStatus.failed;
      notifyListeners();
    }
  }

  void _handleMessage(Map<String, dynamic> msg) {
    AppLog.d('HomeVM', 'received message: $msg');
    final type = msg['type'];
    if (type == 'connect_result') {
      _timeoutTimer?.cancel();
      final allowed = msg['allowed'];
      if (allowed == true) {
        final targetCode = _pendingTargetCode ?? '';
        _connectedDevice = Device(
          id: targetCode,
          code: targetCode,
          name: '远程设备 $targetCode',
          platform: 'desktop',
          online: true,
          lastConnectedAt: DateTime.now(),
          lastPassword: _pendingPassword,
        );
        _status = HomeConnectionStatus.connected;
        _error = null;
        AppLog.d('HomeVM', 'connection allowed, targetCode=$targetCode');
        // 记录到设备历史
        _deviceHistory.addOrUpdate(_connectedDevice!);
      } else {
        final reason = msg['reason']?.toString() ?? '连接被拒绝';
        _status = HomeConnectionStatus.failed;
        _error = reason;
        AppLog.d('HomeVM', 'connection rejected: $reason');
      }
      notifyListeners();
    }
  }

  /// 用户手动取消连接
  void cancelConnect() {
    AppLog.d('HomeVM', 'user cancelled connection');
    _timeoutTimer?.cancel();
    _msgSub?.cancel();
    _stateSub?.cancel();
    _platform.signaling.disconnect();
    _status = HomeConnectionStatus.idle;
    _error = null;
    notifyListeners();
  }

  /// 重置状态（离开远程页面回到首页时）
  void reset() {
    _timeoutTimer?.cancel();
    _status = HomeConnectionStatus.idle;
    _error = null;
    _connectedDevice = null;
    notifyListeners();
  }

  /// 设置本地错误（不经过网络）
  void setError(String message) {
    _error = message;
    _status = HomeConnectionStatus.failed;
    notifyListeners();
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _msgSub?.cancel();
    _stateSub?.cancel();
    super.dispose();
  }
}