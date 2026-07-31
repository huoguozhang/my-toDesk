class AppConstants {
  AppConstants._();

  static const appName = 'my-toDesk';
  static const appVersion = '1.0.0';

  // 连接码长度（类 ToDesk 9 位）
  static const connectionCodeLength = 9;

  // SharedPreferences keys
  static const keyToken = 'auth_token';
  static const keyDeviceCode = 'device_code';
  static const keyDeviceRegistered = 'device_registered';

  // 安全设置 keys（本地存储）
  static const keySecurityEnableRandom = 'security_enable_random';
  static const keySecurityEnablePermanent = 'security_enable_permanent';
  static const keySecurityEnableConfirm = 'security_enable_confirm';
  static const keySecurityRandomPassword = 'security_random_password';
  static const keySecurityRandomGeneratedAt = 'security_random_generated_at';
  static const keySecurityPermanentPassword = 'security_permanent_password';
  static const keySecurityBlacklist = 'security_blacklist';

  // 设备码指纹盐
  static const deviceCodeSalt = 'my-toDesk-salt';
}
