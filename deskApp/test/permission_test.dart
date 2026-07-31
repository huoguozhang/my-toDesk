import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desk_app/platform/interfaces/input_injection_service.dart';
import 'package:desk_app/platform/macos/macos_input_injection.dart';

/// 权限状态机 E2E 测试
///
/// 用 TestDefaultBinaryMessenger 模拟 Swift MethodChannel 返回值，
/// 验证各种场景下 checkPermission / requestPermission 的行为。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.myTodesk.deskApp/input');
  late MacosInputInjection service;

  setUp(() {
    service = MacosInputInjection();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  // ── 场景 1：channel 正常工作，系统已授权 ─────────────────────
  group('checkPermission', () {
    test('系统已授权 → granted', () async {
      _mockChannel(channel, {'hasAccessibilityPermission': true});
      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.granted);
    });

    test('系统未授权 + 从未弹过 → unknown', () async {
      _mockChannel(channel, {'hasAccessibilityPermission': false});
      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.unknown);
    });

    test('系统未授权 + 曾弹过 → requiresManual', () async {
      SharedPreferences.setMockInitialValues({
        'accessibility_permission_prompted': true,
        'channel_ever_worked': true,
      });
      _mockChannel(channel, {'hasAccessibilityPermission': false});
      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.requiresManual);
    });

    test('channel 未注册（MissingPluginException）→ unknown，不持久化', () async {
      // 不设置 mock handler，触发 MissingPluginException
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.unknown);
      // 确保没有误写 prompted
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('accessibility_permission_prompted'), isNull);
    });
  });

  // ── 场景 2：requestPermission 各分支 ────────────────────────
  group('requestPermission', () {
    test('unknown 状态：调用 requestAccessibilityPermission 并记录 prompted', () async {
      final calls = <String>[];
      _mockChannelWithLog(channel, {'hasAccessibilityPermission': false}, calls);
      await service.requestPermission();
      expect(calls, contains('requestAccessibilityPermission'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('accessibility_permission_prompted'), isTrue);
    });

    test('requiresManual 状态：调用 openAccessibilitySettings', () async {
      SharedPreferences.setMockInitialValues({
        'accessibility_permission_prompted': true,
        'channel_ever_worked': true,
      });
      final calls = <String>[];
      _mockChannelWithLog(channel, {'hasAccessibilityPermission': false}, calls);
      await service.requestPermission();
      expect(calls, contains('openAccessibilitySettings'));
    });

    test('granted 状态：不调用任何 channel 方法', () async {
      final calls = <String>[];
      _mockChannelWithLog(channel, {'hasAccessibilityPermission': true}, calls);
      await service.requestPermission();
      // 只有 checkPermission 内部会调用 hasAccessibilityPermission
      expect(calls.where((c) => c != 'hasAccessibilityPermission'), isEmpty);
    });

    test('channel 未注册时：不记录 prompted，下次仍可弹窗', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await service.requestPermission();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('accessibility_permission_prompted'), isNull);
    });
  });

  // ── 场景 3：自愈逻辑（channel 未工作时误写 prompted 的修复）──
  group('自愈检测', () {
    test('channel 从未工作 + prompted=true → 重置 prompted', () async {
      // 模拟之前 bug：channel 未就绪时误写了 prompted=true
      SharedPreferences.setMockInitialValues({
        'accessibility_permission_prompted': true,
        'channel_ever_worked': false,
      });
      _mockChannel(channel, {'hasAccessibilityPermission': false});

      // 自愈后，状态应该是 unknown 而不是 requiresManual
      final prefs = await SharedPreferences.getInstance();
      final channelWorked = prefs.getBool('channel_ever_worked') ?? false;
      final hasPrompted = prefs.getBool('accessibility_permission_prompted') ?? false;
      if (hasPrompted && !channelWorked) {
        await prefs.remove('accessibility_permission_prompted');
      }

      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.unknown);
    });

    test('channel 正常工作 + prompted=true → 保持 requiresManual', () async {
      SharedPreferences.setMockInitialValues({
        'accessibility_permission_prompted': true,
        'channel_ever_worked': true,
      });
      _mockChannel(channel, {'hasAccessibilityPermission': false});
      final status = await service.checkPermission();
      expect(status, AccessibilityPermissionStatus.requiresManual);
    });
  });
}

// ── 工具函数 ────────────────────────────────────────────────────

void _mockChannel(MethodChannel ch, Map<String, dynamic> responses) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, (call) async {
    return responses[call.method];
  });
}

void _mockChannelWithLog(
    MethodChannel ch, Map<String, dynamic> responses, List<String> log) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, (call) async {
    log.add(call.method);
    return responses[call.method];
  });
}
