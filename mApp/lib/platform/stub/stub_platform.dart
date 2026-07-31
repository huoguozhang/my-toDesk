import '../interfaces/media_source_service.dart';
import '../interfaces/rtc_media_service.dart';
import '../interfaces/signaling_service.dart';
import '../models/platform_models.dart';
import '../platform_services.dart';
import 'stub_media_source.dart';
import 'stub_rtc_media.dart';
import 'stub_signaling.dart';

/// 开发期桩实现（不依赖真实平台能力）
class StubPlatform implements PlatformServices {
  StubPlatform()
      : rtc = StubRtcMedia(),
        mediaSource = StubMediaSource(),
        signaling = StubSignaling();

  @override
  final RtcMediaService rtc;

  @override
  final MediaSourceService mediaSource;

  @override
  final SignalingService signaling;

  @override
  Set<PlatformCapability> get capabilities => {PlatformCapability.webRtc};

  @override
  bool supports(PlatformCapability capability) => capabilities.contains(capability);

  @override
  String get implementationName => 'stub';
}