class User {
  final int id;
  final String username;
  final String nickname;
  final String avatar;
  final DateTime? createdAt;

  User({
    required this.id,
    required this.username,
    required this.nickname,
    this.avatar = '',
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? 0,
      username: json['username'] ?? '',
      nickname: json['nickname'] ?? '',
      avatar: json['avatar'] ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'])
          : null,
    );
  }

  /// 头像显示文字（取昵称首字母）
  String get avatarText =>
      nickname.isNotEmpty ? nickname[0].toUpperCase() : username[0].toUpperCase();
}
