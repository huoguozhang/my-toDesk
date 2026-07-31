class AppConfig {
  AppConfig._();

  static const _env = String.fromEnvironment('ENV', defaultValue: 'dev');

  static bool get isDev => _env == 'dev';
  static bool get isProd => _env == 'prod';

  static String get serverBaseUrl => _config['serverBaseUrl']!;

  static String get signalingWsUrl => _config['signalingWsUrl']!;

  static Map<String, String> get _config => _env == 'prod' ? _prodConfig : _devConfig;

  static const _devConfig = {
    'serverBaseUrl': 'http://192.168.0.107:8066',
    'signalingWsUrl': 'ws://192.168.0.107:8066/m-app/signal',
  };

  static const _prodConfig = {
    'serverBaseUrl': 'https://api.my-todesk.com',
    'signalingWsUrl': 'wss://api.my-todesk.com/m-app/signal',
  };
}