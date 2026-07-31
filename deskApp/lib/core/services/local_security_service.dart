import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/blacklist_item.dart';
import '../../domain/models/security_setting.dart';
import '../constants/app_constants.dart';

/// 本地安全验证服务
/// 所有安全设置（开关、密码、黑名单）存储在本地 SharedPreferences，
/// 验证逻辑在被控端本地执行，不依赖服务端。
class LocalSecurityService {
  static const _randomPasswordLength = 6;
  static const _randomPasswordTtlSeconds = 300; // 5分钟

  // --- 开关读写 ---

  Future<bool> getEnableRandom() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keySecurityEnableRandom) ?? true;
  }

  Future<bool> getEnablePermanent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keySecurityEnablePermanent) ?? false;
  }

  Future<bool> getEnableConfirm() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keySecurityEnableConfirm) ?? false;
  }

  Future<void> saveFlags({
    required bool enableRandom,
    required bool enablePermanent,
    required bool enableConfirm,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keySecurityEnableRandom, enableRandom);
    await prefs.setBool(AppConstants.keySecurityEnablePermanent, enablePermanent);
    await prefs.setBool(AppConstants.keySecurityEnableConfirm, enableConfirm);
  }

  // --- 临时密码 ---

  Future<String> getRandomPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final pwd = prefs.getString(AppConstants.keySecurityRandomPassword);
    if (pwd == null || pwd.isEmpty || _isRandomExpired(prefs)) {
      return refreshRandomPassword();
    }
    return pwd;
  }

  Future<String> refreshRandomPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final rng = Random.secure();
    const letters = 'abcdefghijklmnopqrstuvwxyz';
    const digits = '0123456789';
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';

    // 确保至少包含1位字母和1位数字
    String pwd;
    do {
      pwd = List.generate(
        _randomPasswordLength,
        (_) => chars[rng.nextInt(chars.length)],
      ).join();
    } while (!pwd.split('').any((c) => letters.contains(c)) ||
        !pwd.split('').any((c) => digits.contains(c)));

    await prefs.setString(AppConstants.keySecurityRandomPassword, pwd);
    await prefs.setInt(AppConstants.keySecurityRandomGeneratedAt,
        DateTime.now().millisecondsSinceEpoch);
    return pwd;
  }

  int getRandomExpiresIn(SharedPreferences prefs) {
    final generatedAt = prefs.getInt(AppConstants.keySecurityRandomGeneratedAt) ?? 0;
    if (generatedAt == 0) return 0;
    final elapsed = (DateTime.now().millisecondsSinceEpoch - generatedAt) ~/ 1000;
    final remaining = _randomPasswordTtlSeconds - elapsed;
    return remaining > 0 ? remaining : 0;
  }

  bool _isRandomExpired(SharedPreferences prefs) {
    return getRandomExpiresIn(prefs) <= 0;
  }

  // --- 长期密码 ---

  Future<String?> getPermanentPassword() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keySecurityPermanentPassword);
  }

  Future<void> setPermanentPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keySecurityPermanentPassword, password);
  }

  // --- 黑名单 ---

  Future<List<BlacklistItem>> getBlacklist() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(AppConstants.keySecurityBlacklist);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    final list = jsonDecode(jsonStr) as List;
    return list.map((e) => BlacklistItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> addBlacklist(BlacklistItem item) async {
    final items = await getBlacklist();
    items.add(item);
    await _saveBlacklist(items);
  }

  Future<void> removeBlacklist(String id) async {
    final items = await getBlacklist();
    items.removeWhere((item) => item.id == id);
    await _saveBlacklist(items);
  }

  Future<bool> isBlocked({String? deviceCode, int? userId}) async {
    final items = await getBlacklist();
    for (final item in items) {
      if (item.blockType == 1 && userId != null && item.blockUserId == userId) {
        return true;
      }
      if (item.blockType == 2 && deviceCode != null && item.blockDeviceCode == deviceCode) {
        return true;
      }
    }
    return false;
  }

  Future<void> _saveBlacklist(List<BlacklistItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(AppConstants.keySecurityBlacklist, jsonStr);
  }

  // --- 加载完整设置（给 UI 消费） ---

  Future<SecuritySetting> loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    final enableRandom = prefs.getBool(AppConstants.keySecurityEnableRandom) ?? true;
    final enablePermanent = prefs.getBool(AppConstants.keySecurityEnablePermanent) ?? false;
    final enableConfirm = prefs.getBool(AppConstants.keySecurityEnableConfirm) ?? false;

    String? randomPassword;
    int? randomExpiresIn;
    if (enableRandom) {
      final pwd = prefs.getString(AppConstants.keySecurityRandomPassword);
      if (pwd == null || pwd.isEmpty || _isRandomExpired(prefs)) {
        randomPassword = await refreshRandomPassword();
        randomExpiresIn = _randomPasswordTtlSeconds;
      } else {
        randomPassword = pwd;
        randomExpiresIn = getRandomExpiresIn(prefs);
      }
    }

    final permanentPassword = prefs.getString(AppConstants.keySecurityPermanentPassword);

    return SecuritySetting(
      enableRandom: enableRandom,
      enablePermanent: enablePermanent,
      enableConfirm: enableConfirm,
      randomPassword: randomPassword,
      randomExpiresIn: randomExpiresIn,
      permanentPassword: permanentPassword,
      hasPermanent: permanentPassword != null && permanentPassword.isNotEmpty,
    );
  }

  // --- 本地验证（被控端收到 connect_request 时调用） ---

  /// 返回验证结果 Map:
  /// - {allowed: true} 密码匹配通过
  /// - {allowed: false, reason: "blocked"} 黑名单
  /// - {allowed: false, reason: "no_method"} 全关
  /// - {allowed: false, reason: "wrong_password"} 密码错误
  /// - {allowed: false, reason: "need_confirm"} 需要用户确认
  Future<Map<String, dynamic>> verify({
    String? password,
    String? fromDeviceCode,
    int? fromUserId,
  }) async {
    // 1. 黑名单检查
    if (await isBlocked(deviceCode: fromDeviceCode, userId: fromUserId)) {
      return {'allowed': false, 'reason': 'blocked'};
    }

    final prefs = await SharedPreferences.getInstance();
    final enableRandom = prefs.getBool(AppConstants.keySecurityEnableRandom) ?? true;
    final enablePermanent = prefs.getBool(AppConstants.keySecurityEnablePermanent) ?? false;
    final enableConfirm = prefs.getBool(AppConstants.keySecurityEnableConfirm) ?? false;

    // 2. 全关 → 拒绝
    if (!enableRandom && !enablePermanent && !enableConfirm) {
      return {'allowed': false, 'reason': 'no_method'};
    }

    // 3. 密码为空 → 直接走授权确认模式（无需密码校验）
    if (password == null || password.isEmpty) {
      return {'allowed': false, 'reason': 'need_confirm'};
    }

    // 4. 密码验证（临时或长期任一匹配即通过）
    if (enableRandom) {
      final randomPwd = prefs.getString(AppConstants.keySecurityRandomPassword) ?? '';
      if (randomPwd.isNotEmpty && !_isRandomExpired(prefs) && password == randomPwd) {
        return {'allowed': true};
      }
    }
    if (enablePermanent) {
      final permanentPwd = prefs.getString(AppConstants.keySecurityPermanentPassword) ?? '';
      if (permanentPwd.isNotEmpty && password == permanentPwd) {
        return {'allowed': true};
      }
    }

    // 5. 密码不匹配但开了授权连接 → need_confirm
    if (enableConfirm) {
      return {'allowed': false, 'reason': 'need_confirm'};
    }

    // 6. 仅密码不通过
    return {'allowed': false, 'reason': 'wrong_password'};
  }
}
