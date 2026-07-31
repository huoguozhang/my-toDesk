import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_service.dart';
import '../../../../domain/models/user.dart';

enum AuthState { loading, unauthenticated, authenticated, networkError }

class AuthViewModel extends ChangeNotifier {
  final ApiService _api;

  AuthViewModel({required ApiService api}) : _api = api {
    _checkToken();
  }

  AuthState _state = AuthState.loading;
  User? _user;
  String? _error;

  AuthState get state => _state;
  User? get user => _user;
  String? get error => _error;

  Future<void> _checkToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(AppConstants.keyToken);
    if (token == null || token.isEmpty) {
      _state = AuthState.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      final data = await _api.getProfile();
      _user = User.fromJson(data['userInfo'] as Map<String, dynamic>);
      _state = AuthState.authenticated;
    } on DioException {
      _state = AuthState.networkError;
    } on ApiException catch (e) {
      if (e.code == 1003) {
        await prefs.remove(AppConstants.keyToken);
        _state = AuthState.unauthenticated;
      } else {
        _state = AuthState.networkError;
      }
    } catch (_) {
      _state = AuthState.networkError;
    }
    notifyListeners();
  }

  Future<void> retry() async {
    _state = AuthState.loading;
    _error = null;
    notifyListeners();
    await _checkToken();
  }

  Future<bool> login(String username, String password) async {
    _error = null;
    notifyListeners();

    try {
      final data = await _api.login(username, password);
      final token = data['token'] as String;
      _user = User.fromJson(data['userInfo'] as Map<String, dynamic>);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyToken, token);

      _state = AuthState.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(
      String username, String password, String nickname) async {
    _error = null;
    notifyListeners();

    try {
      final data = await _api.register(username, password, nickname);
      final token = data['token'] as String;
      _user = User.fromJson(data['userInfo'] as Map<String, dynamic>);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyToken, token);

      _state = AuthState.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyToken);
    _user = null;
    _state = AuthState.unauthenticated;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  String _friendlyError(Object e) {
    if (e is DioException) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return '连接超时，请检查网络';
        case DioExceptionType.connectionError:
          return '无法连接服务器，请确认服务端已启动';
        default:
          return '网络异常，请稍后重试';
      }
    }
    if (e is ApiException) return e.message;
    return '操作异常，请稍后重试';
  }
}
