import 'models/platform_models.dart';
import 'interfaces/media_source_service.dart';
import 'interfaces/rtc_media_service.dart';
import 'interfaces/signaling_service.dart';

/// 平台能力聚合门面。
///
/// 应用只依赖此抽象；通过依赖注入在启动时决定注入哪套实现
/// （当前为纯 Flutter 桩实现，后续可替换为 flutter_webrtc 原生实现，
///  或切换到 WebView bridge 实现），视图层与业务层完全无感。
abstract interface class PlatformServices {
  /// 主控：媒体接收 + 控制下发
  RtcMediaService get rtc;

  /// 源端：投屏 / 摄像头推送
  MediaSourceService get mediaSource;

  /// 信令通道
  SignalingService get signaling;

  /// 当前实现支持的系统能力集合
  Set<PlatformCapability> get capabilities;

  /// 是否支持某项能力
  bool supports(PlatformCapability capability) =>
      capabilities.contains(capability);

  /// 实现标识（便于调试 / UI 展示，如 "stub" / "native" / "webview"）
  String get implementationName;
}
