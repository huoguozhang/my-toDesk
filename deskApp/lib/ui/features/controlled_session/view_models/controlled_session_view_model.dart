import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../../core/utils/app_log.dart';
import '../../../../domain/models/remote_session.dart';
import '../../../../platform/platform_services.dart';

/// 被控端会话 ViewModel
///
/// 管理完整的被控生命周期：
/// 信令连接 → 收到 offer → 协商 SDP → 交换 ICE → 推屏幕流 → 接收控制指令
class ControlledSessionViewModel extends ChangeNotifier {
  ControlledSessionViewModel({required PlatformServices platform})
      : _platform = platform;

  static const _tag = 'ControlledVM';

  final PlatformServices _platform;

  RemoteSession? _session;
  SessionState _state = SessionState.idle;
  String? _error;
  RTCPeerConnection? _pc;
  StreamSubscription? _msgSub;
  /// 当前会话的主控端 deviceID（从 offer 的 from 字段获取）
  String? _controllerDeviceId;
  /// 在 PeerConnection 创建前到达的 ICE candidate 缓冲区
  final List<Map<String, dynamic>> _pendingCandidates = [];

  /// 主控端昵称
  String? _controllerNickname;

  SessionState get state => _state;
  RemoteSession? get session => _session;
  String? get error => _error;
  String? get controllerDeviceId => _controllerDeviceId;
  String? get controllerNickname => _controllerNickname;

  /// 设置控制者信息（被控端接受连接后调用）
  void setControllerInfo(String deviceCode, String? nickname) {
    _controllerDeviceId = deviceCode;
    _controllerNickname = nickname;
    notifyListeners();
  }

  // STUN 服务器配置（使用 Google 公共 STUN）
  static const _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
  };

  /// 启动被控端：等待主控端发起连接（通过外部转发信令消息）
  void startListening() {
    _setState(SessionState.connecting);
  }

  /// 停止被控，断开所有连接
  Future<void> stop() async {
    // 通知主控端：被控端主动断开
    if (_controllerDeviceId != null) {
      await _platform.signaling.send({
        'type': 'bye',
        'to': _controllerDeviceId,
      });
      AppLog.d(_tag, 'sent bye to $_controllerDeviceId');
    }
    _msgSub?.cancel();
    await _platform.screenCapture.stopCapture();
    await _pc?.close();
    _pc = null;
    _session = null;
    _controllerDeviceId = null;
    _controllerNickname = null;
    _setState(SessionState.idle);
  }

  // ── 信令消息处理 ────────────────────────────────────────────

  /// 外部转发 WebRTC 信令消息到此 ViewModel
  Future<void> handleSignalingMessage(Map<String, dynamic> msg) async {
    final type = msg['type'] as String?;
    AppLog.d(_tag, 'handleSignalingMessage: type=$type');
    try {
      switch (type) {
        case 'offer':
          await _handleOffer(msg);
        case 'candidate':
          await _handleCandidate(msg);
        case 'bye':
          await stop();
      }
    } catch (e, stack) {
      AppLog.e(_tag, 'handleSignalingMessage error: type=$type', e);
      debugPrint('$_tag stack: $stack');
    }
  }

  /// 收到主控端的 offer，创建 PeerConnection 并回复 answer
  Future<void> _handleOffer(Map<String, dynamic> msg) async {
    final sessionId = msg['sessionId'] as String? ?? 'session-${DateTime.now().millisecondsSinceEpoch}';
    final controllerId = msg['from'] as String? ?? '';
    final sdp = msg['sdp'] as String? ?? '';

    if (controllerId.isEmpty || sdp.isEmpty) {
      AppLog.e(_tag, '_handleOffer: missing from or sdp, msg=$msg', null);
      return;
    }

    AppLog.d(_tag, '_handleOffer: sessionId=$sessionId, from=$controllerId');

    _controllerDeviceId = controllerId;

    _session = RemoteSession(
      sessionId: sessionId,
      controllerDeviceId: controllerId,
      state: SessionState.connecting,
    );

    // 创建 PeerConnection
    _pc = await createPeerConnection(_iceServers);
    AppLog.d(_tag, 'PeerConnection created');

    // ICE candidate 产生时，发送给服务端转发给主控端
    _pc!.onIceCandidate = (RTCIceCandidate candidate) {
      AppLog.d(_tag, 'local ICE candidate generated');
      _platform.signaling.send({
        'type': 'candidate',
        'sessionId': sessionId,
        'to': _controllerDeviceId,
        'candidate': candidate.toMap(),
      });
    };

    // DataChannel 收到控制指令（键鼠事件）
    _pc!.onDataChannel = (RTCDataChannel channel) {
      AppLog.d(_tag, 'DataChannel received: ${channel.label}');
      channel.onMessage = (RTCDataChannelMessage message) {
        _handleControlMessage(message.text);
      };
    };

    // 连接状态变化
    _pc!.onIceConnectionState = (RTCIceConnectionState iceState) {
      AppLog.d(_tag, 'ICE connection state: $iceState');
      if (iceState == RTCIceConnectionState.RTCIceConnectionStateConnected) {
        _session = _session?.copyWith(state: SessionState.connected);
        _setState(SessionState.connected);
      } else if (iceState == RTCIceConnectionState.RTCIceConnectionStateFailed ||
          iceState == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
        stop();
      }
    };

    // 设置远端 SDP（主控端的 offer）
    await _pc!.setRemoteDescription(
      RTCSessionDescription(sdp, 'offer'),
    );
    AppLog.d(_tag, 'remote description set (offer)');

    // 应用缓冲的 ICE candidates（在 offer 之前到达的）
    if (_pendingCandidates.isNotEmpty) {
      AppLog.d(_tag, 'applying ${_pendingCandidates.length} buffered candidates');
      for (final c in _pendingCandidates) {
        await _addIceCandidate(c);
      }
      _pendingCandidates.clear();
    }

    // 采集屏幕并添加到 PeerConnection
    try {
      final screenStream = await _platform.screenCapture.captureScreen();
      for (final track in screenStream.getVideoTracks()) {
        await _pc!.addTrack(track, screenStream);
      }
      AppLog.d(_tag, 'screen capture added to PeerConnection');
    } catch (e) {
      AppLog.e(_tag, 'screen capture failed, creating answer without video', e);
      // 即使屏幕采集失败，也尝试创建 answer（DataChannel 仍可工作）
    }

    // 创建 answer
    final answer = await _pc!.createAnswer();
    await _pc!.setLocalDescription(answer);
    AppLog.d(_tag, 'answer created, sending to $controllerId');

    // 发送 answer 给服务端，转发给主控端
    await _platform.signaling.send({
      'type': 'answer',
      'sessionId': sessionId,
      'to': _controllerDeviceId,
      'sdp': answer.sdp,
    });
    AppLog.d(_tag, 'answer sent');
  }

  /// 收到主控端的 ICE candidate
  Future<void> _handleCandidate(Map<String, dynamic> msg) async {
    final candidateMap = msg['candidate'] as Map<String, dynamic>?;
    if (candidateMap == null) {
      AppLog.d(_tag, '_handleCandidate: missing candidate field, ignoring');
      return;
    }

    if (_pc == null) {
      // PeerConnection 还没创建（offer 还没到），先缓存
      AppLog.d(_tag, '_handleCandidate: PC not ready, buffering candidate');
      _pendingCandidates.add(candidateMap);
      return;
    }

    await _addIceCandidate(candidateMap);
  }

  Future<void> _addIceCandidate(Map<String, dynamic> candidateMap) async {
    await _pc?.addCandidate(
      RTCIceCandidate(
        candidateMap['candidate'] as String?,
        candidateMap['sdpMid'] as String?,
        candidateMap['sdpMLineIndex'] as int?,
      ),
    );
  }

  // ── DataChannel 控制指令处理 ─────────────────────────────────

  /// 解析并执行主控端通过 DataChannel 发来的控制指令
  ///
  /// 指令格式（紧凑 JSON）：
  ///   {"t":"mm","x":0.5,"y":0.3}          → 鼠标移动（归一化坐标）
  ///   {"t":"mc","x":0.5,"y":0.3,"b":0}    → 鼠标点击（b: 0左 1右 2中）
  ///   {"t":"ms","dx":0,"dy":3}             → 鼠标滚轮
  ///   {"t":"kd","k":"KeyA","s":false}      → 键盘按下
  ///   {"t":"ku","k":"KeyA","s":false}      → 键盘抬起
  Future<void> _handleControlMessage(String raw) async {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final t = json['t'] as String;

      switch (t) {
        case 'mm':
          final x = json['x'] as num?;
          final y = json['y'] as num?;
          if (x == null || y == null) return;
          await _platform.inputInjection.injectMouseMove(
            x.toDouble(),
            y.toDouble(),
          );
        case 'mc':
          final x = json['x'] as num?;
          final y = json['y'] as num?;
          final b = json['b'] as num? ?? 0;
          if (x == null || y == null) return;
          await _platform.inputInjection.injectMouseClick(
            x.toDouble(),
            y.toDouble(),
            b.toInt(),
          );
        case 'ms':
          final dx = json['dx'] as num?;
          final dy = json['dy'] as num?;
          if (dx == null || dy == null) return;
          await _platform.inputInjection.injectMouseScroll(
            dx.toDouble(),
            dy.toDouble(),
          );
        case 'kd':
          final k = json['k'] as String?;
          if (k == null) return;
          await _platform.inputInjection.injectKeyDown(
            k,
            shift: json['s'] as bool? ?? false,
            ctrl: json['c'] as bool? ?? false,
            alt: json['a'] as bool? ?? false,
            meta: json['m'] as bool? ?? false,
          );
        case 'ku':
          final k = json['k'] as String?;
          if (k == null) return;
          await _platform.inputInjection.injectKeyUp(
            k,
            shift: json['s'] as bool? ?? false,
            ctrl: json['c'] as bool? ?? false,
            alt: json['a'] as bool? ?? false,
            meta: json['m'] as bool? ?? false,
          );
        case 'text':
          final text = json['text'] as String?;
          if (text == null || text.isEmpty) return;
          await _platform.inputInjection.injectText(text);
      }
    } catch (e) {
      AppLog.e(_tag, 'control msg parse error: $raw', e);
    }
  }

  void _setState(SessionState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
