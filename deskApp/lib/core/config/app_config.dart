/// 环境配置
///
/// 使用方式：
///   开发环境（默认）: flutter run
///   生产环境: flutter run --dart-define=ENV=prod
///
/// 打包时同理：
///   flutter build macos --dart-define=ENV=prod
enum Env { dev, prod }

class AppConfig {
  AppConfig._();

  static const _env = String.fromEnvironment('ENV', defaultValue: 'dev');

  static Env get currentEnv => _env == 'prod' ? Env.prod : Env.dev;

  static bool get isDev => currentEnv == Env.dev;
  static bool get isProd => currentEnv == Env.prod;

  /// 后端 HTTP 地址
  static String get serverBaseUrl => _config['serverBaseUrl']!;

  /// 信令 WebSocket 地址
  static String get signalingWsUrl => _config['signalingWsUrl']!;

  static Map<String, String> get _config => _configs[currentEnv]!;

  static const _configs = {
    Env.dev: {
      'serverBaseUrl': 'http://127.0.0.1:8066',
      'signalingWsUrl': 'ws://127.0.0.1:8066/d-app/signal',
    },
    Env.prod: {
      'serverBaseUrl': 'https://api.my-todesk.com',
      'signalingWsUrl': 'wss://api.my-todesk.com/d-app/signal',
    },
  };
}
