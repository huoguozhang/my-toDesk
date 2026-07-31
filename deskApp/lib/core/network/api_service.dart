import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logger/logger.dart';

import '../config/app_config.dart';
import '../constants/app_constants.dart';

class ApiService {
  late final Dio _dio;

  ApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.serverBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString(AppConstants.keyToken);
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));

    _dio.interceptors.add(NetworkCollector.instance);
  }

  /// 统一提取 data 字段
  dynamic _extractData(Response response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) {
      return body['data'];
    }
    return body;
  }

  /// 检查业务错误码
  void _checkBizError(Response response) {
    final body = response.data;
    if (body is Map && body['code'] != null && body['code'] != 0) {
      throw ApiException(body['code'] as int, body['message'] ?? '操作异常');
    }
  }

  // --- Auth ---

  Future<Map<String, dynamic>> register(String username, String password, String nickname) async {
    final res = await _dio.post('/d-app/register', data: {
      'username': username,
      'password': password,
      'nickname': nickname,
    });
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res));
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    final res = await _dio.post('/d-app/login', data: {
      'username': username,
      'password': password,
    });
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res));
  }

  Future<void> logout() async {
    final res = await _dio.post('/d-app/logout');
    _checkBizError(res);
  }

  // --- Profile ---

  Future<Map<String, dynamic>> getProfile() async {
    final res = await _dio.get('/d-app/profile');
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res));
  }

  Future<void> updateProfile({String? nickname, String? avatar}) async {
    final res = await _dio.put('/d-app/profile', data: {
      if (nickname != null) 'nickname': nickname,
      if (avatar != null) 'avatar': avatar,
    });
    _checkBizError(res);
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    final res = await _dio.post('/d-app/change-password', data: {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
    _checkBizError(res);
  }

  // --- Device ---

  Future<void> registerDevice(String deviceCode, String deviceName, String platform) async {
    final res = await _dio.post('/d-app/device/register', data: {
      'deviceCode': deviceCode,
      'deviceName': deviceName,
      'platform': platform,
    });
    _checkBizError(res);
  }

  Future<Map<String, dynamic>> getMyDevices({int page = 1, int pageSize = 20}) async {
    final res = await _dio.get('/d-app/device/mine', queryParameters: {
      'page': page,
      'pageSize': pageSize,
    });
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res));
  }

  // --- Health ---

  Future<bool> healthCheck() async {
    try {
      final res = await _dio.get('/health');
      final body = res.data;
      if (body is Map && body['data'] != null && body['data']['status'] == 'ok') {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

}

class ApiException implements Exception {
  final int code;
  final String message;
  ApiException(this.code, this.message);

  @override
  String toString() => message;
}
