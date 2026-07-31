import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/app_log.dart';
import '../interfaces/input_injection_service.dart';

/// macOS 端侧代码：键鼠注入
///
/// 通过 Flutter MethodChannel 调用 Swift 代码（CGEvent API）。
/// 权限状态用 SharedPreferences 持久化，避免重复弹窗：
///   - unknown      → 首次，可弹窗
///   - requiresManual → 曾弹过（无论用户接受/拒绝），再弹无效，引导去系统设置
///   - granted      → 系统返回已授权
class MacosInputInjection extends InputInjectionService {
  static const _channel = MethodChannel('com.myTodesk.deskApp/input');
  static const _kPromptedKey = 'accessibility_permission_prompted';

  @override
  Future<void> injectMouseMove(double x, double y) async {
    await _channel.invokeMethod('mouseMove', {'x': x, 'y': y});
  }

  @override
  Future<void> injectMouseClick(double x, double y, int button) async {
    await _channel.invokeMethod('mouseClick', {'x': x, 'y': y, 'button': button});
  }

  @override
  Future<void> injectMouseScroll(double deltaX, double deltaY) async {
    await _channel.invokeMethod('mouseScroll', {'deltaX': deltaX, 'deltaY': deltaY});
  }

  @override
  Future<void> injectKeyDown(String keyCode,
      {bool shift = false,
      bool ctrl = false,
      bool alt = false,
      bool meta = false}) async {
    await _channel.invokeMethod('keyDown', {
      'keyCode': keyCode,
      'shift': shift,
      'ctrl': ctrl,
      'alt': alt,
      'meta': meta,
    });
  }

  @override
  Future<void> injectKeyUp(String keyCode,
      {bool shift = false,
      bool ctrl = false,
      bool alt = false,
      bool meta = false}) async {
    await _channel.invokeMethod('keyUp', {
      'keyCode': keyCode,
      'shift': shift,
      'ctrl': ctrl,
      'alt': alt,
      'meta': meta,
    });
  }

  @override
  Future<void> injectText(String text) async {
    await _channel.invokeMethod('insertText', {'text': text});
  }

  /// 查询权限状态
  ///
  /// 捕获 MissingPluginException：channel 未就绪时不能静默吃掉，
  /// 否则会误写 prompted=true，导致下次直接跳到"去设置"。
  @override
  Future<AccessibilityPermissionStatus> checkPermission() async {
    bool trusted = false;
    try {
      trusted =
          await _channel.invokeMethod<bool>('hasAccessibilityPermission') ??
              false;
      // channel 调用成功，记录"channel 曾正常工作过"，用于自愈检查
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('channel_ever_worked', true);
    } on MissingPluginException {
      return AccessibilityPermissionStatus.unknown;
    }

    if (trusted) return AccessibilityPermissionStatus.granted;

    final prefs = await SharedPreferences.getInstance();
    final hasPrompted = prefs.getBool(_kPromptedKey) ?? false;
    return hasPrompted
        ? AccessibilityPermissionStatus.requiresManual
        : AccessibilityPermissionStatus.unknown;
  }

  /// 申请权限
  @override
  Future<void> requestPermission() async {
    final status = await checkPermission();
    AppLog.d('InputInjection', 'requestPermission, status=$status');
    switch (status) {
      case AccessibilityPermissionStatus.granted:
        return;
      case AccessibilityPermissionStatus.unknown:
        try {
          await _channel.invokeMethod('requestAccessibilityPermission');
          // 只有 channel 调用成功后才记录"已弹过"
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_kPromptedKey, true);
        } on MissingPluginException {
          AppLog.e('InputInjection', 'requestAccessibilityPermission: MissingPluginException', null);
        }
      case AccessibilityPermissionStatus.requiresManual:
        try {
          await _channel.invokeMethod('openAccessibilitySettings');
          AppLog.d('InputInjection', 'openAccessibilitySettings called');
        } on MissingPluginException {
          AppLog.e('InputInjection', 'openAccessibilitySettings: MissingPluginException', null);
        }
    }
  }
}
