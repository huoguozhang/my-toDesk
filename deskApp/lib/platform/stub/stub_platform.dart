import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../platform_services.dart';

class _StubScreenCapture implements ScreenCaptureService {
  @override
  bool get isCapturing => false;

  @override
  Future<MediaStream> captureScreen() async =>
      throw UnimplementedError('stub: no real capture');

  @override
  Future<void> stopCapture() async {}
}

class _StubInputInjection implements InputInjectionService {
  @override
  Future<void> injectMouseMove(double x, double y) async {}
  @override
  Future<void> injectMouseClick(double x, double y, int button) async {}
  @override
  Future<void> injectMouseScroll(double deltaX, double deltaY) async {}
  @override
  Future<void> injectKeyDown(String keyCode, {bool shift = false, bool ctrl = false, bool alt = false, bool meta = false}) async {}
  @override
  Future<void> injectKeyUp(String keyCode, {bool shift = false, bool ctrl = false, bool alt = false, bool meta = false}) async {}
  @override
  Future<void> injectText(String text) async {}
  @override
  Future<AccessibilityPermissionStatus> checkPermission() async =>
      AccessibilityPermissionStatus.unknown;
  @override
  Future<void> requestPermission() async {}
}

class _StubSignaling implements SignalingService {
  final _msg = StreamController<Map<String, dynamic>>.broadcast();
  final _state = StreamController<SignalingState>.broadcast();

  @override
  Stream<Map<String, dynamic>> get onMessage => _msg.stream;
  @override
  Stream<SignalingState> get onStateChange => _state.stream;
  @override
  bool get isConnected => false;

  @override
  Future<void> connect({required String deviceId, required String connectionCode}) async {}
  @override
  Future<void> disconnect() async {}
  @override
  Future<void> send(Map<String, dynamic> message) async {}
}

/// 开发期桩实现（不依赖真实平台能力）
class StubPlatform extends PlatformServices {
  StubPlatform()
      : screenCapture = _StubScreenCapture(),
        inputInjection = _StubInputInjection(),
        signaling = _StubSignaling();

  @override
  final ScreenCaptureService screenCapture;
  @override
  final InputInjectionService inputInjection;
  @override
  final SignalingService signaling;

  @override
  Set<PlatformCapability> get capabilities => {};

  @override
  String get platformName => 'stub';
}
