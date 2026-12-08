import 'dart:convert';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/features/home/chat/models/chat_model.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:get/get.dart';

class ChatService {
  /// Client event the customer and driver apps send each other directly.
  static const clientMessageEvent = 'client-send-message';

  static const _incomingEvents = {
    'chat.message',
    'new.chat.message',
    clientMessageEvent,
  };

  static String bookingChannel(String bookingId) =>
      'private-chat.booking.$bookingId';

  /// Only the latest booking's chat is cached, under one key, so the cache
  /// can't grow with every ride. SharedPreferences keeps every key in memory.
  static const _cacheKey = 'chat_history';

  /// Old per-booking keys (`chat_history_<bookingId>`), removed on next save.
  static const _legacyCacheKeyPrefix = 'chat_history_';

  static const _maxCachedChats = 50;

  /// Cached chats for [bookingId], newest first. Empty when the cache holds
  /// another booking's chat.
  static Future<List<Chat>> loadCachedChats(String bookingId) async {
    if (bookingId.isEmpty) return [];

    try {
      final raw = AppPreference.getString(_cacheKey);
      if (raw.isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['booking_id'] != bookingId) return [];

      final chats = decoded['chats'];
      if (chats is! List) return [];

      return chats
          .whereType<Map>()
          .map((item) => Chat.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      LogUtils.printError('Chat cache load error: $e');
      return [];
    }
  }

  /// Replaces the cache with the newest [_maxCachedChats] of [chats]
  /// (newest first), dropping any other booking's chat.
  static Future<void> saveCachedChats(
    String bookingId,
    List<Chat> chats,
  ) async {
    if (bookingId.isEmpty) return;

    try {
      final encoded = jsonEncode({
        'booking_id': bookingId,
        'chats': chats
            .take(_maxCachedChats)
            .map((chat) => chat.toJson())
            .toList(),
      });
      await AppPreference.setString(_cacheKey, encoded);
      await AppPreference.removeKeysWithPrefix(_legacyCacheKeyPrefix);
    } catch (e) {
      LogUtils.printError('Chat cache save error: $e');
    }
  }

  static Future<List<Chat>> fetchChatHistory(String bookingId) async {
    final data = await Api().getJson(
      '${ApiConstants.getChatHistory}$bookingId',
    );
    return ChatListModel.fromJson(data).chats ?? [];
  }

  static List<Chat> mergeChats(List<Chat> primary, List<Chat> secondary) {
    final merged = <Chat>[...primary];
    for (final chat in secondary) {
      if (!isDuplicate(chat, merged)) {
        merged.add(chat);
      }
    }

    merged.sort((a, b) {
      final aTime = DateTime.tryParse(a.createdAt ?? '') ?? DateTime(1970);
      final bTime = DateTime.tryParse(b.createdAt ?? '') ?? DateTime(1970);
      return bTime.compareTo(aTime);
    });
    return merged;
  }

  static bool isDuplicate(Chat chat, List<Chat> chats) {
    if ((chat.id ?? '').isNotEmpty) {
      return chats.any((item) => item.id == chat.id);
    }

    return chats.any(
      (item) =>
          item.message == chat.message &&
          item.createdAt == chat.createdAt &&
          item.sender?.id == chat.sender?.id,
    );
  }

  static String? _lastOutgoingMessage;
  static DateTime? _lastOutgoingAt;
  static final Set<String> _recentlyHandledKeys = {};

  static String _messageDedupKey(Chat chat) =>
      '${chat.id ?? ''}|${chat.message}|${chat.createdAt}|${chat.sender?.id ?? ''}';

  static bool _markHandled(Chat chat) {
    final key = _messageDedupKey(chat);
    if (_recentlyHandledKeys.contains(key)) return false;
    _recentlyHandledKeys.add(key);
    Future.delayed(const Duration(seconds: 5), () {
      _recentlyHandledKeys.remove(key);
    });
    return true;
  }

  static Future<bool> handleIncomingSocketEvent(
    dynamic event,
    String bookingId,
  ) async {
    final chat = parseIncomingMessage(event, bookingId);
    if (chat == null) return false;

    final userId = AppPreference.getString(AppPreference.userId);
    if (isOwnMessage(chat, userId)) return true;

    final onChatScreen = Get.currentRoute.startsWith(Routes.chatScreen);
    if (onChatScreen) return true;

    if (!_markHandled(chat)) return true;

    await saveCachedChats(
      bookingId,
      mergeChats([chat], await loadCachedChats(bookingId)),
    );

    await FireBaseNotification().showChatNotification(
      title: AppString.newMessage.tr,
      body: chat.message ?? '',
      bookingId: bookingId,
      chatId: chat.id,
    );
    return true;
  }

  static void trackOutgoingMessage(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    _lastOutgoingMessage = trimmed;
    _lastOutgoingAt = DateTime.now();
  }

  /// Parses a socket event into a [Chat] for [bookingId]. Only events named
  /// in [eventNames] (defaults to every chat message event) are accepted.
  static Chat? parseIncomingMessage(
    dynamic events,
    String bookingId, {
    Set<String> eventNames = _incomingEvents,
  }) {
    if (events == null || bookingId.isEmpty) return null;

    try {
      final event = events is String ? jsonDecode(events) : events;
      if (event is! Map) return null;

      final eventName = event['event']?.toString();
      if (eventName == null || !eventNames.contains(eventName)) {
        return null;
      }

      final channel = event['channel']?.toString() ?? '';
      if (channel.isNotEmpty && !channel.contains(bookingId)) {
        return null;
      }

      dynamic rawData = event['data'];
      if (rawData is String && rawData.isNotEmpty) {
        rawData = jsonDecode(rawData);
      }
      if (rawData is! Map) return null;

      if (eventName == clientMessageEvent) {
        return _parseClientSendMessage(Map<String, dynamic>.from(rawData));
      }

      final chatJson = rawData['chat'] ?? rawData['message'] ?? rawData;
      if (chatJson is! Map) return null;

      final chat = Chat.fromJson(Map<String, dynamic>.from(chatJson));
      if ((chat.message ?? '').isEmpty) return null;
      return chat;
    } catch (e) {
      LogUtils.printWhite('Chat socket parse error: $e');
      return null;
    }
  }

  static Chat? _parseClientSendMessage(Map<String, dynamic> rawData) {
    final nestedChat = rawData['chat'];
    if (nestedChat is Map) {
      final chat = Chat.fromJson(Map<String, dynamic>.from(nestedChat));
      if ((chat.message ?? '').isNotEmpty) return chat;
    }

    final message = rawData['message']?.toString() ?? '';
    if (message.isEmpty) return null;

    OtherParticipant? sender;
    final senderJson = rawData['sender'];
    if (senderJson is Map) {
      sender = OtherParticipant.fromJson(Map<String, dynamic>.from(senderJson));
    }

    return Chat(
      id: rawData['id']?.toString(),
      message: message,
      messageType: rawData['message_type']?.toString(),
      isFromMe: rawData['is_from_me'] == true,
      sender: sender,
      createdAt:
          rawData['created_at']?.toString() ??
          DateTime.now().toUtc().toIso8601String(),
    );
  }

  static bool isOwnMessage(Chat chat, String userId) {
    if (chat.isFromMe == true) return true;
    if (chat.sender?.id?.toString() == userId) return true;

    final message = chat.message?.trim() ?? '';
    if (message.isNotEmpty &&
        _lastOutgoingMessage == message &&
        _lastOutgoingAt != null &&
        DateTime.now().difference(_lastOutgoingAt!) <
            const Duration(seconds: 5)) {
      return true;
    }

    return false;
  }

  static String? _subscribedBookingId;

  static void clearChatSubscriptionTracking() {
    _subscribedBookingId = null;
  }

  static Future<void> subscribeToBookingChat(String bookingId) async {
    if (bookingId.isEmpty) return;
    if (_subscribedBookingId == bookingId) return;

    if (_subscribedBookingId != null && _subscribedBookingId != bookingId) {
      unsubscribeFromBookingChat(_subscribedBookingId!);
    }

    for (
      var attempt = 0;
      attempt < 10 && AppConstant().socketId.isEmpty;
      attempt++
    ) {
      await Future.delayed(const Duration(seconds: 1));
    }

    if (AppConstant().socketId.isEmpty) {
      throw 'Socket is not connected';
    }

    final response = await Api().post(
      ApiConstants.socketAuthentication,
      bodyData: {
        'socket_id': AppConstant().socketId,
        'channel_name': bookingChannel(bookingId),
      },
    );

    if (response.statusCode != 200) {
      throw 'Statuscode :${response.statusCode} ::${response.body}';
    }

    final data = jsonDecode(response.body);
    SocketChannelService().sendPusherEvent('pusher:subscribe', {
      'channel': bookingChannel(bookingId),
      'auth': '${data['auth']}',
    });
    _subscribedBookingId = bookingId;
  }

  static void unsubscribeFromBookingChat(String bookingId) {
    if (bookingId.isEmpty || _subscribedBookingId != bookingId) return;

    SocketChannelService().sendPusherEvent('pusher:unsubscribe', {
      'channel': bookingChannel(bookingId),
    });
    _subscribedBookingId = null;
  }
}
