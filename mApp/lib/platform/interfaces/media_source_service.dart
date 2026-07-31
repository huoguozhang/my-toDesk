/// 媒体源服务接口（被控端使用，mApp 做主控端时保留接口）
abstract class MediaSourceService {
  /// 是否正在推送媒体流
  bool get isCapturing;

  /// 开始屏幕采集
  Future<void> startCapture();

  /// 停止屏幕采集
  Future<void> stopCapture();
}