import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/utils/app_log.dart';
import '../interfaces/rtc_media_service.dart';
import '../interfaces/signaling_service.dart';
import '../models/platform_models.dart';

/// iOS 主控端 WebRTC 媒体服务
///
/// 职责：创建 PeerConnection → 生成 offer → 通过信令交换 SDP/ICE →
/// 接收被控端屏幕流 → 渲染视频 → 通过 DataChannel 发送控制指令。
class IosRtcMediaService implements RtcMediaService {
  IosRtcMediaService({required SignalingService signaling})
      : _signaling = signaling;

  static const _tag = 'IosRtc';

  final SignalingService _signaling;
  final _stateController = StreamController<RtcConnectionState>.broadcast();

  RTCPeerConnection? _pc;
  RTCDataChannel? _dataChannel;
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  bool _rendererInitialized = false;

  /// 当前连接的目标设备 ID（用于信令消息路由）
  String? _targetDeviceId;

  @override
  Stream<RtcConnectionState> get connectionState => _stateController.stream;

  @override
  Future<void> connectToDevice(String deviceId) async {
    AppLog.d(_tag, 'connectToDevice: $deviceId');
    _targetDeviceId = deviceId;
    _stateController.add(RtcConnectionState.connecting);

    // 初始化 renderer
    if (!_rendererInitialized) {
      await _remoteRenderer.initialize();
      _rendererInitialized = true;
    }

    // 创建 PeerConnection
    final config = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
      ],
    };
    _pc = await createPeerConnection(config);

    // ICE 连接状态监听
    _pc!.onIceConnectionState = (RTCIceConnectionState state) {
      AppLog.d(_tag, 'ICE state: $state');
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected) {
        _stateController.add(RtcConnectionState.connected);
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed ||
          state == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
        _stateController.add(RtcConnectionState.failed);
      }
    };

    // 产生 ICE candidate 时通过信令发送
    _pc!.onIceCandidate = (RTCIceCandidate candidate) {
      AppLog.d(_tag, 'local candidate: ${candidate.candidate}');
      _signaling.send({
        'type': 'candidate',
        'to': _targetDeviceId,
        'candidate': {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      });
    };

    // 接收被控端的远端视频流
    _pc!.onTrack = (RTCTrackEvent event) {
      AppLog.d(_tag, 'onTrack: kind=${event.track.kind}');
      if (event.track.kind == 'video' && event.streams.isNotEmpty) {
        _remoteRenderer.srcObject = event.streams[0];
      }
    };

    // 创建 DataChannel（主控端主动创建，被控端通过 onDataChannel 接收）
    final dcInit = RTCDataChannelInit()..ordered = true;
    _dataChannel = await _pc!.createDataChannel('control', dcInit);
    AppLog.d(_tag, 'DataChannel created: control');

    // 添加 RecvOnly video transceiver，确保 offer SDP 包含 m=video section
    await _pc!.addTransceiver(
      kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
      init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
    );
    AppLog.d(_tag, 'video transceiver (RecvOnly) added');

    // 创建 offer
    final offer = await _pc!.createOffer({});
    await _pc!.setLocalDescription(offer);
    AppLog.d(_tag, 'offer created, sending via signaling');

    // 通过信令发送 offer
    await _signaling.send({
      'type': 'offer',
      'code': _targetDeviceId,
      'from': _targetDeviceId, // server 会用 from 做路由
      'sdp': offer.sdp,
    });
  }

  @override
  Future<void> handleAnswer(String sdp) async {
    AppLog.d(_tag, 'handleAnswer');
    final desc = RTCSessionDescription(sdp, 'answer');
    await _pc?.setRemoteDescription(desc);
  }

  @override
  Future<void> handleRemoteCandidate(Map<String, dynamic> candidate) async {
    AppLog.d(_tag, 'handleRemoteCandidate: ${candidate['candidate']}');
    final c = RTCIceCandidate(
      candidate['candidate'] as String?,
      candidate['sdpMid'] as String?,
      candidate['sdpMLineIndex'] as int?,
    );
    await _pc?.addCandidate(c);
  }

  @override
  Future<void> disconnect() async {
    AppLog.d(_tag, 'disconnect');
    _dataChannel?.close();
    _dataChannel = null;
    await _pc?.close();
    _pc = null;
    _remoteRenderer.srcObject = null;
    _stateController.add(RtcConnectionState.disconnected);
  }

  @override
  Future<void> sendControl(ControlEvent event) async {
    if (_dataChannel?.state != RTCDataChannelState.RTCDataChannelOpen) {
      AppLog.d(_tag, 'sendControl: DataChannel not open, skip');
      return;
    }
    final json = jsonEncode(event.toJson());
    _dataChannel!.send(RTCDataChannelMessage(json));
  }

  @override
  Widget buildRemoteVideoView() {
    return RTCVideoView(
      _remoteRenderer,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
    );
  }
}