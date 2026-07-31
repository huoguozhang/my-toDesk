/// 设备模型
class Device {
  final String id;
  final String connectionCode;
  final String name;
  final bool isOnline;

  const Device({
    required this.id,
    required this.connectionCode,
    required this.name,
    required this.isOnline,
  });
}
