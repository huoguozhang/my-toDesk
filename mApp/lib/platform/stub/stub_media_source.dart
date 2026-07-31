import '../interfaces/media_source_service.dart';

class StubMediaSource implements MediaSourceService {
  @override
  bool get isCapturing => false;

  @override
  Future<void> startCapture() async {}

  @override
  Future<void> stopCapture() async {}
}