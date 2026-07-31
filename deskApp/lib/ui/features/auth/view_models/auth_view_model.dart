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

  /// 启动时检查本地 token 是否有效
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
      // 网络异常（server 没启动、超时等），不清 token，展示网络错误页
      _state = AuthState.networkError;
    } on ApiException catch (e) {
      // token 过期或无效（业务错误码）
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

  /// 重试连接
  Future<void> retry() async {
    _state = AuthState.loading;
    _error = null;
    notifyListeners();
    await _checkToken();
  }

  /// 登录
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

  /// 注册
  Future<bool> register(String username, String password, String nickname) async {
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

  /// 登出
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

  /// 修改昵称
  Future<bool> updateNickname(String nickname) async {
    try {
      await _api.updateProfile(nickname: nickname);
      _user = User(
        id: _user!.id,
        username: _user!.username,
        nickname: nickname,
        avatar: _user!.avatar,
        createdAt: _user!.createdAt,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  /// 修改密码
  Future<bool> changePassword(String oldPassword, String newPassword) async {
    try {
      await _api.changePassword(oldPassword, newPassword);
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// 将异常转为用户友好的提示文字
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
    if (e is ApiException) {
      return e.message;
    }
    return '操作异常，请稍后重试';
  }
}
