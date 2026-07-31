class Device {
  final String id;
  final String code;
  final String name;
  final String platform;
  final bool online;
  final DateTime? lastConnectedAt;
  /// 上次连接使用的密码。null=从未记录，''=授权模式（无密码）
  final String? lastPassword;

  const Device({
    required this.id,
    required this.code,
    required this.name,
    required this.platform,
    required this.online,
    this.lastConnectedAt,
    this.lastPassword,
  });

  Device copyWith({
    String? id,
    String? code,
    String? name,
    String? platform,
    bool? online,
    DateTime? lastConnectedAt,
    String? lastPassword,
  }) {
    return Device(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      platform: platform ?? this.platform,
      online: online ?? this.online,
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
      lastPassword: lastPassword ?? this.lastPassword,
    );
  }

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      platform: json['platform'] as String,
      online: json['online'] as bool? ?? false,
      lastConnectedAt: json['lastConnectedAt'] != null
          ? DateTime.parse(json['lastConnectedAt'] as String)
          : null,
      lastPassword: json['lastPassword'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'platform': platform,
      'online': online,
      if (lastConnectedAt != null)
        'lastConnectedAt': lastConnectedAt!.toIso8601String(),
      if (lastPassword != null) 'lastPassword': lastPassword,
    };
  }
}
