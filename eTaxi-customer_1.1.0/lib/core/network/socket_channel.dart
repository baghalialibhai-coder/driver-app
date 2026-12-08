import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:e_taxi/core/network/connectivity_utils.dart';
import 'package:e_taxi/core/api/api_params.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';
import 'package:web_socket_channel/io.dart';

class SocketChannelService {
  static final SocketChannelService _instance =
      SocketChannelService._internal();

  factory SocketChannelService() => _instance;

  SocketChannelService._internal();

  IOWebSocketChannel? _channel;
  StreamSubscription? _subscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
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

  final Set<String> _subscribedChannels = {'user.all'};

  final BehaviorSubject<dynamic> _socketController = BehaviorSubject<dynamic>();

  Stream<dynamic> get onSocketDataListen => _socketController.stream;

  final BehaviorSubject<bool> _connectionController = BehaviorSubject<bool>();

  Stream<bool> get connectionStream => _connectionController.stream;

  bool get isConnected => _isConnected;

  void _log(String message) {
    if (kDebugMode) debugPrint(message);
  }

  static Map<String, dynamic>? parseEventPayload(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  Future<void> initSocket({
    required String url,
    Map<String, dynamic>? events,
    Map<String, dynamic>? subscriptionData,
    Duration? reconnectInterval,
    Duration? connectTimeout,
    int? maxReconnectAttempts,
  }) async {
    if (_isDisposed) return;

    // ensureConnected() below is a no-op while already connected, so
    // switching to a different URL would otherwise silently keep talking
    // to the old one. Detect the change before overwriting _url.
    final bool urlChanged = _url != null && _url != url;

    _url = url;
    _initialEvents = events;

    if (reconnectInterval != null) {
      _reconnectInterval = reconnectInterval;
    }

    if (connectTimeout != null) {
      _connectTimeout = connectTimeout;
    }

    if (maxReconnectAttempts != null) {
      _maxReconnectAttempts = maxReconnectAttempts;
    }

    final initialChannel = subscriptionData?[ApiParams.channel]?.toString();
    if (initialChannel != null && initialChannel.isNotEmpty) {
      _subscribedChannels.add(initialChannel);
    }

    if (urlChanged && _isConnected) {
      // Only safe to tear down when fully connected — cleaning up mid-connect
      // would null out _channel while _connect() still holds a reference to
      // the old one, causing a null-check crash when it resumes.
      _reconnectTimer?.cancel();
      _cleanup();
    }

    _listenConnectivity();
    ensureConnected();
  }

  void _listenConnectivity() {
    _connectivitySubscription ??= Connectivity().onConnectivityChanged.listen((
      result,
    ) {
      if (result.isOnline && !_isConnected && !_isConnecting && !_isDisposed) {
        _reconnectAttempts = 0;
        ensureConnected();
      }
    });
  }

  Future<bool> _hasNetworkInterface() async {
    final result = await Connectivity().checkConnectivity();
    return result.isOnline;
  }

  Future<bool> _resolveHost(String host) async {
    try {
      final addresses = await InternetAddress.lookup(
        host,
      ).timeout(const Duration(seconds: 8));
      if (addresses.isEmpty) {
        _log('Socket: DNS returned no addresses for $host');
        return false;
      }
      _log(
        'Socket: resolved $host → ${addresses.map((a) => a.address).join(", ")}',
      );
      return true;
    } on SocketException catch (e) {
      _log(
        'Socket: DNS lookup failed for $host — device cannot reach Pusher. '
        'Try mobile data, disable Private DNS/VPN, or check if ws-ap2.pusher.com is blocked. ($e)',
      );
      return false;
    } on TimeoutException {
      _log('Socket: DNS lookup timed out for $host');
      return false;
    }
  }

  Duration _reconnectDelay() {
    final base = _reconnectInterval.inSeconds;
    final multiplier = 1 << _reconnectAttempts.clamp(0, 4);
    final cap = base > 60 ? base : 60;
    final seconds = (base * multiplier).clamp(base, cap);
    return Duration(seconds: seconds);
  }

  Future<void> _connect() async {
    if (_url == null || _isDisposed) return;

    if (_isConnecting) {
      _log('Socket: already connecting');
      return;
    }

    if (!await _hasNetworkInterface()) {
      _log('Socket: skipped — no network connection');
      _scheduleReconnect();
      return;
    }

    final Uri? uri = Uri.tryParse(_url!);
    if (uri == null || uri.host.isEmpty) {
      _log('Socket: invalid url $_url');
      _scheduleReconnect();
      return;
    }

    if (!await _resolveHost(uri.host)) {
      _scheduleReconnect();
      return;
    }

    _isConnecting = true;
    _isConnected = false;
    _connectionController.add(false);

    try {
      _log('Socket: connecting to $_url');

      _channel = IOWebSocketChannel.connect(uri);
      // Without a timeout, a stalled handshake leaves _isConnecting stuck
      // true (the OS-level socket timeout can be far longer), which blocks
      // ensureConnected() from ever retrying.
      await _channel!.ready.timeout(_connectTimeout);

      _log('Socket: connected');

      _subscription = _channel!.stream.listen(
        (event) {
          _socketController.add(event);

          if (kDebugMode) {
            try {
              LogUtils.printSuccess('Socket data: ${jsonDecode(event)}');
            } catch (_) {
              LogUtils.printSuccess('Socket raw: $event');
            }
          }
        },
        onDone: _handleDisconnection,
        onError: (e) {
          _log('Socket error: $e');
          _handleDisconnection();
        },
        cancelOnError: true,
      );

      _reconnectAttempts = 0;
      _isConnected = true;
      _resubscribeDynamicChannels();

      if (_initialEvents != null) {
        _channel!.sink.add(jsonEncode(_initialEvents));
      }

      _connectionController.add(true);
    } catch (e) {
      _log('Socket connect failed: $e');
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
      _log('Socket send error: $e');
      _handleDisconnection();
    }
  }

  void sendPusherEvent(String event, Map<String, dynamic> data) {
    sendMessage({"event": event, "data": data});
  }

  void sendPusherEventChanel(
    String event,
    Map<String, dynamic> data, {
    required String channel,
  }) {
    sendMessage({"event": event, "data": data, ApiParams.channel: channel});
  }

  void subscribeChannel(String channel) {
    if (channel.isEmpty) return;

    _subscribedChannels.add(channel);
    _log('[SOCKET] subscribeChannel: $channel (connected=$_isConnected)');

    if (_isConnected && _channel != null) {
      _sendSubscribe(channel);
    } else {
      ensureConnected();
    }
  }

  void unsubscribeChannel(String channel) {
    if (channel.isEmpty || !_subscribedChannels.contains(channel)) return;

    _subscribedChannels.remove(channel);
    _log('[SOCKET] unsubscribeChannel: $channel');

    if (_isConnected && _channel != null) {
      _channel!.sink.add(
        jsonEncode({
          'event': 'pusher:unsubscribe',
          'data': {ApiParams.channel: channel},
        }),
      );
    }
  }

  void _sendSubscribe(String channel) {
    if (_channel == null) return;
    try {
      _channel!.sink.add(
        jsonEncode({
          'event': 'pusher:subscribe',
          'data': {ApiParams.channel: channel},
        }),
      );
    } catch (e) {
      _log('[SOCKET] subscribe failed $channel: $e');
    }
  }

  void _resubscribeDynamicChannels() {
    for (final channel in _subscribedChannels) {
      _sendSubscribe(channel);
    }
    _log('[SOCKET] resubscribed: $_subscribedChannels');
  }

  void ensureConnected() {
    if (!_isConnected && !_isConnecting && !_isDisposed) {
      _log('Socket: ensureConnected()');
      _connect();
    }
  }

  void _handleDisconnection() {
    if (_isDisposed) return;

    _cleanup();
    _connectionController.add(false);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_isDisposed) return;

    if (_maxReconnectAttempts != -1 &&
        _reconnectAttempts >= _maxReconnectAttempts) {
      _log('Socket: max reconnect attempts reached, giving up');
      return;
    }

    _reconnectAttempts++;
    _reconnectTimer?.cancel();

    final delay = _reconnectDelay();
    _log(
      'Socket: reconnect attempt $_reconnectAttempts in ${delay.inSeconds}s',
    );

    _reconnectTimer = Timer(delay, () {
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
    if (dispose) {
      _connectivitySubscription?.cancel();
      _connectivitySubscription = null;
    }
    _cleanup();
    _connectionController.add(false);
  }

  void dispose() {
    disconnect(dispose: true);
    _socketController.close();
    _connectionController.close();
  }
}
