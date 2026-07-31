import '../interfaces/media_source_service.dart';
import '../interfaces/rtc_media_service.dart';
import '../models/platform_models.dart';
import '../platform_services.dart';
import 'ios_media_source.dart';
import 'ios_rtc_media_service.dart';
import 'ios_signaling_service.dart';

/// iOS 平台聚合实现
class IosPlatform implements PlatformServices {
  IosPlatform() : signaling = IosSignalingService() {
    rtc = IosRtcMediaService(signaling: signaling);
  }

  @override
  late final RtcMediaService rtc;

  @override
  final MediaSourceService mediaSource = IosMediaSourceService();

  @override
  final IosSignalingService signaling;

  @override
  Set<PlatformCapability> get capabilities => {PlatformCapability.webRtc};

  @override
  bool supports(PlatformCapability capability) => capabilities.contains(capability);

  @override
  String get implementationName => 'ios';
}
