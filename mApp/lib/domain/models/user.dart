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
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] as String?) ?? '',
      nickname: (json['nickname'] as String?) ?? '',
      avatar: (json['avatar'] as String?) ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  String get avatarText =>
      nickname.isNotEmpty ? nickname[0].toUpperCase() : username[0].toUpperCase();
}
