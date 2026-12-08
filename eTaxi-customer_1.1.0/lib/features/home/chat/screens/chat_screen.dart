import 'dart:async';

import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/chat/models/chat_model.dart';
import 'package:e_taxi/features/home/chat/repositories/chat_service.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class ChatScreen extends StatefulWidget {
  final String bookingId;

  const ChatScreen({required this.bookingId, super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const List<String> _quickReplies = [
    AppString.quickReplyAtGate,
    AppString.quickReplyWait2Min,
    AppString.quickReplyCallMe,
  ];

  final SocketChannelService _socketService = SocketChannelService();
  final TextEditingController _controller = TextEditingController();
  final String _userId = AppPreference.getString(AppPreference.userId);

  /// Newest first; the list view is reversed.
  final RxList<Chat> _chatList = <Chat>[].obs;
  final RxBool _isLoading = true.obs;
  StreamSubscription<dynamic>? _socketStream;

  bool _isMine(Chat chat) =>
      chat.isFromMe == true || chat.sender?.id == _userId;

  @override
  void initState() {
    super.initState();
    _subscribeToChat();
    _loadHistory();
    _socketStream = _socketService.onSocketDataListen.listen(_onSocketEvent);
  }

  @override
  void dispose() {
    _socketStream?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _subscribeToChat() async {
    try {
      await ChatService.subscribeToBookingChat(widget.bookingId);
    } catch (e, st) {
      LogUtils.printError("SOCKET AUTH ERROR $e, $st");
      Get.back();
      AppSnackBar.showErrorSnackBar(message: AppString.somethingWentWrong.tr);
    }
  }

  /// Shows the API history and refreshes the cache with it. Falls back to
  /// the cached chat only when the API call fails.
  Future<void> _loadHistory() async {
    try {
      _chatList.value = await ChatService.fetchChatHistory(widget.bookingId);
      ChatService.saveCachedChats(widget.bookingId, _chatList);
    } catch (e) {
      LogUtils.printError("Chat history error: $e");
      _chatList.value = await ChatService.loadCachedChats(widget.bookingId);
    } finally {
      _isLoading(false);
    }
  }

  /// Adds a new message to the top of the list and keeps the cache in step,
  /// so a later history failure still shows it.
  void _addMessage(Chat chat) {
    _chatList.insert(0, chat);
    ChatService.saveCachedChats(widget.bookingId, _chatList);
  }

  /// Adds the driver's messages for this booking. Our own messages are
  /// already in the list from [_sendMessage].
  void _onSocketEvent(dynamic event) {
    final chat = ChatService.parseIncomingMessage(
      event,
      widget.bookingId,
      eventNames: const {ChatService.clientMessageEvent},
    );
    if (chat == null || _isMine(chat)) return;
    _addMessage(chat);
  }

  void _sendMessage(String msg) {
    if (msg.isEmpty) return;
    try {
      ChatService.trackOutgoingMessage(msg);
      _socketService.sendPusherEventChanel(ChatService.clientMessageEvent, {
        "message": msg,
        "message_type": "text",
        "metadata": {},
      }, channel: ChatService.bookingChannel(widget.bookingId));
      _addMessage(
        Chat(
          message: msg,
          sender: OtherParticipant(id: _userId),
          createdAt: DateTime.now().toUtc().toIso8601String(),
        ),
      );
    } catch (e, st) {
      LogUtils.printError("send Msg Error :$e, $st");
    }
  }

  /// Sends what's in the input field and clears it. Quick replies call
  /// [_sendMessage] directly so they don't wipe a half-typed message.
  void _sendTypedMessage() {
    final msg = _controller.text.trim();
    if (msg.isEmpty) return;
    _sendMessage(msg);
    _controller.clear();
  }

  /// The person on the other side of the chat. Comes from the chat history;
  /// when there is no history yet, falls back to the driver of the active
  /// booking if it's the same booking.
  OtherParticipant? get _otherParticipant {
    final fromHistory = _chatList.firstWhereOrNull(
      (chat) => (chat.otherParticipant?.name ?? "").isNotEmpty,
    );
    if (fromHistory != null) return fromHistory.otherParticipant;
    final data = riderBookingModel.value?.data;
    final activeBookingId = data?.booking?.id ?? data?.bookingId;
    final driver = data?.driver;
    if (driver == null || activeBookingId != widget.bookingId) return null;
    return OtherParticipant(
      name: driver.name,
      phone: driver.phone,
      profilePhoto: driver.profilePhoto,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: Column(
          children: [
            Obx(() => _ChatHeader(participant: _otherParticipant)),
            Expanded(
              child: Obx(
                () => _isLoading.value
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
                        separatorBuilder: (context, index) => 8.verticalSpace,
                        itemCount: _chatList.length,
                        reverse: true,
                        itemBuilder: (context, index) {
                          final data = _chatList[index];
                          return _MessageBubble(
                            message: data.message ?? "",
                            isMine: _isMine(data),
                          );
                        },
                      ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 10.h),
              child: Row(
                spacing: 7.w,
                children: [
                  for (final reply in _quickReplies)
                    _QuickReplyChip(
                      label: reply.tr,
                      onTap: () => _sendMessage(reply.tr),
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
              child: Row(
                spacing: 9.w,
                children: [
                  Expanded(
                    child: Obx(() {
                      final name = _otherParticipant?.name ?? "";
                      return _MessageField(
                        controller: _controller,
                        hint: name.isEmpty
                            ? AppString.typeAMessage.tr
                            : AppString.messageName.trParams({'name': name}),
                        onSubmitted: (_) => _sendTypedMessage(),
                      );
                    }),
                  ),
                  HeaderIconButton(
                    size: 48.w,
                    radius: 16.r,
                    color: AppColors.mainPrimaryColor,
                    glow: true,
                    onTap: _sendTypedMessage,
                    child: CustomImage(
                      image: IconAsset.sendOutline,
                      wt: 19.w,
                      ht: 19.w,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back button, driver photo + name, and the orange call button.
class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.participant});

  final OtherParticipant? participant;

  @override
  Widget build(BuildContext context) {
    final name = participant?.name ?? "";
    final phone = participant?.phone ?? "";
    return RideHeaderBar(
      children: [
        HeaderBackButton(onTap: Get.back),
        if (participant != null)
          NetworkImageWidget(
            image: participant?.profilePhoto ?? "",
            displayName: name,
            wt: 39.w,
            ht: 39.w,
            radius: 8.r,
          ),
        Expanded(
          child: CommonText(
            string: name.isEmpty ? AppString.chat.tr : name,
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.woodsmoke,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (phone.isNotEmpty)
          HeaderIconButton(
            color: AppColors.mainPrimaryColor,
            onTap: () => Utils().launchDialer(phone),
            child: CustomImage(
              image: IconAsset.phoneCall,
              wt: 17.w,
              ht: 17.w,
              color: AppColors.whiteColor,
            ),
          ),
      ],
    );
  }
}

/// Grey bubble on the left for the driver, primary bubble on the right for
/// the user. The corner nearest the sender is the small one.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isMine});

  final String message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final large = Radius.circular(16.r);
    final small = Radius.circular(5.r);
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: 288.w),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: isMine ? AppColors.mainPrimaryColor : AppColors.surfaceGrey,
          borderRadius: BorderRadius.only(
            topLeft: large,
            topRight: large,
            bottomLeft: isMine ? large : small,
            bottomRight: isMine ? small : large,
          ),
        ),
        child: CommonText(
          string: message,
          fontSize: 14.sp,
          fontWeight: FontWeight.w400,
          height: 20.3 / 14,
          softWrap: true,
          color: isMine ? AppColors.whiteColor : AppColors.woodsmoke,
        ),
      ),
    );
  }
}

class _QuickReplyChip extends StatelessWidget {
  const _QuickReplyChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.whiteColor,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.athensGray)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 34.h,
          padding: EdgeInsets.symmetric(horizontal: 13.w),
          alignment: Alignment.center,
          child: CommonText(
            string: label,
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w500,
            color: AppColors.woodsmoke,
          ),
        ),
      ),
    );
  }
}

class _MessageField extends StatelessWidget {
  const _MessageField({
    required this.controller,
    required this.hint,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      fontSize: 14.sp,
      fontWeight: FontWeight.w400,
      color: AppColors.woodsmoke,
    );
    return Container(
      height: 48.h,
      padding: EdgeInsets.symmetric(horizontal: 17.w),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: TextField(
        controller: controller,
        style: textStyle,
        cursorColor: AppColors.mainPrimaryColor,
        textInputAction: TextInputAction.send,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: onSubmitted,
        decoration: InputDecoration.collapsed(
          hintText: hint,
          hintStyle: textStyle.copyWith(color: AppColors.boulder),
        ),
      ),
    );
  }
}
