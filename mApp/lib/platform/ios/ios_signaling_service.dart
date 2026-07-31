import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/app_log.dart';
import '../interfaces/signaling_service.dart';

/// iOS 真实 WebSocket 信令服务
///
/// 连接 server /m-app/signal（主控端），收发 JSON 消息
class IosSignalingService implements SignalingService {
  static const _tag = 'IosSignaling';

  WebSocketChannel? _channel;

  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _stateController = StreamController<SignalingState>.broadcast();

  @override
  Stream<Map<String, dynamic>> get onMessage => _messageController.stream;

  @override
  Stream<SignalingState> get onStateChange => _stateController.stream;

  @override
  bool get isConnected => _channel != null;

  @override
  Future<void> connect({required String deviceId, required String connectionCode}) async {
    _stateController.add(SignalingState.connecting);
    AppLog.d(_tag, 'connecting, deviceId=$deviceId');

    // 主控端连接只需 deviceId，不需要 code
    final uri = Uri.parse(
      '${AppConfig.signalingWsUrl}?deviceId=$deviceId',
    );
    AppLog.d(_tag, 'ws uri=$uri');

    try {
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      _channel!.stream.listen(
        (raw) {
          AppLog.d(_tag, 'received: $raw');
          final msg = jsonDecode(raw as String) as Map<String, dynamic>;
          _messageController.add(msg);
        },
        onDone: () {
          AppLog.d(_tag, 'connection closed');
          _channel = null;
          _stateController.add(SignalingState.disconnected);
        },
        onError: (e) {
          AppLog.e(_tag, 'ws error', e);
          _channel = null;
          _stateController.add(SignalingState.error);
        },
      );

      _stateController.add(SignalingState.connected);
      AppLog.d(_tag, 'connected');
    } catch (e) {
      AppLog.e(_tag, 'connect failed', e);
      _stateController.add(SignalingState.error);
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    AppLog.d(_tag, 'disconnecting');
    await _channel?.sink.close();
    _channel = null;
  }

  @override
  Future<void> send(Map<String, dynamic> message) async {
    final json = jsonEncode(message);
    AppLog.d(_tag, 'send: $json');
    _channel?.sink.add(json);
  }
}
