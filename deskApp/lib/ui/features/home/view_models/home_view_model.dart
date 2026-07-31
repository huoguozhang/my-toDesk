import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_service.dart';
import '../../../../core/utils/app_log.dart';
import '../../../../core/services/local_security_service.dart';
import '../../../../domain/models/blacklist_item.dart';
import '../../../../domain/models/security_setting.dart';
import '../../../../platform/interfaces/signaling_service.dart';
import '../../../../platform/platform_services.dart';

/// 连接状态
enum ConnectionStatus {
  connecting,
  connected,
  localNetworkError,
  serverError,
  disconnected,
}

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required PlatformServices platform,
    required ApiService api,
    required LocalSecurityService localSecurity,
  })  : _platform = platform,
        _api = api,
        _localSecurity = localSecurity {
    _init();
  }

  final PlatformServices _platform;
  final ApiService _api;
  final LocalSecurityService _localSecurity;

  String _deviceId = '';
  String _connectionCode = '';
  ConnectionStatus _status = ConnectionStatus.connecting;
  String? _errorDetail;
  AccessibilityPermissionStatus _permissionStatus =
      AccessibilityPermissionStatus.unknown;
  SecuritySetting? _securitySetting;
  Timer? _securityRefreshTimer;
  Timer? _reconnectTimer;
  StreamSubscription? _messageSubscription;
  StreamSubscription? _stateSubscription;

  // 被控端收到需要用户确认的连接请求时触发
  void Function(Map<String, dynamic> request)? onConnectRequest;
  // 主控端收到连接结果回调
  void Function(Map<String, dynamic> result)? onConnectResult;
  // WebRTC 信令消息转发（offer/candidate/answer/bye）
  void Function(Map<String, dynamic> message)? onWebRtcSignal;
  // 被控端接受连接后回调（通知 UI 展示"正在被控制"指示器）
  void Function(String deviceCode, String? nickname)? onControllerAccepted;

  String get deviceId => _deviceId;
  String get connectionCode => _connectionCode;
  ConnectionStatus get status => _status;
  String? get errorDetail => _errorDetail;
  AccessibilityPermissionStatus get permissionStatus => _permissionStatus;
  SecuritySetting? get securitySetting => _securitySetting;

  Future<void> _init() async {
    AppLog.d('HomeVM', '_init started');
    _deviceId = 'desk-${DateTime.now().millisecondsSinceEpoch}';
    _connectionCode = await _getOrGenerateDeviceCode();
    AppLog.d('HomeVM', 'deviceId=$_deviceId, connectionCode=$_connectionCode');
    await _healPermissionState();
    await refreshPermissionStatus();
    notifyListeners();

    await _connectWithHealthCheck();
    await _loadSecuritySetting();
    AppLog.d('HomeVM', '_init completed, status=$_status');
  }

  /// 健康检查 + 连接 ws
  Future<void> _connectWithHealthCheck() async {
    _status = ConnectionStatus.connecting;
    _errorDetail = null;
    notifyListeners();

    AppLog.d('HomeVM', 'health check starting...');
    try {
      final healthy = await _api.healthCheck();
      if (!healthy) {
        AppLog.d('HomeVM', 'health check returned unhealthy');
        _status = ConnectionStatus.serverError;
        _errorDetail = '系统异常，服务端无响应';
        notifyListeners();
        _scheduleReconnect();
        return;
      }
      AppLog.d('HomeVM', 'health check passed');
    } on DioException catch (e) {
      AppLog.e('HomeVM', 'health check DioException', e);
      _status = ConnectionStatus.localNetworkError;
      _errorDetail = '网络异常，无法连接服务器';
      notifyListeners();
      _scheduleReconnect();
      return;
    } catch (e) {
      AppLog.e('HomeVM', 'health check error', e);
      _status = ConnectionStatus.localNetworkError;
      _errorDetail = '网络异常，无法连接服务器';
      notifyListeners();
      _scheduleReconnect();
      return;
    }

    AppLog.d('HomeVM', 'connecting signaling ws, deviceId=$_deviceId, code=$_connectionCode');
    try {
      await _platform.signaling.connect(
        deviceId: _deviceId,
        connectionCode: _connectionCode,
      );

      _messageSubscription = _platform.signaling.onMessage.listen(_handleWsMessage);
      _stateSubscription = _platform.signaling.onStateChange.listen(_handleStateChange);

      _status = ConnectionStatus.connected;
      _errorDetail = null;
      AppLog.d('HomeVM', 'signaling connected, status=connected');
      notifyListeners();
    } catch (e) {
      AppLog.e('HomeVM', 'signaling connect failed', e);
      _status = ConnectionStatus.serverError;
      _errorDetail = '信令连接失败: $e';
      notifyListeners();
      _scheduleReconnect();
    }
  }

  void _handleStateChange(SignalingState state) {
    switch (state) {
      case SignalingState.connected:
        _status = ConnectionStatus.connected;
        _errorDetail = null;
        notifyListeners();
        break;
      case SignalingState.disconnected:
      case SignalingState.error:
        _status = ConnectionStatus.disconnected;
        _errorDetail = '连接已断开，正在重连...';
        notifyListeners();
        _scheduleReconnect();
        break;
      case SignalingState.connecting:
        break;
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_disposed) {
        _connectWithHealthCheck();
      }
    });
  }

  Future<void> retry() async {
    _reconnectTimer?.cancel();
    await _connectWithHealthCheck();
  }

  // --- 安全设置（本地） ---

  Future<void> _loadSecuritySetting() async {
    _securitySetting = await _localSecurity.loadSetting();
    _startSecurityCountdown();
    notifyListeners();
  }

  Future<void> refreshRandomPassword() async {
    await _localSecurity.refreshRandomPassword();
    _securitySetting = await _localSecurity.loadSetting();
    _startSecurityCountdown();
    notifyListeners();
  }

  Future<void> setSecurityFlags({
    required bool enableRandom,
    required bool enablePermanent,
    required bool enableConfirm,
  }) async {
    await _localSecurity.saveFlags(
      enableRandom: enableRandom,
      enablePermanent: enablePermanent,
      enableConfirm: enableConfirm,
    );
    _securitySetting = await _localSecurity.loadSetting();
    _startSecurityCountdown();
    notifyListeners();
  }

  Future<void> setPermanentPassword(String password) async {
    await _localSecurity.setPermanentPassword(password);
    _securitySetting = await _localSecurity.loadSetting();
    notifyListeners();
  }

  void _startSecurityCountdown() {
    _securityRefreshTimer?.cancel();
    if (_securitySetting?.enableRandom == true &&
        (_securitySetting?.randomExpiresIn ?? 0) > 0) {
      _securityRefreshTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final current = _securitySetting?.randomExpiresIn ?? 0;
        if (current <= 1) {
          _securityRefreshTimer?.cancel();
          refreshRandomPassword();
        } else {
          _securitySetting =
              _securitySetting!.copyWith(randomExpiresIn: current - 1);
          notifyListeners();
        }
      });
    }
  }

  // --- 连接逻辑（通过 WS） ---

  /// 主控端发起连接：通过 WS 发送 connect_request 给被控端
  void connectToDevice(String targetCode, String password) {
    final msg = {
      'type': 'connect_request',
      'targetDeviceCode': targetCode,
      'fromDeviceCode': _connectionCode,
      'password': password,
    };
    _platform.signaling.send(msg);
  }

  void _handleWsMessage(Map<String, dynamic> message) async {
    final type = message['type'];
    AppLog.d('HomeVM', 'received ws message: type=$type, full=$message');
    switch (type) {
      case 'connect_request':
        // 被控端收到连接请求 → 本地验证
        await _handleIncomingConnectRequest(message);
        break;
      case 'connect_result':
        // 主控端收到连接结果
        onConnectResult?.call(message);
        break;
      case 'offer':
      case 'candidate':
      case 'answer':
      case 'bye':
        // WebRTC 信令消息转发给被控/主控会话
        AppLog.d('HomeVM', 'forwarding WebRTC signal: type=$type');
        onWebRtcSignal?.call(message);
        break;
    }
  }

  /// 被控端处理收到的 connect_request：本地验证后自动回复或弹窗
  Future<void> _handleIncomingConnectRequest(
      Map<String, dynamic> message) async {
    final fromDeviceCode = message['fromDeviceCode']?.toString() ?? '';
    final password = message['password']?.toString() ?? '';
    final fromUserId =
        message['fromUserId'] is int ? message['fromUserId'] as int : null;

    final result = await _localSecurity.verify(
      password: password,
      fromDeviceCode: fromDeviceCode,
      fromUserId: fromUserId,
    );

    if (result['allowed'] == true) {
      final fromNickname = message['fromNickname']?.toString();
      onControllerAccepted?.call(fromDeviceCode, fromNickname);
      _sendConnectResponse(fromDeviceCode: fromDeviceCode, action: 'accept');
    } else if (result['reason'] == 'need_confirm') {
      final fromNickname = message['fromNickname']?.toString() ?? '未知用户';
      onConnectRequest?.call({
        'fromDeviceCode': fromDeviceCode,
        'fromNickname': fromNickname,
        'fromUserId': fromUserId,
      });
    } else {
      _sendConnectResponse(
        fromDeviceCode: fromDeviceCode,
        action: 'reject',
        reason: result['reason'] as String?,
      );
    }
  }

  /// 回复连接请求（被控端 → server → 主控端）
  void respondToConnectRequest(
    String fromDeviceCode,
    String action, {
    String? reason,
    String? fromNickname,
    int blockType = 2,
    int? fromUserId,
  }) {
    _sendConnectResponse(
      fromDeviceCode: fromDeviceCode,
      action: action,
      reason: reason,
    );

    if (action == 'accept') {
      onControllerAccepted?.call(fromDeviceCode, fromNickname);
    }

    // 拉黑时加入本地黑名单
    if (action == 'block') {
      final item = BlacklistItem.create(
        blockType: blockType,
        blockUserId: fromUserId ?? 0,
        blockDeviceCode: fromDeviceCode,
      );
      _localSecurity.addBlacklist(item);
    }
  }

  void _sendConnectResponse({
    required String fromDeviceCode,
    required String action,
    String? reason,
  }) {
    final response = {
      'type': 'connect_response',
      'fromDeviceCode': fromDeviceCode,
      'action': action,
      if (reason != null) 'reason': reason,
    };
    _platform.signaling.send(response);
  }

  // --- 设备码生成 ---

  Future<String> _getOrGenerateDeviceCode() async {
    final prefs = await SharedPreferences.getInstance();
    final existingCode = prefs.getString(AppConstants.keyDeviceCode);
    if (existingCode != null && existingCode.isNotEmpty) {
      return existingCode;
    }
    final fingerprint = await _getHardwareFingerprint();
    final code = _fingerprintToCode(fingerprint, 0);
    final success = await prefs.setString(AppConstants.keyDeviceCode, code);
    if (!success) {
      AppLog.e('HomeVM', 'device code persist failed, retrying', null);
      await prefs.setString(AppConstants.keyDeviceCode, code);
    }
    return code;
  }

  Future<String> _getHardwareFingerprint() async {
    try {
      if (Platform.isMacOS) {
        final result =
            await Process.run('ioreg', ['-rd1', '-c', 'IOPlatformExpertDevice']);
        final output = result.stdout as String;
        final match =
            RegExp(r'"IOPlatformUUID"\s*=\s*"([^"]+)"').firstMatch(output);
        if (match != null) return match.group(1)!;
      }
    } catch (_) {}
    // fallback: 用 hostname 生成固定指纹（不含时间戳，保证每次相同）
    return '${Platform.localHostname}-fallback';
  }

  String _fingerprintToCode(String fingerprint, int nonce) {
    final input = nonce == 0
        ? '$fingerprint${AppConstants.deviceCodeSalt}'
        : '$fingerprint${AppConstants.deviceCodeSalt}$nonce';
    final hash = sha256.convert(utf8.encode(input)).toString();
    final digits = hash.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 9) return digits.substring(0, 9);
    final bytes = sha256.convert(utf8.encode(input)).bytes;
    final buf = StringBuffer();
    for (final b in bytes) {
      buf.write((b % 10).toString());
      if (buf.length >= 9) break;
    }
    return buf.toString().substring(0, 9);
  }

  Future<String> regenerateDeviceCode(int nonce) async {
    final fingerprint = await _getHardwareFingerprint();
    final code = _fingerprintToCode(fingerprint, nonce);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyDeviceCode, code);
    _connectionCode = code;
    notifyListeners();
    return code;
  }

  // --- 权限 ---

  Future<void> _healPermissionState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final channelWorked = prefs.getBool('channel_ever_worked') ?? false;
      final hasPrompted =
          prefs.getBool('accessibility_permission_prompted') ?? false;
      if (hasPrompted && !channelWorked) {
        await prefs.remove('accessibility_permission_prompted');
      }
    } catch (_) {}
  }

  Future<void> refreshPermissionStatus() async {
    _permissionStatus = await _platform.inputInjection.checkPermission();
    notifyListeners();
  }

  Future<void> requestPermission() async {
    AppLog.d('HomeVM', 'requestPermission called, current status=$_permissionStatus');
    await _platform.inputInjection.requestPermission();
    await Future.delayed(const Duration(milliseconds: 500));
    await refreshPermissionStatus();
    AppLog.d('HomeVM', 'requestPermission done, new status=$_permissionStatus');
  }

  // --- 生命周期 ---

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _securityRefreshTimer?.cancel();
    _reconnectTimer?.cancel();
    _messageSubscription?.cancel();
    _stateSubscription?.cancel();
    _platform.signaling.disconnect();
    super.dispose();
  }
}
