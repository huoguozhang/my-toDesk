import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/app_log.dart';

import '../interfaces/signaling_service.dart';

/// WebSocket 信令服务（macOS/Windows 通用实现）
///
/// 连接 server /d-app/signal，收发 JSON 消息（offer/answer/candidate/bye）
class WsSignalingService implements SignalingService {
  static const _tag = 'WsSignaling';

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
    AppLog.d(_tag, 'connecting, deviceId=$deviceId, code=$connectionCode');

    // 连接 server，携带设备 ID 和连接码作为 query 参数
    final uri = Uri.parse(
      '${AppConfig.signalingWsUrl}?deviceId=$deviceId&code=$connectionCode',
    );
    AppLog.d(_tag, 'ws uri=$uri');

    try {
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      // 监听消息流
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
      AppLog.d(_tag, 'connected successfully');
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
