import 'package:flutter/material.dart';

import '../models/platform_models.dart';

/// 主控端 WebRTC 媒体服务接口
///
/// 负责：创建 PeerConnection、收发视频流、DataChannel 控制下发
abstract class RtcMediaService {
  /// 连接远端设备，创建 PeerConnection + DataChannel + offer
  Future<void> connectToDevice(String deviceId);

  /// 断开 WebRTC 连接
  Future<void> disconnect();

  /// 通过 DataChannel 发送控制事件
  Future<void> sendControl(ControlEvent event);

  /// 构建远端视频渲染视图
  Widget buildRemoteVideoView();

  /// RTC 连接状态流
  Stream<RtcConnectionState> get connectionState;

  /// 处理被控端返回的 answer SDP
  Future<void> handleAnswer(String sdp);

  /// 处理被控端发来的 ICE candidate
  Future<void> handleRemoteCandidate(Map<String, dynamic> candidate);
}