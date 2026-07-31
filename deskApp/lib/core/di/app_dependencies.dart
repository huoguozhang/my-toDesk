import 'package:nested/nested.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_service.dart';
import '../../core/services/local_security_service.dart';
import '../../platform/platform_factory.dart';
import '../../platform/platform_services.dart';
import '../../ui/features/auth/view_models/auth_view_model.dart';
import '../../ui/features/home/view_models/home_view_model.dart';
import '../../ui/features/controlled_session/view_models/controlled_session_view_model.dart';

class AppDependencies {
  AppDependencies._();

  static PlatformServices? _platform;
  static ApiService? _apiService;
  static LocalSecurityService? _localSecurity;

  static PlatformServices get platform => _platform!;
  static ApiService get apiService => _apiService!;
  static LocalSecurityService get localSecurity => _localSecurity!;

  static Future<void> init() async {
    _apiService = ApiService();
    _platform = PlatformFactory.create();
    _localSecurity = LocalSecurityService();
  }

  static List<SingleChildWidget> providers() => [
        Provider<ApiService>.value(value: apiService),
        Provider<LocalSecurityService>.value(value: localSecurity),
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(api: apiService),
        ),
        ChangeNotifierProvider(
          create: (_) => HomeViewModel(
            platform: platform,
            api: apiService,
            localSecurity: localSecurity,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ControlledSessionViewModel(platform: platform),
        ),
      ];
}
