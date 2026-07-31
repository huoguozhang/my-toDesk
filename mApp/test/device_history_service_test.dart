import 'package:flutter_test/flutter_test.dart';
import 'package:m_app/core/services/device_history_service.dart';
import 'package:m_app/domain/models/device.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DeviceHistoryService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    service = DeviceHistoryService();
  });

  group('DeviceHistoryService', () {
    test('初始为空列表', () async {
      final history = await service.getHistory();
      expect(history, isEmpty);
    });

    test('添加设备 → 列表有 1 条', () async {
      final device = Device(
        id: '1',
        code: '111222333',
        name: '测试设备',
        platform: 'desktop',
        online: true,
      );
      await service.addOrUpdate(device);

      final history = await service.getHistory();
      expect(history.length, 1);
      expect(history.first.code, '111222333');
      expect(history.first.lastConnectedAt, isNotNull);
    });

    test('重复添加同 code → 更新时间，不重复', () async {
      final device1 = Device(
        id: '1',
        code: '111222333',
        name: '设备A',
        platform: 'desktop',
        online: true,
        lastConnectedAt: DateTime(2024, 1, 1),
      );
      await service.addOrUpdate(device1);
// PLACEHOLDER_REST

      final device2 = Device(
        id: '1',
        code: '111222333',
        name: '设备A改名',
        platform: 'desktop',
        online: false,
        lastConnectedAt: DateTime(2024, 6, 15),
      );
      await service.addOrUpdate(device2);

      final history = await service.getHistory();
      expect(history.length, 1);
      expect(history.first.name, '设备A改名');
      expect(history.first.lastConnectedAt, DateTime(2024, 6, 15));
    });

    test('删除 → 列表减少', () async {
      await service.addOrUpdate(Device(
        id: '1',
        code: '111111111',
        name: '设备1',
        platform: 'desktop',
        online: true,
      ));
      await service.addOrUpdate(Device(
        id: '2',
        code: '222222222',
        name: '设备2',
        platform: 'ios',
        online: true,
      ));

      var history = await service.getHistory();
      expect(history.length, 2);

      await service.remove('111111111');
      history = await service.getHistory();
      expect(history.length, 1);
      expect(history.first.code, '222222222');
    });

    test('多个设备排序：最近连接的在前', () async {
      await service.addOrUpdate(Device(
        id: '1',
        code: '111111111',
        name: '旧设备',
        platform: 'desktop',
        online: true,
        lastConnectedAt: DateTime(2024, 1, 1),
      ));
      await service.addOrUpdate(Device(
        id: '2',
        code: '222222222',
        name: '新设备',
        platform: 'desktop',
        online: true,
        lastConnectedAt: DateTime(2024, 7, 1),
      ));

      final history = await service.getHistory();
      expect(history.length, 2);
      expect(history[0].code, '222222222'); // 新设备在前
      expect(history[1].code, '111111111'); // 旧设备在后
    });
  });
}
