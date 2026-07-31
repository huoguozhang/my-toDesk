import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m_app/domain/models/device.dart';
import 'package:m_app/domain/use_cases/disconnect_remote_use_case.dart';
import 'package:m_app/platform/interfaces/media_source_service.dart';
import 'package:m_app/platform/interfaces/rtc_media_service.dart';
import 'package:m_app/platform/interfaces/signaling_service.dart';
import 'package:m_app/platform/models/platform_models.dart';
import 'package:m_app/platform/platform_services.dart';
import 'package:m_app/ui/features/remote_session/view_models/remote_session_view_model.dart';

// --- Mock RtcMediaService ---
class MockRtcMediaService implements RtcMediaService {
  final stateController = StreamController<RtcConnectionState>.broadcast();
  bool connectCalled = false;
  bool disconnectCalled = false;
  String? lastConnectedDeviceId;
  String? lastAnswerSdp;
  List<Map<String, dynamic>> receivedCandidates = [];
  List<ControlEvent> sentControls = [];

  @override
  Stream<RtcConnectionState> get connectionState => stateController.stream;

  @override
  Future<void> connectToDevice(String deviceId) async {
    connectCalled = true;
    lastConnectedDeviceId = deviceId;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalled = true;
  }

  @override
  Future<void> sendControl(ControlEvent event) async {
    sentControls.add(event);
  }

  @override
  Widget buildRemoteVideoView() => Container(color: Colors.black);

  @override
  Future<void> handleAnswer(String sdp) async {
    lastAnswerSdp = sdp;
  }

  @override
  Future<void> handleRemoteCandidate(Map<String, dynamic> candidate) async {
    receivedCandidates.add(candidate);
  }
}
// --- Mock SignalingService ---
class MockSignalingService implements SignalingService {
  final messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _stateController = StreamController<SignalingState>.broadcast();
  List<Map<String, dynamic>> sentMessages = [];
  bool connectCalled = false;

  @override
  Future<void> connect({
    required String deviceId,
    required String connectionCode,
  }) async {
    connectCalled = true;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> send(Map<String, dynamic> message) async {
    sentMessages.add(message);
  }

  @override
  Stream<Map<String, dynamic>> get onMessage => messageController.stream;

  @override
  Stream<SignalingState> get onStateChange => _stateController.stream;

  @override
  bool get isConnected => connectCalled;
}

// --- Mock MediaSourceService ---
class MockMediaSourceService implements MediaSourceService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// --- Mock PlatformServices ---
class MockPlatformServices implements PlatformServices {
  MockPlatformServices({required this.rtc, required this.signaling});

  @override
  final MockRtcMediaService rtc;

  @override
  final MockSignalingService signaling;

  @override
  MediaSourceService get mediaSource => MockMediaSourceService();

  @override
  Set<PlatformCapability> get capabilities => {PlatformCapability.webRtc};

  @override
  bool supports(PlatformCapability capability) =>
      capabilities.contains(capability);

  @override
  String get implementationName => 'mock';
}

// --- Mock DisconnectRemoteUseCase ---
class MockDisconnectUseCase extends DisconnectRemoteUseCase {
  bool called = false;
  String? lastSessionId;

  MockDisconnectUseCase()
      : super(platform: _DummyPlatform());

  @override
  Future<void> call(String sessionId) async {
    called = true;
    lastSessionId = sessionId;
  }
}

// 用于构造 MockDisconnectUseCase 的 dummy
class _DummyPlatform implements PlatformServices {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockRtcMediaService mockRtc;
  late MockSignalingService mockSignaling;
  late MockPlatformServices mockPlatform;
  late MockDisconnectUseCase mockDisconnect;
  late RemoteSessionViewModel vm;

  const testDevice = Device(
    id: 'device-123',
    code: '123456789',
    name: 'Test Mac',
    platform: 'macos',
    online: true,
  );

  setUp(() {
    mockRtc = MockRtcMediaService();
    mockSignaling = MockSignalingService();
    mockPlatform = MockPlatformServices(
      rtc: mockRtc,
      signaling: mockSignaling,
    );
    mockDisconnect = MockDisconnectUseCase();
    vm = RemoteSessionViewModel(
      device: testDevice,
      disconnectUseCase: mockDisconnect,
      platform: mockPlatform,
    );
  });

  tearDown(() {
    vm.dispose();
    mockRtc.stateController.close();
    mockSignaling.messageController.close();
  });

  group('RemoteSessionViewModel WebRTC 桥接', () {
    test('start 调用 rtc.connectToDevice', () async {
      await vm.start();
      expect(mockRtc.connectCalled, isTrue);
      expect(mockRtc.lastConnectedDeviceId, 'device-123');
    });

    test('收到 answer 信令消息 → 调用 rtc.handleAnswer', () async {
      await vm.start();

      mockSignaling.messageController.add({
        'type': 'answer',
        'sdp': 'v=0\r\n...',
      });
      await Future.microtask(() {});

      expect(mockRtc.lastAnswerSdp, 'v=0\r\n...');
    });

    test('收到 candidate 信令消息 → 调用 rtc.handleRemoteCandidate',
        () async {
      await vm.start();

      final candidate = {
        'candidate': 'candidate:1 1 udp 2130706431 192.168.1.1 12345 typ host',
        'sdpMid': '0',
        'sdpMLineIndex': 0,
      };
      mockSignaling.messageController.add({
        'type': 'candidate',
        'candidate': candidate,
      });
      await Future.microtask(() {});

      expect(mockRtc.receivedCandidates.length, 1);
      expect(mockRtc.receivedCandidates[0]['sdpMid'], '0');
    });

    test('收到 bye → 状态变为 disconnected', () async {
      await vm.start();

      mockSignaling.messageController.add({'type': 'bye'});
      await Future.microtask(() {});

      expect(vm.rtcState, RtcConnectionState.disconnected);
    });

    test('rtc 状态变化 → ViewModel 同步更新', () async {
      await vm.start();

      mockRtc.stateController.add(RtcConnectionState.connected);
      await Future.microtask(() {});
      expect(vm.isConnected, isTrue);

      mockRtc.stateController.add(RtcConnectionState.failed);
      await Future.microtask(() {});
      expect(vm.rtcState, RtcConnectionState.failed);
    });

    test('sendControl 转发到 rtc 层', () async {
      await vm.start();
      mockRtc.stateController.add(RtcConnectionState.connected);
      await Future.microtask(() {});

      const event = ControlEvent(
        type: ControlEventType.tap,
        x: 0.5,
        y: 0.3,
      );
      await vm.sendControl(event);

      expect(mockRtc.sentControls.length, 1);
      expect(mockRtc.sentControls[0].type, ControlEventType.tap);
    });

    test('未连接时 sendControl 不转发', () async {
      await vm.start();
      // 未发 connected 状态

      const event = ControlEvent(type: ControlEventType.tap, x: 0.1, y: 0.2);
      await vm.sendControl(event);

      expect(mockRtc.sentControls.isEmpty, isTrue);
    });

    test('stop 调用 disconnectUseCase', () async {
      await vm.start();
      await vm.stop();

      expect(mockDisconnect.called, isTrue);
    });
  });
}
