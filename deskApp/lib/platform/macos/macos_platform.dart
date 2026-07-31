import '../platform_services.dart';
import 'macos_screen_capture.dart';
import 'macos_input_injection.dart';
import 'ws_signaling_service.dart';

/// macOS 平台实现（端侧代码聚合）
class MacosPlatform extends PlatformServices {
  MacosPlatform()
      : screenCapture = MacosScreenCapture(),
        inputInjection = MacosInputInjection(),
        signaling = WsSignalingService();

  @override
  final ScreenCaptureService screenCapture;

  @override
  final InputInjectionService inputInjection;

  @override
  final SignalingService signaling;

  @override
  Set<PlatformCapability> get capabilities => {
        PlatformCapability.screenCapture,
        PlatformCapability.inputInjection,
        PlatformCapability.webRtc,
        PlatformCapability.webView,
      };

  @override
  String get platformName => 'macos';
}
