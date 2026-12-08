import 'dart:async';
import 'dart:convert';

import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/features/home/chat/models/chat_model.dart';
import 'package:e_taxi/features/home/chat/repositories/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String bookingId;

  const ChatScreen({required this.bookingId, super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  RxBool isLoading = true.obs;
  final SocketChannelService _socketService = SocketChannelService();

  @override
  void initState() {
    super.initState();
    socketAuthConnection();

    getMsgHistory();

    _socketStream = _socketService.onSocketDataListen.listen((events) {
      try {
        if (events != null) {
          var event = jsonDecode(events);
          LogUtils.printAction("CHAT_SOCKET receive ← $event");
          if (event['event'] == ChatService.clientMessageEvent) {
            chatList.insert(
              0,
              Chat(
                message: (jsonDecode(event['data']))['message'],
                createdAt:
                    DateTime.now().toUtc().toIso8601String().split('.').first +
                    '.000000Z',
              ),
            );
          }
        }
      } catch (e, st) {
        LogUtils.printError("socket error :$e , $st");
      }
    });
  }

  Future<void> getMsgHistory() async {
    try {
      chatList.value = await ChatService.getChatHistory(widget.bookingId);
    } catch (e, st) {
      LogUtils.printError("CHAT_API getMsgHistory error: $e | $st");
    } finally {
      isLoading(false);
    }
  }

  Future<void> socketAuthConnection() async {
    try {
      if (Constants.socketId.isEmpty) {
        await Future.delayed(const Duration(seconds: 3));
      }
      final auth = await ChatService.authenticateChannel(widget.bookingId);
      _socketService.sendPusherEvent("pusher:subscribe", {
        "channel": ChatService.bookingChannel(widget.bookingId),
        "auth": auth,
      });
    } catch (e, st) {
      LogUtils.printError("SOCKET AUTH ERROR $e, $st");
      Get.back();
      AppSnackBar.showErrorSnackBar(message: "Something are wrong!");
    }
  }

  Future<void> sendMessage(String msg) async {
    if (msg.isEmpty) {
      return;
    }
    try {
      final channel = ChatService.bookingChannel(widget.bookingId);
      LogUtils.printAction(
        "CHAT_SOCKET send → event=${ChatService.clientMessageEvent} | channel=$channel | message=$msg",
      );
      _socketService.sendPusherEventChanel(ChatService.clientMessageEvent, {
        "message": msg,
        "message_type": "text",
        "metadata": {},
      }, channel: channel);

      chatList.insert(
        0,
        Chat(
          message: msg,
          sender: OtherParticipant(
            id: AppPreference.getString(AppPreference.userId),
          ),
          createdAt:
              DateTime.now().toUtc().toIso8601String().split('.').first +
              '.000000Z',
        ),
      );
      controller.clear();
    } catch (e, st) {
      LogUtils.printError("send Msg Error :$e, $st");
    }
  }

  StreamSubscription<dynamic>? _socketStream;

  @override
  void dispose() {
    LogUtils.printWarning(
      "CHAT_SCREEN dispose → unsubscribing & clearing ${chatList.length} local messages",
    );
    super.dispose();
    chatList.clear();

    if (!Get.previousRoute.startsWith(Routes.mapNavigationScreen)) {
      _socketService.sendPusherEvent("pusher:unsubscribe", {
        "channel": ChatService.bookingChannel(widget.bookingId),
      });
    }
    _socketStream?.cancel();
  }

  TextEditingController controller = TextEditingController();
  String userId = AppPreference.getString(AppPreference.userId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(centerTitle: false, title: AppString.chat.tr),
      body: SafeArea(
        bottom: Utils().checkPlatForm,

        child: Obx(
          () => isLoading.value
              ? Center(child: CircularProgressIndicator())
              : Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: ListView.separated(
                        separatorBuilder: (context, index) => 6.verticalSpace,
                        itemCount: chatList.length,
                        reverse: true,
                        itemBuilder: (context, index) {
                          final data = chatList[index];
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: data.sender?.id == userId
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: data.sender?.id == userId
                                    ? CrossAxisAlignment.end
                                    : CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    margin: EdgeInsets.only(
                                      left: data.sender?.id == userId
                                          ? Get.width * 0.4
                                          : 0,
                                      right: data.sender?.id == userId
                                          ? 0
                                          : Get.width * .4,
                                    ),

                                    padding: EdgeInsets.all(12.w),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                    child: Text(data.message ?? ""),
                                  ),
                                  if (Utils()
                                      .time(data.createdAt ?? "")
                                      .isNotEmpty)
                                    CommonText(
                                      string: Utils().time(
                                        data.createdAt ?? "",
                                      ),
                                      fontSize: 12.sp,
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    16.verticalSpace,
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(controller: controller),
                        ),
                        8.horizontalSpace,
                        GestureDetector(
                          onTap: () {
                            sendMessage(controller.text.trim());
                          },
                          child: Container(
                            height: 48.h,
                            width: 48.h,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4.r),
                              color: AppColors.mainPrimaryColor,
                            ),
                            alignment: Alignment.center,
                            child: CustomImage(image: IconAsset.sendIcon),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ).paddingAll(16.w),
    );
  }
}

RxList<Chat> chatList = <Chat>[].obs;
