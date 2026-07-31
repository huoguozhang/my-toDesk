import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m_app/core/services/device_history_service.dart';
import 'package:m_app/domain/models/device.dart';
import 'package:m_app/platform/interfaces/media_source_service.dart';
import 'package:m_app/platform/interfaces/rtc_media_service.dart';
import 'package:m_app/platform/interfaces/signaling_service.dart';
import 'package:m_app/platform/models/platform_models.dart';
import 'package:m_app/platform/platform_services.dart';
import 'package:m_app/ui/features/home/view_models/home_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- Mock SignalingService ---
class MockSignalingService implements SignalingService {
  final StreamController<Map<String, dynamic>> messageController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<SignalingState> stateController =
      StreamController<SignalingState>.broadcast();

  bool connectCalled = false;
  bool disconnectCalled = false;
  List<Map<String, dynamic>> sentMessages = [];
  bool shouldThrowOnConnect = false;

  @override
  Future<void> connect({
    required String deviceId,
    required String connectionCode,
  }) async {
    connectCalled = true;
    if (shouldThrowOnConnect) {
      throw Exception('connection error');
    }
  }

  @override
  Future<void> disconnect() async {
    disconnectCalled = true;
  }

  @override
  Future<void> send(Map<String, dynamic> message) async {
    sentMessages.add(message);
  }

  @override
  Stream<Map<String, dynamic>> get onMessage => messageController.stream;

  @override
  Stream<SignalingState> get onStateChange => stateController.stream;
// PLACEHOLDER_PART2

  @override
  bool get isConnected => connectCalled && !disconnectCalled;
}

// --- Mock RtcMediaService ---
class MockRtcMediaService implements RtcMediaService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// --- Mock MediaSourceService ---
class MockMediaSourceService implements MediaSourceService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// --- Mock PlatformServices ---
class MockPlatformServices implements PlatformServices {
  MockPlatformServices({required this.signaling});

  @override
  final MockSignalingService signaling;

  @override
  RtcMediaService get rtc => MockRtcMediaService();

  @override
  MediaSourceService get mediaSource => MockMediaSourceService();

  @override
  Set<PlatformCapability> get capabilities => {};

  @override
  bool supports(PlatformCapability capability) => false;

  @override
  String get implementationName => 'mock';
}

// --- Mock DeviceHistoryService ---
class MockDeviceHistoryService extends DeviceHistoryService {
  final List<Device> recorded = [];

  MockDeviceHistoryService() : super(prefs: null);

  @override
  Future<void> addOrUpdate(Device device) async {
    recorded.add(device);
  }

  @override
  Future<List<Device>> getHistory() async => recorded;

  @override
  Future<void> remove(String code) async {
    recorded.removeWhere((d) => d.code == code);
  }
}

// PLACEHOLDER_MAIN

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockSignalingService mockSignaling;
  late MockPlatformServices mockPlatform;
  late MockDeviceHistoryService mockHistory;
  late HomeViewModel vm;

  setUp(() {
    mockSignaling = MockSignalingService();
    mockPlatform = MockPlatformServices(signaling: mockSignaling);
    mockHistory = MockDeviceHistoryService();
    vm = HomeViewModel(platform: mockPlatform, deviceHistory: mockHistory);
  });

  tearDown(() {
    vm.dispose();
    mockSignaling.messageController.close();
    mockSignaling.stateController.close();
  });

  group('HomeViewModel connectToDevice', () {
    test('连接中重复调用忽略，状态仍为 connecting', () async {
      // 第一次连接
      vm.connectToDevice('123456789', 'pwd', localDeviceId: 'local1');
      await Future.microtask(() {});
      expect(vm.status, HomeConnectionStatus.connecting);

      // 重复调用
      vm.connectToDevice('123456789', 'pwd', localDeviceId: 'local1');
      await Future.microtask(() {});
      expect(vm.status, HomeConnectionStatus.connecting);
      // send 只调用了一次
      expect(mockSignaling.sentMessages.length, 1);
    });

    test('连接成功 → status=connected, connectedDevice 正确', () async {
      vm.connectToDevice('111222333', 'pass', localDeviceId: 'dev1');
      await Future.microtask(() {});

      // 模拟服务端返回 allowed
      mockSignaling.messageController.add({
        'type': 'connect_result',
        'allowed': true,
      });
      await Future.microtask(() {});

      expect(vm.status, HomeConnectionStatus.connected);
      expect(vm.connectedDevice, isNotNull);
      expect(vm.connectedDevice!.code, '111222333');
      expect(vm.error, isNull);
      // 验证设备记录到历史
      expect(mockHistory.recorded.length, 1);
      expect(mockHistory.recorded.first.code, '111222333');
    });

    test('连接被拒绝 → status=failed, error 有值', () async {
      vm.connectToDevice('999888777', 'bad', localDeviceId: 'dev1');
      await Future.microtask(() {});

      mockSignaling.messageController.add({
        'type': 'connect_result',
        'allowed': false,
        'reason': '密码错误',
      });
      await Future.microtask(() {});

      expect(vm.status, HomeConnectionStatus.failed);
      expect(vm.error, '密码错误');
      // 不记录到历史
      expect(mockHistory.recorded.length, 0);
    });
// PLACEHOLDER_TESTS2

    test('连接成功时 lastPassword 记录到 Device 历史', () async {
      vm.connectToDevice('111222333', 'secretPwd', localDeviceId: 'dev1');
      await Future.microtask(() {});

      mockSignaling.messageController.add({
        'type': 'connect_result',
        'allowed': true,
      });
      await Future.microtask(() {});

      expect(mockHistory.recorded.length, 1);
      expect(mockHistory.recorded.first.lastPassword, 'secretPwd');
    });

    test('授权模式连接成功时 lastPassword 为空字符串', () async {
      vm.connectToDevice('111222333', '', localDeviceId: 'dev1');
      await Future.microtask(() {});

      mockSignaling.messageController.add({
        'type': 'connect_result',
        'allowed': true,
      });
      await Future.microtask(() {});

      expect(mockHistory.recorded.length, 1);
      expect(mockHistory.recorded.first.lastPassword, '');
    });

    test('连接超时 → 60s 后 status=failed', () {
      fakeAsync((fake) {
        vm.connectToDevice('111222333', 'pwd', localDeviceId: 'dev1');
        fake.elapse(Duration.zero); // 让 microtask 执行
        expect(vm.status, HomeConnectionStatus.connecting);

        // 推进 60 秒
        fake.elapse(const Duration(seconds: 60));
        expect(vm.status, HomeConnectionStatus.failed);
        expect(vm.error, '连接超时，未收到响应');
        expect(mockSignaling.disconnectCalled, isTrue);
      });
    });

    test('信令断开 → status=failed', () async {
      vm.connectToDevice('111222333', 'pwd', localDeviceId: 'dev1');
      await Future.microtask(() {});

      // 模拟信令断开
      mockSignaling.stateController.add(SignalingState.disconnected);
      await Future.microtask(() {});

      expect(vm.status, HomeConnectionStatus.failed);
      expect(vm.error, '信令连接断开');
    });

    test('信令 error 状态 → status=failed', () async {
      vm.connectToDevice('111222333', 'pwd', localDeviceId: 'dev1');
      await Future.microtask(() {});

      mockSignaling.stateController.add(SignalingState.error);
      await Future.microtask(() {});

      expect(vm.status, HomeConnectionStatus.failed);
      expect(vm.error, '信令连接断开');
    });

    test('取消连接 → status=idle', () async {
      vm.connectToDevice('111222333', 'pwd', localDeviceId: 'dev1');
      await Future.microtask(() {});
      expect(vm.status, HomeConnectionStatus.connecting);

      vm.cancelConnect();
      expect(vm.status, HomeConnectionStatus.idle);
      expect(vm.error, isNull);
      expect(mockSignaling.disconnectCalled, isTrue);
    });

    test('密码为空时不发 password 字段', () async {
      vm.connectToDevice('111222333', '', localDeviceId: 'dev1');
      await Future.microtask(() {});

      expect(mockSignaling.sentMessages.length, 1);
      final msg = mockSignaling.sentMessages.first;
      expect(msg.containsKey('password'), isFalse);
      expect(msg['type'], 'connect_request');
      expect(msg['targetDeviceCode'], '111222333');
    });

    test('密码非空时发送 password 字段', () async {
      vm.connectToDevice('111222333', 'mypass', localDeviceId: 'dev1');
      await Future.microtask(() {});

      final msg = mockSignaling.sentMessages.first;
      expect(msg['password'], 'mypass');
    });

    test('connect 抛异常 → status=failed', () async {
      mockSignaling.shouldThrowOnConnect = true;
      vm.connectToDevice('111222333', 'pwd', localDeviceId: 'dev1');
      await Future.microtask(() {});

      expect(vm.status, HomeConnectionStatus.failed);
      expect(vm.error, contains('连接失败'));
    });
  });
}
