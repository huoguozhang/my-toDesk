import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/device.dart';
import '../constants/app_constants.dart';

class DeviceHistoryService {
  DeviceHistoryService({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// 获取历史连接设备列表（最近连接的在前）
  Future<List<Device>> getHistory() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(AppConstants.keyConnectedDevices);
    if (raw == null || raw.isEmpty) return [];

    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    final devices = list
        .map((e) => Device.fromJson(e as Map<String, dynamic>))
        .toList();
    // 按最近连接时间倒序
    devices.sort((a, b) {
      final at = a.lastConnectedAt ?? DateTime(2000);
      final bt = b.lastConnectedAt ?? DateTime(2000);
      return bt.compareTo(at);
    });
    return devices;
  }

  /// 添加或更新设备（按 code 去重，更新最近连接时间）
  Future<void> addOrUpdate(Device device) async {
    final prefs = await _getPrefs();
    final history = await getHistory();

    // 去重：移除同 code 的旧记录
    history.removeWhere((d) => d.code == device.code);

    // 确保带上最新连接时间
    final updated = device.lastConnectedAt != null
        ? device
        : device.copyWith(lastConnectedAt: DateTime.now());

    // 插入到头部
    history.insert(0, updated);

    await _saveList(prefs, history);
  }

  /// 删除单条记录
  Future<void> remove(String code) async {
    final prefs = await _getPrefs();
    final history = await getHistory();
    history.removeWhere((d) => d.code == code);
    await _saveList(prefs, history);
  }

  Future<void> _saveList(SharedPreferences prefs, List<Device> list) async {
    final json = jsonEncode(list.map((d) => d.toJson()).toList());
    await prefs.setString(AppConstants.keyConnectedDevices, json);
  }
}
