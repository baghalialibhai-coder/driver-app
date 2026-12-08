import 'dart:async';
import 'dart:convert';

import 'package:e_taxi/utils/api_params.dart';
import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';
import 'package:web_socket_channel/io.dart';

/// App-wide Pusher-protocol websocket client. A singleton because there is
/// exactly one live socket per app session and multiple screens
/// (chat, navigation, home) attach to the same connection/stream.
class SocketChannelService {
  static final SocketChannelService _instance =
      SocketChannelService._internal();

  factory SocketChannelService() => _instance;

  SocketChannelService._internal();

  IOWebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _reconnectTimer;

  bool _isConnecting = false;
  bool _isConnected = false;
  bool _isDisposed = false;

  int _reconnectAttempts = 0;

  String? _url;
  Duration _reconnectInterval = const Duration(seconds: 3);
  Duration _connectTimeout = const Duration(seconds: 10);
  int _maxReconnectAttempts = -1;

  Map<String, dynamic>? _initialEvents;
  Map<String, dynamic>? _subscriptionData;

  final PublishSubject<dynamic> _socketController = PublishSubject<dynamic>();

  Stream<dynamic> get onSocketDataListen => _socketController.stream;

  final BehaviorSubject<bool> _connectionController = BehaviorSubject<bool>();

  Stream<bool> get connectionStream => _connectionController.stream;

  bool get isConnected => _isConnected;

  Future<void> initSocket({
    required String url,
    Map<String, dynamic>? events,
    Map<String, dynamic>? subscriptionData,
    Duration? reconnectInterval,
    Duration? connectTimeout,
    int? maxReconnectAttempts,
  }) async {
    if (_isDisposed) return;

    // ensureConnected() below is a no-op while already connected, so a
    // reconnect to a *different* URL would otherwise silently keep talking
    // to the old one. Detect the change before overwriting _url.
    final bool urlChanged = _url != null && _url != url;

    _url = url;
    _initialEvents = events;
    _subscriptionData = subscriptionData;

    if (reconnectInterval != null) {
      _reconnectInterval = reconnectInterval;
    }

    if (connectTimeout != null) {
      _connectTimeout = connectTimeout;
    }

    if (maxReconnectAttempts != null) {
      _maxReconnectAttempts = maxReconnectAttempts;
    }

    if (urlChanged && _isConnected) {
      // Only safe to tear down when fully connected — cleaning up mid-connect
      // would null out _channel while _connect() still holds a reference to
      // the old one, causing a null-check crash when it resumes.
      _reconnectTimer?.cancel();
      _cleanup();
    }

    ensureConnected();
  }

  Future<void> _connect() async {
    if (_url == null || _isDisposed) return;

    if (_isConnecting) {
      return;
    }

    _isConnecting = true;
    _isConnected = false;
    _connectionController.add(false);

    try {
      _channel = IOWebSocketChannel.connect(Uri.parse(_url!));
      // Without a timeout, a stalled handshake leaves _isConnecting stuck
      // true (the OS-level socket timeout can be far longer), which blocks
      // ensureConnected() from ever retrying.
      await _channel!.ready.timeout(_connectTimeout);

      if (_subscriptionData != null) {
        // Pusher protocol handshake: subscribe to the channel before
        // anything else can be sent over it.
        _channel!.sink.add(
          jsonEncode({
            ApiParams.socketEnvelopeEvent: "pusher:subscribe",
            ApiParams.data: _subscriptionData,
          }),
        );
      }

      if (_initialEvents != null) {
        _channel!.sink.add(jsonEncode(_initialEvents));
      }

      _subscription = _channel!.stream.listen(
        (event) {
          _socketController.add(event);

          if (kDebugMode) {
            debugPrint('Socket raw: $event');
          }
        },
        onDone: _handleDisconnection,
        onError: (e) {
          if (kDebugMode) {
            debugPrint('Socket error: $e');
          }
          _handleDisconnection();
        },
        cancelOnError: true,
      );

      _reconnectAttempts = 0;
      _isConnected = true;
      _connectionController.add(true);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Socket connect failed: $e');
      }
      _handleDisconnection();
    } finally {
      _isConnecting = false;
    }
  }

  void sendMessage(dynamic message) {
    if (!_isConnected || _channel == null) return;

    try {
      if (message is String) {
        _channel!.sink.add(message);
      } else {
        _channel!.sink.add(jsonEncode(message));
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Socket send error: $e');
      }
      _handleDisconnection();
    }
  }

  void sendPusherEvent(String event, Map<String, dynamic> data) {
    sendMessage({ApiParams.socketEnvelopeEvent: event, ApiParams.data: data});
  }

  void sendPusherEventChanel(
    String event,
    Map<String, dynamic> data, {
    required String channel,
  }) {
    sendMessage({
      ApiParams.socketEnvelopeEvent: event,
      ApiParams.data: data,
      ApiParams.socketEnvelopeChannel: channel,
    });
  }

  void ensureConnected() {
    if (!_isConnected && !_isConnecting && !_isDisposed) {
      if (kDebugMode) {
        debugPrint('Socket: ensureConnected()');
      }
      _connect();
    }
  }

  void _handleDisconnection() {
    if (_isDisposed) return;

    _cleanup();
    _connectionController.add(false);

    // -1 means "retry forever"; otherwise stop once the cap is hit.
    if (_maxReconnectAttempts == -1 ||
        _reconnectAttempts < _maxReconnectAttempts) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnectAttempts++;
    _reconnectTimer?.cancel();

    _reconnectTimer = Timer(_reconnectInterval, () {
      ensureConnected();
    });
  }

  void _cleanup() {
    _subscription?.cancel();
    _subscription = null;

    try {
      _channel?.sink.close();
    } catch (_) {}

    _channel = null;
    _isConnected = false;
  }

  void disconnect({bool dispose = false}) {
    _isDisposed = dispose;
    _reconnectTimer?.cancel();
    _cleanup();
    if (!_connectionController.isClosed) {
      _connectionController.add(false);
    }
  }

  void dispose() {
    disconnect(dispose: true);
    _socketController.close();
    _connectionController.close();
  }
}
