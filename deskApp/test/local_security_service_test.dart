import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desk_app/core/constants/app_constants.dart';
import 'package:desk_app/core/services/local_security_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalSecurityService service;

  setUp(() {
    service = LocalSecurityService();
  });

  group('LocalSecurityService.verify', () {
    test('密码为空 → need_confirm', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
        AppConstants.keySecurityEnablePermanent: false,
        AppConstants.keySecurityEnableConfirm: true,
      });

      final result = await service.verify(password: null);
      expect(result['allowed'], false);
      expect(result['reason'], 'need_confirm');
    });

    test('密码为空字符串 → need_confirm', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
      });

      final result = await service.verify(password: '');
      expect(result['allowed'], false);
      expect(result['reason'], 'need_confirm');
    });

    test('临时密码正确 → allowed', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
        AppConstants.keySecurityRandomPassword: 'abc123',
        AppConstants.keySecurityRandomGeneratedAt: now,
      });

      final result = await service.verify(password: 'abc123');
      expect(result['allowed'], true);
    });

    test('长期密码正确 → allowed', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: false,
        AppConstants.keySecurityEnablePermanent: true,
        AppConstants.keySecurityPermanentPassword: 'mypass',
        AppConstants.keySecurityEnableConfirm: false,
      });

      final result = await service.verify(password: 'mypass');
      expect(result['allowed'], true);
    });

    test('密码错误 + enableConfirm → need_confirm', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
        AppConstants.keySecurityRandomPassword: 'abc123',
        AppConstants.keySecurityRandomGeneratedAt: now,
        AppConstants.keySecurityEnablePermanent: false,
        AppConstants.keySecurityEnableConfirm: true,
      });

      final result = await service.verify(password: 'wrongpwd');
      expect(result['allowed'], false);
      expect(result['reason'], 'need_confirm');
    });

    test('密码错误 + !enableConfirm → wrong_password', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
        AppConstants.keySecurityRandomPassword: 'abc123',
        AppConstants.keySecurityRandomGeneratedAt: now,
        AppConstants.keySecurityEnablePermanent: false,
        AppConstants.keySecurityEnableConfirm: false,
      });

      final result = await service.verify(password: 'wrongpwd');
      expect(result['allowed'], false);
      expect(result['reason'], 'wrong_password');
    });

    test('全关 → no_method', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: false,
        AppConstants.keySecurityEnablePermanent: false,
        AppConstants.keySecurityEnableConfirm: false,
      });

      final result = await service.verify(password: 'anything');
      expect(result['allowed'], false);
      expect(result['reason'], 'no_method');
    });

    test('黑名单设备 → blocked', () async {
      // 创建一个黑名单条目 (blockType=2 表示按设备码)
      const blacklistJson =
          '[{"id":"b1","blockType":2,"blockDeviceCode":"evil-device","blockUserId":0}]';
      SharedPreferences.setMockInitialValues({
        AppConstants.keySecurityEnableRandom: true,
        AppConstants.keySecurityEnableConfirm: true,
        AppConstants.keySecurityBlacklist: blacklistJson,
      });

      final result =
          await service.verify(password: null, fromDeviceCode: 'evil-device');
      expect(result['allowed'], false);
      expect(result['reason'], 'blocked');
    });
  });
}
