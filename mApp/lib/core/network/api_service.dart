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

  dynamic _extractData(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) {
      return body['data'];
    }
    return body;
  }

  void _checkBizError(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body['code'] != null && body['code'] != 0) {
      throw ApiException(body['code'] as int, (body['message'] as String?) ?? '操作异常');
    }
  }

  // --- Auth ---

  Future<Map<String, dynamic>> register(
      String username, String password, String nickname) async {
    final res = await _dio.post('/m-app/register', data: {
      'username': username,
      'password': password,
      'nickname': nickname,
    });
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res) as Map);
  }

  Future<Map<String, dynamic>> login(
      String username, String password) async {
    final res = await _dio.post('/m-app/login', data: {
      'username': username,
      'password': password,
    });
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res) as Map);
  }

  Future<void> logout() async {
    final res = await _dio.post('/m-app/logout');
    _checkBizError(res);
  }

  // --- Profile ---

  Future<Map<String, dynamic>> getProfile() async {
    final res = await _dio.get('/m-app/profile');
    _checkBizError(res);
    return Map<String, dynamic>.from(_extractData(res) as Map);
  }

  Future<void> updateProfile({String? nickname, String? avatar}) async {
    final res = await _dio.put('/m-app/profile', data: {
      if (nickname != null) 'nickname': nickname,
      if (avatar != null) 'avatar': avatar,
    });
    _checkBizError(res);
  }

  Future<void> changePassword(
      String oldPassword, String newPassword) async {
    final res = await _dio.post('/m-app/change-password', data: {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
    _checkBizError(res);
  }
}

class ApiException implements Exception {
  final int code;
  final String message;
  ApiException(this.code, this.message);

  @override
  String toString() => message;
}
