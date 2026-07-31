import 'dart:async';

import 'package:flutter/material.dart';

import '../interfaces/rtc_media_service.dart';
import '../models/platform_models.dart';

class StubRtcMedia implements RtcMediaService {
  final _state = StreamController<RtcConnectionState>.broadcast();

  @override
  Stream<RtcConnectionState> get connectionState => _state.stream;

  @override
  Future<void> connectToDevice(String deviceId) async {
    _state.add(RtcConnectionState.connecting);
    _state.add(RtcConnectionState.connected);
  }

  @override
  Future<void> disconnect() async {
    _state.add(RtcConnectionState.disconnected);
  }

  @override
  Future<void> sendControl(ControlEvent event) async {}

  @override
  Widget buildRemoteVideoView() {
    return Container(color: Colors.black);
  }

  @override
  Future<void> handleAnswer(String sdp) async {}

  @override
  Future<void> handleRemoteCandidate(Map<String, dynamic> candidate) async {}
}