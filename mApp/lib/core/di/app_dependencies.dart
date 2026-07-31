import 'dart:math';

import 'package:nested/nested.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/device_history_service.dart';
import '../../core/utils/app_log.dart';
import '../../domain/use_cases/disconnect_remote_use_case.dart';
import '../../platform/platform_factory.dart';
import '../../platform/platform_services.dart';
import '../../ui/features/auth/view_models/auth_view_model.dart';
import '../../ui/features/home/view_models/home_view_model.dart';
import '../network/api_service.dart';

class AppDependencies {
  AppDependencies._();

  static PlatformServices? _platform;
  static ApiService? _api;
  static DeviceHistoryService? _deviceHistory;

  static PlatformServices get platform => _platform!;
  static ApiService get api => _api!;
  static DeviceHistoryService get deviceHistory => _deviceHistory!;

  static Future<void> init() async {
    _platform = PlatformFactory.create();
    _api = ApiService();
    _deviceHistory = DeviceHistoryService();
    await _ensureDeviceId();
  }

  static Future<void> _ensureDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(AppConstants.keyDeviceCode) != null) return;
    final random = Random.secure();
    final code = List.generate(9, (_) => random.nextInt(10)).join();
    final deviceId = 'mapp-$code';
    await prefs.setString(AppConstants.keyDeviceCode, deviceId);
    AppLog.d('AppDep', 'generated persistent deviceId: $deviceId');
  }

  static List<SingleChildWidget> providers() => [
        Provider<PlatformServices>.value(value: platform),
        Provider<ApiService>.value(value: api),
        Provider<DeviceHistoryService>.value(value: deviceHistory),
        Provider<DisconnectRemoteUseCase>(
          create: (_) => DisconnectRemoteUseCase(platform: platform),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(api: api),
        ),
        ChangeNotifierProvider<HomeViewModel>(
          create: (_) => HomeViewModel(
            platform: platform,
            deviceHistory: deviceHistory,
          ),
        ),
      ];
}
