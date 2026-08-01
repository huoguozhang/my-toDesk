import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/device.dart';
import '../../../../domain/use_cases/disconnect_remote_use_case.dart';
import '../../../../platform/models/platform_models.dart';
import '../../../../platform/platform_services.dart';

/// 远程会话 ViewModel：编排连接生命周期，桥接平台 RTC 状态与控制下发。
///
/// 视图层通过它发起连接、下发控制事件、感知连接状态，
/// 完全不接触底层 WebRTC / 信令实现。
///
/// 注意：进入此页面时信令已由 HomeVM 建好，不需要重新连接信令或
/// 重复发送 connect_request。只需在已有信令上进行 WebRTC 建连。
class RemoteSessionViewModel extends ChangeNotifier {
  RemoteSessionViewModel({
    required this.device,
    required DisconnectRemoteUseCase disconnectUseCase,
    required PlatformServices platform,
  })  : _disconnectUseCase = disconnectUseCase,
        _platform = platform;

  /// 目标被控设备
  final Device device;

  final DisconnectRemoteUseCase _disconnectUseCase;
  final PlatformServices _platform;

  StreamSubscription<RtcConnectionState>? _rtcSub;
  StreamSubscription<Map<String, dynamic>>? _signalSub;

  String? _sessionId;

  RtcConnectionState _rtcState = RtcConnectionState.idle;
  RtcConnectionState get rtcState => _rtcState;

  String? _error;
  String? get error => _error;

  /// 被控端主动断开时回调（UI 层用于弹 toast + 返回主页）
  void Function()? onRemoteDisconnected;

  bool get isConnected => _rtcState == RtcConnectionState.connected;

  /// 发起 WebRTC 连接。页面进入时调用一次。
  /// 信令已由 HomeVM 建好，这里只做 WebRTC 层的连接。
  Future<void> start() async {
    AppLog.d('RemoteSessionVM', 'start, device=${device.code}');

    // 订阅底层媒体连接状态
    _rtcSub = _platform.rtc.connectionState.listen((state) {
      _rtcState = state;
      notifyListeners();
    });

    try {
      // 直接建立 WebRTC 连接（信令已就绪）
      await _platform.rtc.connectToDevice(device.id);
      _sessionId = 'session-${DateTime.now().millisecondsSinceEpoch}';

      // 桥接信令消息 → RTC 层（SDP/ICE 转发）
      _signalSub = _platform.signaling.onMessage.listen(_handleSignalMessage);
    } catch (e) {
      AppLog.e('RemoteSessionVM', 'start failed', e);
      _error = '$e';
      _rtcState = RtcConnectionState.failed;
      notifyListeners();
    }
  }

  /// 处理信令消息：answer/candidate 转发到 RTC 层
  void _handleSignalMessage(Map<String, dynamic> msg) {
    final type = msg['type']?.toString();
    switch (type) {
      case 'answer':
        final sdp = msg['sdp'] as String?;
        if (sdp != null) {
          _platform.rtc.handleAnswer(sdp);
        }
        break;
      case 'candidate':
        final candidate = msg['candidate'] as Map<String, dynamic>?;
        if (candidate != null) {
          _platform.rtc.handleRemoteCandidate(candidate);
        }
        break;
      case 'bye':
        AppLog.d('RemoteSessionVM', 'received bye from remote, disconnecting');
        _rtcState = RtcConnectionState.disconnected;
        notifyListeners();
        onRemoteDisconnected?.call();
        break;
    }
  }

  /// 下发一条控制事件（键鼠 / 触控），交由平台层经 DataChannel 发送。
  Future<void> sendControl(ControlEvent event) async {
    if (!isConnected) return;
    await _platform.rtc.sendControl(event);
  }

  /// 断开并释放资源。
  Future<void> stop() async {
    if (_sessionId != null) {
      await _disconnectUseCase.call(_sessionId!);
    }
  }

  @override
  void dispose() {
    _rtcSub?.cancel();
    _signalSub?.cancel();
    unawaited(stop());
    super.dispose();
  }
}