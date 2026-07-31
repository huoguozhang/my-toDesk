class SecuritySetting {
  final bool enableRandom;    // 临时密码开关
  final bool enablePermanent; // 长期密码开关
  final bool enableConfirm;   // 授权连接开关
  final String? randomPassword;
  final int? randomExpiresIn; // 剩余秒数
  final String? permanentPassword; // 长期密码明文(仅开启长期密码时返回)
  final bool hasPermanent;

  SecuritySetting({
    required this.enableRandom,
    required this.enablePermanent,
    required this.enableConfirm,
    this.randomPassword,
    this.randomExpiresIn,
    this.permanentPassword,
    required this.hasPermanent,
  });

  factory SecuritySetting.fromJson(Map<String, dynamic> json) {
    return SecuritySetting(
      enableRandom: json['enableRandom'] ?? false,
      enablePermanent: json['enablePermanent'] ?? false,
      enableConfirm: json['enableConfirm'] ?? false,
      randomPassword: json['randomPassword'],
      randomExpiresIn: json['randomExpiresIn'],
      permanentPassword: json['permanentPassword'],
      hasPermanent: json['hasPermanent'] ?? false,
    );
  }

  SecuritySetting copyWith({
    bool? enableRandom,
    bool? enablePermanent,
    bool? enableConfirm,
    String? randomPassword,
    int? randomExpiresIn,
    String? permanentPassword,
    bool? hasPermanent,
  }) {
    return SecuritySetting(
      enableRandom: enableRandom ?? this.enableRandom,
      enablePermanent: enablePermanent ?? this.enablePermanent,
      enableConfirm: enableConfirm ?? this.enableConfirm,
      randomPassword: randomPassword ?? this.randomPassword,
      randomExpiresIn: randomExpiresIn ?? this.randomExpiresIn,
      permanentPassword: permanentPassword ?? this.permanentPassword,
      hasPermanent: hasPermanent ?? this.hasPermanent,
    );
  }
}
