import 'dart:async';

import '../interfaces/signaling_service.dart';

class StubSignaling implements SignalingService {
  final _msg = StreamController<Map<String, dynamic>>.broadcast();
  final _state = StreamController<SignalingState>.broadcast();

  @override
  Stream<Map<String, dynamic>> get onMessage => _msg.stream;

  @override
  Stream<SignalingState> get onStateChange => _state.stream;

  @override
  bool get isConnected => false;

  @override
  Future<void> connect({required String deviceId, required String connectionCode}) async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> send(Map<String, dynamic> message) async {}
}