import 'dart:convert';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/features/home/chat/models/chat_model.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/log_utils.dart';

class ChatService {
  /// Client event the driver and customer apps send each other directly.
  static const clientMessageEvent = 'client-send-message';

  static String bookingChannel(String bookingId) =>
      'private-chat.booking.$bookingId';

  /// Chat history for [bookingId], newest first.
  static Future<List<Chat>> getChatHistory(String bookingId) async {
    final url = "${ApiConstants.getChatHistory}$bookingId";
    LogUtils.printAction("CHAT_API getMsgHistory → GET $url");
    final chats = ChatListModel.fromJson(await Api().getJson(url)).chats ?? [];
    LogUtils.printAction(
      "CHAT_API getMsgHistory loaded ${chats.length} messages",
    );
    return chats;
  }

  /// Authorizes this socket connection for the booking's private chat
  /// channel and returns the Pusher `auth` signature to subscribe with.
  /// Throws when the server does not answer with 200.
  static Future<String> authenticateChannel(String bookingId) async {
    final channelName = bookingChannel(bookingId);
    LogUtils.printAction(
      "CHAT_API socketAuth → POST ${ApiConstants.socketAuthentication} | "
      "socket_id=${Constants.socketId} | channel=$channelName",
    );
    final response = await Api().post(
      ApiConstants.socketAuthentication,
      bodyData: {
        ApiParams.socketId: Constants.socketId,
        "channel_name": channelName,
      },
    );
    LogUtils.printSuccess(
      "CHAT_API socketAuth ← ${response.statusCode} | body: ${response.body}",
    );
    if (response.statusCode != 200) {
      throw "Statuscode :${response.statusCode} ::${response.body}";
    }
    return "${jsonDecode(response.body)['auth']}";
  }
}
