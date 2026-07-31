import 'package:uuid/uuid.dart';

class BlacklistItem {
  final String id;
  final int blockType; // 1=按用户 2=按设备
  final int blockUserId;
  final String blockDeviceCode;
  final String? createdAt;

  BlacklistItem({
    required this.id,
    required this.blockType,
    required this.blockUserId,
    required this.blockDeviceCode,
    this.createdAt,
  });

  factory BlacklistItem.create({
    required int blockType,
    int blockUserId = 0,
    String blockDeviceCode = '',
  }) {
    return BlacklistItem(
      id: const Uuid().v4(),
      blockType: blockType,
      blockUserId: blockUserId,
      blockDeviceCode: blockDeviceCode,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  factory BlacklistItem.fromJson(Map<String, dynamic> json) {
    return BlacklistItem(
      id: json['id']?.toString() ?? '',
      blockType: json['blockType'] ?? 0,
      blockUserId: json['blockUserId'] ?? 0,
      blockDeviceCode: json['blockDeviceCode'] ?? '',
      createdAt: json['createdAt'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'blockType': blockType,
      'blockUserId': blockUserId,
      'blockDeviceCode': blockDeviceCode,
      'createdAt': createdAt,
    };
  }

  String get blockTypeLabel => blockType == 1 ? '按用户' : '按设备';
  String get blockTarget => blockType == 1 ? '用户ID: $blockUserId' : '设备码: $blockDeviceCode';
}
