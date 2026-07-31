import 'interfaces/screen_capture_service.dart';
import 'interfaces/input_injection_service.dart';
import 'interfaces/signaling_service.dart';

export 'interfaces/screen_capture_service.dart';
export 'interfaces/input_injection_service.dart';
export 'interfaces/signaling_service.dart';

/// 平台能力枚举
enum PlatformCapability {
  screenCapture,   // 屏幕采集（被控端）
  inputInjection,  // 键鼠注入（被控端）
  webRtc,          // WebRTC
  webView,         // WebView 内嵌（预留，业务界面切 H5 时用）
}

/// 平台服务聚合门面（路由代码）
///
/// 应用层只依赖此抽象，运行时由 PlatformFactory 注入具体实现。
/// 策略模式：macOS 注入 MacosPlatform，Windows 注入 WindowsPlatform。
abstract class PlatformServices {
  ScreenCaptureService get screenCapture;
  InputInjectionService get inputInjection;
  SignalingService get signaling;

  Set<PlatformCapability> get capabilities;

  // default 实现：子类可以直接继承，无需重复实现
  bool supports(PlatformCapability cap) => capabilities.contains(cap);

  /// 实现标识（调试用，如 "macos" / "windows" / "stub"）
  String get platformName;
}
