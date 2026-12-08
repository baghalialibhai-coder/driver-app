import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/features/home/common/repositories/home_service.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/core/notification/fcm_background_handler.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:e_taxi/features/auth/models/ride_type_list_model.dart' as rideType;
import 'package:e_taxi/features/home/common/models/new_ride_model.dart';
import 'package:e_taxi/features/home/common/models/ride_complete_model.dart' hide RideType;
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/features/home/common/widgets/icon_widget.dart';
import 'package:e_taxi/features/home/common/widgets/list_tile_widget.dart';
import 'package:e_taxi/features/home/common/widgets/origin_destination_widget.dart';

class HomeController extends GetxController with LoadingApiMixin, LoadingMixin {
  static const String _notificationTapKey = '__notification_tap__';
  Rx<BuildContext?> sheetContext = Rx<BuildContext?>(null);
  int _pendingRideSaveGeneration = 0;

  final Map<String, int> _rideExpireAtMs = {};
  final Map<String, int> _rideReceivedAtMs = {};
  final Map<String, int> _rideAcceptanceTimerSec = {};
  final RxMap<String, int> rideRemainingSec = <String, int>{}.obs;
  String? _presentedSheetBookingId;

  final Map<String, NewRideModel> _pendingRideModels = {};

  final List<String> _pendingRideOrderNewestFirst = [];

  final RxInt pendingRideUiEpoch = 0.obs;

  void close() {
    if (sheetContext.value != null && isRideAvailable.value == -1) {
      Navigator.of(sheetContext.value!).pop();
      sheetContext.value = null;
      _presentedSheetBookingId = null;
    }
    if (rideTimerSec.value <= 0) {
      clearPendingRideRequest();
      isRideAvailable.update((value) {
        value = -1;
      });
      update();
    }
  }

  String? _acceptRaceBookingId;

  bool get hasActiveOngoingRide => _hasActiveOngoingRide();

  bool _hasActiveOngoingRide() {
    final persistedActiveId = AppPreference.getString(
      AppPreference.activeBookingId,
    ).trim();
    if (persistedActiveId.isNotEmpty) return true;

    final raceId = _acceptRaceBookingId?.trim() ?? '';
    if (raceId.isNotEmpty) return true;

    return false;
  }

  void prepareForNextRide() {
    final phase = WidgetsBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isClosed) return;
        prepareForNextRide();
      });
      return;
    }

    _acceptRaceBookingId = null;
    final finishingId = activeBookingId();
    Constants.bookingId = '';
    Constants.transactionId.value = '';
    _pendingPaymentDonePopup = false;
    _paymentDoneDialogVisible = false;
    _stopPaymentRecoverTimer();
    rideDataModel.value = null;
    rideCompleteModel.value = null;
    rideStatus.value = RideStatus.accepted.code;
    isDrawPoliLine.value = false;
    if (isRideAvailable.value != -1) {
      isRideAvailable.value = -1;
    }
    AppPreference.removeKey(AppPreference.activeBookingId);
    AppPreference.removeKey(AppPreference.activeRideData);
    AppPreference.removeKey(AppPreference.driverRideTime);
    if (finishingId.isNotEmpty) {
      _clearPendingRideIfBooking(finishingId);
    }
    resetCancelChargePrefetch();

    ensureRideRequestPipelineReady();

    _promotePendingRideAfterTrip();
    Future.microtask(_promotePendingRideAfterTrip);
    Future.delayed(const Duration(milliseconds: 450), () {
      if (isClosed) return;
      _promotePendingRideAfterTrip();
    });
  }

  void ensureRideRequestPipelineReady() {
    FireBaseNotification.customerPaymentHandler = onCustomerPaymentNotification;
    FireBaseNotification.newRideRequestHandler = onNewRideRequestNotification;
    if (_notificationStream == null) {
      notificationRedirect();
    }
    if (_socketSubscription == null) {
      _listenToSocket();
    }
    if (!_socketService.isConnected) {
      _initializeSocket();
    }
    _socketService.ensureConnected();
  }

  void onNewRideRequestNotification(Map<String, dynamic> data) {
    try {
      final rideJson = extractRideJsonFromNotificationData(data);
      if (rideJson == null) {
        LogUtils.printAction(
          '[PENDING_RIDE] FCM handler — no ride JSON in payload keys='
          '${data.keys.toList()}',
        );
        return;
      }

      final model = normalizeRideModel(NewRideModel.fromJson(rideJson));
      final bookingId = resolveBookingId(model);
      if (bookingId.isEmpty) {
        LogUtils.printAction(
          '[PENDING_RIDE] FCM handler — empty bookingId, skip',
        );
        return;
      }
      if (shouldIgnoreStaleRideRequest(bookingId)) {
        LogUtils.printAction(
          '[PENDING_RIDE] skip FCM handler — settled id=$bookingId',
        );
        _clearPendingRideIfBooking(bookingId);
        return;
      }

      if (!isDriverEffectivelyOnline) {
        LogUtils.printAction(
          '[PENDING_RIDE] skip FCM handler — driver offline id=$bookingId',
        );
        return;
      }

      LogUtils.printAction(
        '[PENDING_RIDE] FCM handler → show sheet id=$bookingId '
        'route=${Get.currentRoute}',
      );
      showPendingRideRequest(model);
    } catch (e, st) {
      LogUtils.printError('[PENDING_RIDE] FCM handler failed: $e, $st');
    }
  }

  void _promotePendingRideAfterTrip() {
    if (_hasActiveOngoingRide()) return;
    if (_isOnPostTripSettlementRoute()) return;
    if (!isDriverEffectivelyOnline) return;

    if (isRideAvailable.value == 1 && _hasPresentablePendingRide()) return;

    if (_pendingRideOrderNewestFirst.isNotEmpty) {
      _syncPrimaryPendingRideFromQueue(forceSheetRemount: false);
      LogUtils.printAction(
        '[PENDING_RIDE] promoted queue after trip '
        'newest=${_pendingRideOrderNewestFirst.first}',
      );
      return;
    }

    final memId = resolveBookingId(rideDataTempModel);
    if (memId.isNotEmpty &&
        !shouldIgnoreStaleRideRequest(memId) &&
        remainingSecondsFor(memId) > 0) {
      _enqueuePendingRide(
        model: rideDataTempModel,
        bookingId: memId,
        receivedAtMs:
            _rideReceivedAtMs[memId] ?? DateTime.now().millisecondsSinceEpoch,
        forceNewest: true,
      );
      _syncPrimaryPendingRideFromQueue(forceSheetRemount: false);
      LogUtils.printAction(
        '[PENDING_RIDE] promoted in-memory after trip id=$memId',
      );
      return;
    }

    final restored = recoverPendingRideFromLocalImmediate();
    if (!restored) return;

    final restoredId = resolveBookingId(rideDataTempModel);
    if (shouldIgnoreStaleRideRequest(restoredId)) {
      _clearPendingRideIfBooking(restoredId);
      return;
    }
    LogUtils.printAction(
      '[PENDING_RIDE] restored after prepareForNextRide id=$restoredId',
    );
  }

  void onCustomerCancelledBooking({
    String? bookingId,
    bool navigateHome = true,
    bool showCancelDialog = true,
    String reason = 'customer_cancelled',
  }) {
    final id = (bookingId ?? activeBookingId()).trim();

    if (id.isEmpty) {
      LogUtils.printAction(
        '[RIDE] skip customer cancel — empty bookingId reason=$reason',
      );
      return;
    }
    if (_handledCustomerCancelIds.contains(id) ||
        AppPreference.isRidePostTrip(id) ||
        AppPreference.isRideRequestDismissed(id)) {
      LogUtils.printAction(
        '[RIDE] skip customer cancel — already handled id=$id reason=$reason',
      );
      return;
    }

    final hadAcceptedTrip =
        _hasActiveOngoingRide() ||
        AppPreference.getString(
          AppPreference.activeBookingId,
        ).trim().isNotEmpty ||
        resolveBookingId(rideDataModel.value).isNotEmpty ||
        id == (_acceptRaceBookingId?.trim() ?? '');

    _handledCustomerCancelIds.add(id);
    if (_handledCustomerCancelIds.length > 40) {
      _handledCustomerCancelIds.remove(_handledCustomerCancelIds.first);
    }

    LogUtils.printAction(
      '[RIDE] customer cancelled — clear active ride '
      'id=$id reason=$reason hadAccepted=$hadAcceptedTrip '
      'showDialog=$showCancelDialog',
    );

    dismissPendingRideRequest(bookingId: id);
    unawaited(AppPreference.markRidePostTrip(id));
    unawaited(AppPreference.markRideRequestDismissed(id));

    prepareForNextRide();

    if (navigateHome) {
      final route = Get.currentRoute;
      if (route == Routes.mapNavigationScreen ||
          route == Routes.otpVerifyScreen ||
          route == Routes.customerOtpVerify ||
          route == Routes.chatScreen) {
        Navigation.popUntilRoute(Routes.homeScreen);
      }
    }

    if (showCancelDialog && hadAcceptedTrip) {
      _showCustomerCancelSadDialog();
    }
  }

  final LinkedHashSet<String> _handledCustomerCancelIds =
      LinkedHashSet<String>();

  bool _customerCancelDialogScheduled = false;

  void _showCustomerCancelSadDialog() {
    if (_customerCancelDialogScheduled) return;
    if (Get.isDialogOpen == true) return;
    _customerCancelDialogScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (isClosed) {
          _customerCancelDialogScheduled = false;
          return;
        }
        if (Get.context == null) {
          _customerCancelDialogScheduled = false;
          return;
        }
        if (Get.isDialogOpen == true) {
          _customerCancelDialogScheduled = false;
          return;
        }

        AppDialog.commonDialog(
          barrierDismiss: false,
          childs: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 159.h,
                child: Stack(
                  children: [
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: CustomImage(
                        image: ImagesAsset.sadShadow,
                        ht: 60.h,
                        wt: 138.w,
                        fit: BoxFit.fitHeight,
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: CustomImage(
                        image: ImagesAsset.sadImage,
                        ht: 139.h,
                        wt: 139.w,
                        fit: BoxFit.fitHeight,
                      ),
                    ),
                  ],
                ),
              ),
              16.verticalSpace,
              CommonText(
                string: AppString.weAreSadYouHadToCancel.tr,
                fontWeight: FontWeight.w600,
                fontSize: 16.sp,
                textAlign: TextAlign.center,
              ),
              8.verticalSpace,
              CommonText(
                string: AppString.weWorkExtraToNextRideHappiest.tr,
                softWrap: true,
                fontWeight: FontWeight.w400,
                fontSize: 14.sp,
                textAlign: TextAlign.center,
                color: AppColors.textCaptionColor,
              ),
              16.verticalSpace,
              CustomButton(
                text: AppString.backToHome.tr,
                onTap: () {
                  Get.back();
                  _customerCancelDialogScheduled = false;
                  Navigation.popUntilRoute(Routes.homeScreen);
                },
              ),
            ],
          ),
        );
      });
    });
  }

  bool _isCustomerCancelSocketEvent(dynamic event) {
    return NotificationEventType.bookingCancelled.matches(event?.toString());
  }

  bool _isCustomerCancelNotification(Map<String, dynamic> value) {
    final type =
        '${value[NotificationPayloadKey.eventType.key] ?? value[NotificationPayloadKey.type.key] ?? value[NotificationPayloadKey.event.key] ?? ''}'
            .toLowerCase();
    if (_isCustomerCancelSocketEvent(type)) return true;
    if (type.contains('cancel') &&
        (type.contains('booking') ||
            type.contains('ride') ||
            type.contains('trip'))) {
      return true;
    }
    final status = value[ApiParams.status] ?? value[ApiParams.bookingStatus];
    return NotificationEventType.bookingCancelled.matches(status?.toString());
  }

  bool isBookingAlreadySettled(String? bookingId) {
    return AppPreference.isRideBookingSettled(bookingId);
  }

  bool shouldIgnoreStaleRideRequest(String? bookingId) {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return false;
    if (AppPreference.isRideRequestDismissed(id)) return true;
    if (AppPreference.isRidePostTrip(id)) return true;
    if (id == activeBookingId() &&
        (rideCompleteModel.value != null || _isOnPostTripSettlementRoute())) {
      return true;
    }
    return false;
  }

  void applyCustomerPaymentTransaction({
    String? transactionId,
    String? paymentMethod,
    bool showPaymentDonePopup = false,
  }) {
    final wasEmpty = Constants.transactionId.value.trim().isEmpty;
    final txn = transactionId?.trim() ?? '';
    if (txn.isNotEmpty) {
      Constants.transactionId.value = txn;
    }
    final method = paymentMethod?.trim() ?? '';
    if (method.isNotEmpty) {
      Constants.paymentMode.value = method;
    }
    if (Constants.transactionId.value.trim().isEmpty) return;

    _stopPaymentRecoverTimer();
    LogUtils.printAction(
      '[PAYMENT] transactionId set → Cash Collect unlocked '
      'txn=${Constants.transactionId.value}',
    );

    if (showPaymentDonePopup || (_pendingPaymentDonePopup && wasEmpty)) {
      _pendingPaymentDonePopup = false;
      _showCustomerPaymentDoneDialog(
        paymentMethod: Constants.paymentMode.value,
        transactionId: Constants.transactionId.value,
      );
    }
  }

  bool _paymentDoneDialogVisible = false;
  bool _pendingPaymentDonePopup = false;

  void _showCustomerPaymentDoneDialog({
    required String paymentMethod,
    required String transactionId,
  }) {
    if (_paymentDoneDialogVisible) return;
    if (Get.isDialogOpen == true) return;

    final route = Get.currentRoute;
    if (route == Routes.reviewScreen ||
        route == Routes.tripConfirmationScreen) {
      return;
    }

    final txn = transactionId.trim();
    final bookingId = activeBookingId();
    if ((txn.isNotEmpty && AppPreference.isTransactionConfirmed(txn)) ||
        isBookingAlreadySettled(bookingId)) {
      return;
    }

    final method = paymentMethod.trim().isNotEmpty
        ? paymentMethod.trim()
        : Constants.paymentMode.value;

    _paymentDoneDialogVisible = true;
    AppDialog.commonDialog(
      barrierDismiss: false,
      childs: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomImage(
            image: IconAsset.checkMarkDone,
            ht: 154.h,
            wt: 154.w,
            fit: BoxFit.cover,
          ),
          20.verticalSpace,
          CommonText(
            string: AppString.userPaymentAreDone.tr.replaceAll(
              '@method',
              method,
            ),
            softWrap: true,
          ),
          20.verticalSpace,
          CustomButton(
            text: AppString.done.tr,
            onTap: () {
              _paymentDoneDialogVisible = false;
              if (method == "cash") {
                driverConfirmCashPayment(
                  transactionId: Constants.transactionId.value,
                  status: "completed",
                );
              } else {
                Get.back();
                unawaited(_persistPaymentConfirmed(transactionId: txn));
                _markReviewPending();
                if (Get.currentRoute != Routes.reviewScreen) {
                  Navigation.pushNamed(Routes.reviewScreen);
                }
                Constants.transactionId.value = "";
              }
            },
          ),
        ],
      ),
    ).whenComplete(() {
      _paymentDoneDialogVisible = false;
    });
  }

  void onCustomerPaymentNotification(Map<String, dynamic> data) {
    final txn =
        (data[ApiParams.transactionId] ?? data[ApiParams.transactionIdCamel])
            ?.toString();
    final method = data[ApiParams.paymentMethod]?.toString();

    if ((txn ?? '').trim().isNotEmpty) {
      applyCustomerPaymentTransaction(
        transactionId: txn,
        paymentMethod: method,
        showPaymentDonePopup: true,
      );
      return;
    }

    _pendingPaymentDonePopup = true;
    if (method != null && method.trim().isNotEmpty) {
      Constants.paymentMode.value = method.trim();
    }
    unawaited(recoverCustomerPaymentFromProfile());
  }

  void _stopPaymentRecoverTimer() {
    _paymentRecoverTimer?.cancel();
    _paymentRecoverTimer = null;
    _paymentRecoverAttempts = 0;
  }

  Timer? _paymentRecoverTimer;
  int _paymentRecoverAttempts = 0;

  Future<void> recoverCustomerPaymentFromProfile() async {
    if (Constants.transactionId.value.trim().isNotEmpty) {
      _stopPaymentRecoverTimer();
      return;
    }
    await refreshPaymentTransactionFromProfile();
    if (Constants.transactionId.value.trim().isNotEmpty) {
      _stopPaymentRecoverTimer();
      return;
    }
    if (_paymentRecoverTimer?.isActive ?? false) return;

    _paymentRecoverAttempts = 0;
    _paymentRecoverTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _paymentRecoverAttempts++;
      if (Constants.transactionId.value.trim().isNotEmpty) {
        _stopPaymentRecoverTimer();
        return;
      }
      if (_paymentRecoverAttempts >= 15) {
        _stopPaymentRecoverTimer();
        return;
      }
      unawaited(refreshPaymentTransactionFromProfile());
    });
  }

  Future<void> refreshPaymentTransactionFromProfile() async {
    if (Constants.transactionId.value.trim().isNotEmpty) return;
    try {
      await accountController.getUserData(rideRedirect: false);
    } catch (e, st) {
      LogUtils.printError('[PAYMENT] profile txn refresh failed: $e, $st');
    }
  }

  bool _isOnPostTripSettlementRoute() {
    final route = Get.currentRoute;
    return route == Routes.cashCollectScreen ||
        route == Routes.reviewScreen ||
        route == Routes.tripConfirmationScreen;
  }

  bool _isOnHomeRoute() {
    final route = Get.currentRoute;
    return route == Routes.homeScreen || route.startsWith(Routes.homeScreen);
  }

  bool _isOnActiveTripRoute() {
    final route = Get.currentRoute;
    return route == Routes.mapNavigationScreen ||
        route == Routes.otpVerifyScreen ||
        route == Routes.customerOtpVerify;
  }

  void _ensureRideRequestVisibleOnCurrentScreen() {
    if (!_hasPresentablePendingRide()) return;
    if (_hasActiveOngoingRide()) return;
    if (_isOnPostTripSettlementRoute()) return;
    if (sheetContext.value != null || _presentedSheetBookingId != null) {
      return;
    }

    if (_isOnHomeRoute()) {
      if (isRideAvailable.value != 1) {
        isRideAvailable.value = 1;
        update();
      }
      return;
    }

    if (_isOnActiveTripRoute()) return;

    unawaited(presentRideRequestSheet(skipDelay: true));
  }

  void onNavigationRouteChanged() {
    if (isClosed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed) return;
      _ensureRideRequestVisibleOnCurrentScreen();
    });
  }

  void _releasePresentedSheetBookingId(String bookingId) {
    if (_presentedSheetBookingId == bookingId) {
      _presentedSheetBookingId = null;
    }
  }

  void _openReviewIfNeeded() {
    if (Get.currentRoute == Routes.reviewScreen ||
        Get.currentRoute == Routes.tripConfirmationScreen) {
      return;
    }
    final pending = AppPreference.getString(
      AppPreference.pendingReviewData,
    ).trim();
    if (pending.isEmpty) return;
    Navigation.pushNamed(Routes.reviewScreen);
  }

  Future<void> _persistPaymentConfirmed({String? transactionId}) async {
    final bookingId = activeBookingId().trim();
    await AppPreference.markPaymentConfirmed(
      bookingId: bookingId,
      transactionId: transactionId,
    );
  }

  Future<void> _persistActiveRide({
    required String bookingId,
    required int statusNo,
    NewRideModel? model,
  }) async {
    final id = bookingId.trim();
    if (id.isEmpty) return;

    _acceptRaceBookingId = id;
    try {
      await AppPreference.setString(AppPreference.activeBookingId, id);
      Constants.bookingId = id;

      final ride = model != null
          ? normalizeRideModel(model, fallbackBookingId: id)
          : rideDataModel.value;
      if (ride == null) return;

      rideDataModel.value = ride;
      await AppPreference.setString(
        AppPreference.activeRideData,
        jsonEncode({
          'bookingId': id,
          'statusNo': statusNo,
          'rideData': ride.toJson(),
          'savedAt': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } finally {
      if (_acceptRaceBookingId == id) {
        _acceptRaceBookingId = null;
      }
    }
  }

  Future<bool> restoreActiveRideFromLocal({bool openMap = true}) async {
    try {
      await AppPreference.reload();
      final activeId = AppPreference.getString(
        AppPreference.activeBookingId,
      ).trim();
      final raw = AppPreference.getString(AppPreference.activeRideData).trim();
      if (activeId.isEmpty || raw.isEmpty) return false;

      if (AppPreference.isRidePostTrip(activeId) ||
          AppPreference.isRideBookingSettled(activeId)) {
        LogUtils.printAction(
          '[RIDE_RESTORE] skip local restore — cancelled/settled '
          'bookingId=$activeId',
        );
        AppPreference.removeKey(AppPreference.activeBookingId);
        AppPreference.removeKey(AppPreference.activeRideData);
        return false;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return false;

      final map = Map<String, dynamic>.from(decoded);
      final rideJson = map['rideData'];
      if (rideJson is! Map) return false;

      final statusNo =
          int.tryParse('${map['statusNo'] ?? RideStatus.accepted.code}') ??
              RideStatus.accepted.code;
      final model = normalizeRideModel(
        NewRideModel.fromJson(Map<String, dynamic>.from(rideJson)),
        fallbackBookingId: activeId,
      );

      rideDataModel.value = model;
      Constants.bookingId = activeId;
      rideStatus.value =
          statusNo.clamp(RideStatus.accepted.code, RideStatus.started.code);
      isDrawPoliLine.value = false;
      clearPendingRideRequest(clearAllCountdowns: true);

      LogUtils.printAction(
        '[RIDE_RESTORE] local active ride restored '
        'bookingId=$activeId statusNo=$statusNo',
      );

      if (openMap) {
        ensureMapNavigationOpen(delay: const Duration(milliseconds: 150));
      }
      return true;
    } catch (e, st) {
      LogUtils.printError('[RIDE_RESTORE] local restore failed: $e, $st');
      return false;
    }
  }

  int remainingSecondsFor(String? bookingId) {
    final id = bookingId?.trim() ?? '';
    if (id.isNotEmpty && rideRemainingSec.containsKey(id)) {
      return rideRemainingSec[id] ?? 0;
    }
    return rideTimerSec.value;
  }

  void _removeRideCountdown(String bookingId) {
    if (bookingId.isEmpty) return;
    _rideExpireAtMs.remove(bookingId);
    _rideReceivedAtMs.remove(bookingId);
    _rideAcceptanceTimerSec.remove(bookingId);
    rideRemainingSec.remove(bookingId);
    if (_rideExpireAtMs.isEmpty) {
      timer?.cancel();
      timer = null;
    }
  }

  void _clearPendingRideQueue() {
    _pendingRideModels.clear();
    _pendingRideOrderNewestFirst.clear();
  }

  void _removeFromPendingRideQueue(String bookingId) {
    final id = bookingId.trim();
    if (id.isEmpty) return;
    _pendingRideModels.remove(id);
    _pendingRideOrderNewestFirst.remove(id);
  }

  void _enqueuePendingRide({
    required NewRideModel model,
    required String bookingId,
    required int receivedAtMs,
    bool forceNewest = true,
  }) {
    final id = bookingId.trim();
    if (id.isEmpty) return;

    _pendingRideModels[id] = model;
    _pendingRideOrderNewestFirst.remove(id);

    if (forceNewest) {
      _pendingRideOrderNewestFirst.insert(0, id);
      _rideReceivedAtMs[id] = receivedAtMs;
    } else {
      final insertAt = _pendingRideOrderNewestFirst.indexWhere((existingId) {
        final existingReceived = _rideReceivedAtMs[existingId] ?? 0;
        return receivedAtMs >= existingReceived;
      });
      if (insertAt < 0) {
        _pendingRideOrderNewestFirst.add(id);
      } else {
        _pendingRideOrderNewestFirst.insert(insertAt, id);
      }
      _rideReceivedAtMs.putIfAbsent(id, () => receivedAtMs);
    }
  }

  void _syncPrimaryPendingRideFromQueue({bool forceSheetRemount = true}) {
    _pendingRideOrderNewestFirst.removeWhere((id) {
      final remaining = remainingSecondsFor(id);
      if (remaining <= 0 && !_rideExpireAtMs.containsKey(id)) {
        _pendingRideModels.remove(id);
        return true;
      }
      if (!_pendingRideModels.containsKey(id)) return true;
      return false;
    });

    if (_pendingRideOrderNewestFirst.isEmpty) {
      _pendingRideSaveGeneration++;
      rideDataTempModel = NewRideModel();
      rideTimerSec.value = 0;
      AppPreference.removeKey(AppPreference.pendingRideRequestData);
      if (isRideAvailable.value != -1) {
        isRideAvailable.value = -1;
      }
      pendingRideUiEpoch.value++;
      update();
      return;
    }

    final newestId = _pendingRideOrderNewestFirst.first;
    final newestModel = _pendingRideModels[newestId];
    if (newestModel == null) {
      _pendingRideOrderNewestFirst.removeAt(0);
      _syncPrimaryPendingRideFromQueue(forceSheetRemount: forceSheetRemount);
      return;
    }

    rideDataTempModel = newestModel;
    _syncPrimaryRideTimerSec();

    final receivedAt =
        _rideReceivedAtMs[newestId] ?? DateTime.now().millisecondsSinceEpoch;
    final timerSec =
        _rideAcceptanceTimerSec[newestId] ??
        newestModel.acceptanceTimer ??
        remainingSecondsFor(newestId);
    unawaited(
      _savePendingRideRequest(
        newestModel,
        receivedAtMs: receivedAt,
        timerSeconds: timerSec > 0 ? timerSec : 10,
      ),
    );

    if (forceSheetRemount && isRideAvailable.value == 1) {
      isRideAvailable.value = -1;
    }
    isRideAvailable.value = 1;
    pendingRideUiEpoch.value++;
    update();

    _ensureRideRequestVisibleOnCurrentScreen();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed) return;
      if (resolveBookingId(rideDataTempModel) != newestId) return;
      _ensureRideRequestVisibleOnCurrentScreen();
      pendingRideUiEpoch.refresh();
      update();
    });
  }

  void _clearAllRideCountdowns() {
    _rideExpireAtMs.clear();
    _rideReceivedAtMs.clear();
    _rideAcceptanceTimerSec.clear();
    rideRemainingSec.clear();
    _clearPendingRideQueue();
    timer?.cancel();
    timer = null;
  }

  void _syncPrimaryRideTimerSec() {
    final primaryId = resolveBookingId(rideDataTempModel);
    if (primaryId.isNotEmpty && rideRemainingSec.containsKey(primaryId)) {
      rideTimerSec.value = rideRemainingSec[primaryId] ?? 0;
    } else if (primaryId.isEmpty) {
      rideTimerSec.value = 0;
    }
  }

  void _handleRideCountdownExpired(String bookingId) {
    unawaited(AppPreference.markRideRequestDismissed(bookingId));
    _pendingRideSaveGeneration++;
    _removeRideCountdown(bookingId);
    _removeFromPendingRideQueue(bookingId);

    if (_presentedSheetBookingId == bookingId) {
      final sheetCtx = sheetContext.value;
      _presentedSheetBookingId = null;
      sheetContext.value = null;
      if (sheetCtx != null) {
        try {
          if (sheetCtx.mounted) {
            Navigator.of(sheetCtx).pop();
          }
        } catch (_) {}
      }
    }

    _syncPrimaryPendingRideFromQueue();
  }

  void _tickRideCountdowns() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expired = <String>[];

    for (final entry in _rideExpireAtMs.entries) {
      final remaining = ((entry.value - now) / 1000).ceil();
      if (remaining <= 0) {
        rideRemainingSec[entry.key] = 0;
        expired.add(entry.key);
      } else {
        rideRemainingSec[entry.key] = remaining;
      }
    }
    rideRemainingSec.refresh();

    _syncPrimaryRideTimerSec();

    for (final id in expired) {
      _handleRideCountdownExpired(id);
    }

    if (_rideExpireAtMs.isEmpty) {
      timer?.cancel();
      timer = null;
    }
  }

  void _ensureCountdownTicker() {
    if (timer?.isActive ?? false) return;
    timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tickRideCountdowns(),
    );
  }

  void _registerRideCountdown({
    required String bookingId,
    required int acceptanceTimerSec,
    required int receivedAtMs,
  }) {
    if (bookingId.isEmpty || acceptanceTimerSec <= 0) return;

    if (!_rideExpireAtMs.containsKey(bookingId)) {
      _rideReceivedAtMs[bookingId] = receivedAtMs;
      _rideAcceptanceTimerSec[bookingId] = acceptanceTimerSec;
      _rideExpireAtMs[bookingId] = receivedAtMs + (acceptanceTimerSec * 1000);
    }

    _ensureCountdownTicker();
    _tickRideCountdowns();
  }

  void _resetPendingRideMemory() {
    final primaryId = resolveBookingId(rideDataTempModel);
    if (primaryId.isNotEmpty) {
      _removeRideCountdown(primaryId);
      _removeFromPendingRideQueue(primaryId);
    }
    rideTimerSec.value = 0;
    rideDataTempModel = NewRideModel();
  }

  void clearPendingRideRequest({bool clearAllCountdowns = false}) {
    _pendingRideSaveGeneration++;
    if (clearAllCountdowns) {
      _clearAllRideCountdowns();
      rideTimerSec.value = 0;
      rideDataTempModel = NewRideModel();
    } else {
      _resetPendingRideMemory();
      if (_pendingRideOrderNewestFirst.isNotEmpty) {
        _syncPrimaryPendingRideFromQueue();
        return;
      }
    }
    AppPreference.removeKey(AppPreference.pendingRideRequestData);
    if (isRideAvailable.value != -1) {
      isRideAvailable.value = -1;
    }
    pendingRideUiEpoch.value++;
  }

  static String resolveBookingId(NewRideModel? model, {String? fallback}) {
    final root = model?.bookingId?.toString().trim() ?? '';
    if (root.isNotEmpty) return root;

    final nested = model?.booking?.id?.toString().trim() ?? '';
    if (nested.isNotEmpty) return nested;

    return fallback?.toString().trim() ?? '';
  }

  NewRideModel normalizeRideModel(
    NewRideModel model, {
    String? fallbackBookingId,
  }) {
    final id = resolveBookingId(model, fallback: fallbackBookingId);
    if (id.isEmpty) return model;

    var normalized = model.bookingId?.toString() == id
        ? model
        : model.copyWith(bookingId: id);

    final booking = normalized.booking;
    if (booking != null && (booking.id?.trim().isEmpty ?? true)) {
      normalized = normalized.copyWith(booking: booking.copyWith(id: id));
    }

    return normalized;
  }

  Future<void> _savePendingRideRequest(
    NewRideModel model, {
    required int receivedAtMs,
    required int timerSeconds,
  }) async {
    if (_hasActiveOngoingRide()) return;
    if (!isDriverEffectivelyOnline) return;

    final saveGeneration = _pendingRideSaveGeneration;
    final normalized = normalizeRideModel(model);
    final bookingId = resolveBookingId(normalized);
    if (bookingId.isEmpty) return;

    if (shouldIgnoreStaleRideRequest(bookingId)) {
      AppPreference.removeKey(AppPreference.pendingRideRequestData);
      return;
    }

    final activeId = activeBookingId();
    if (activeId.isNotEmpty && activeId == bookingId) return;

    final persistedActiveId = AppPreference.getString(
      AppPreference.activeBookingId,
    ).trim();
    if (persistedActiveId.isNotEmpty && persistedActiveId == bookingId) return;

    await AppPreference.setString(
      AppPreference.pendingRideRequestData,
      jsonEncode({
        'rideData': normalized.toJson(),
        'receivedAt': receivedAtMs,
        'acceptanceTimer': timerSeconds,
        'bookingId': bookingId,
      }),
    );

    if (saveGeneration != _pendingRideSaveGeneration) {
      AppPreference.removeKey(AppPreference.pendingRideRequestData);
    }
  }

  bool get isDriverEffectivelyOnline =>
      isOnline.value ||
      (accountController.userModel.value?.isOnline ?? '0') == '1' ||
      AppPreference.getBoolean(AppPreference.driverIsOnline);

  void showPendingRideRequest(NewRideModel model, {int? remainingSeconds}) {
    final normalized = normalizeRideModel(model);
    final bookingId = resolveBookingId(normalized);

    if (!isDriverEffectivelyOnline) {
      LogUtils.printAction(
        '[PENDING_RIDE] skip show — driver offline id=$bookingId',
      );
      return;
    }

    if (shouldIgnoreStaleRideRequest(bookingId)) {
      LogUtils.printAction(
        '[PENDING_RIDE] skip show — post-trip/settled id=$bookingId',
      );
      _clearPendingRideIfBooking(bookingId);
      return;
    }

    if (_hasActiveOngoingRide()) {
      final activeId = AppPreference.getString(
        AppPreference.activeBookingId,
      ).trim();
      LogUtils.printAction(
        '[PENDING_RIDE] defer show — ongoing active=$activeId '
        'incoming=$bookingId',
      );
      if (bookingId.isNotEmpty && bookingId != activeId) {
        final timerSeconds =
            remainingSeconds ?? normalized.acceptanceTimer ?? 10;
        if (timerSeconds > 0) {
          final receivedAt = DateTime.now().millisecondsSinceEpoch;
          _enqueuePendingRide(
            model: normalized,
            bookingId: bookingId,
            receivedAtMs: receivedAt,
            forceNewest: true,
          );
          getRideTimer(
            timerSeconds,
            bookingId: bookingId,
            receivedAtMs: receivedAt,
            acceptanceTimerSec: timerSeconds,
          );
          unawaited(
            _savePendingRideRequest(
              normalized,
              receivedAtMs: receivedAt,
              timerSeconds: timerSeconds,
            ),
          );
        }
      }
      return;
    }

    final timerSeconds = remainingSeconds ?? normalized.acceptanceTimer ?? 10;
    if (timerSeconds <= 0 || bookingId.isEmpty) {
      dismissPendingRideRequest(bookingId: bookingId);
      return;
    }

    final alreadyTiming = _rideExpireAtMs.containsKey(bookingId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final receivedAt = alreadyTiming
        ? (_rideReceivedAtMs[bookingId] ?? nowMs)
        : nowMs;
    final acceptanceSec = alreadyTiming
        ? (_rideAcceptanceTimerSec[bookingId] ?? timerSeconds)
        : timerSeconds;

    final currentPrimaryId = resolveBookingId(rideDataTempModel);
    final currentPrimaryReceived = currentPrimaryId.isNotEmpty
        ? (_rideReceivedAtMs[currentPrimaryId] ?? 0)
        : 0;
    final incomingIsNewest =
        !alreadyTiming ||
        currentPrimaryId.isEmpty ||
        bookingId == currentPrimaryId ||
        receivedAt >= currentPrimaryReceived;

    _enqueuePendingRide(
      model: normalized,
      bookingId: bookingId,
      receivedAtMs: receivedAt,
      forceNewest: incomingIsNewest,
    );

    getRideTimer(
      acceptanceSec,
      bookingId: bookingId,
      receivedAtMs: receivedAt,
      acceptanceTimerSec: acceptanceSec,
    );

    if (_isOnPostTripSettlementRoute()) {
      unawaited(
        _savePendingRideRequest(
          _pendingRideModels[_pendingRideOrderNewestFirst.first] ?? normalized,
          receivedAtMs:
              _rideReceivedAtMs[_pendingRideOrderNewestFirst.first] ??
              receivedAt,
          timerSeconds: acceptanceSec,
        ),
      );
      LogUtils.printAction(
        '[PENDING_RIDE] queued during settlement — show on Home '
        'id=$bookingId newest=${_pendingRideOrderNewestFirst.first}',
      );
      return;
    }

    LogUtils.printAction(
      '[PENDING_RIDE] queue size=${_pendingRideOrderNewestFirst.length} '
      'newest=${_pendingRideOrderNewestFirst.first} incoming=$bookingId',
    );
    _syncPrimaryPendingRideFromQueue(forceSheetRemount: true);
  }

  void _clearPendingRideIfBooking(String bookingId) {
    final id = bookingId.trim();
    if (id.isEmpty) return;

    _removeRideCountdown(id);
    _removeFromPendingRideQueue(id);
    _syncPrimaryPendingRideFromQueue();
  }

  void dismissPendingRideRequest({String? bookingId}) {
    final primaryId = resolveBookingId(rideDataTempModel);
    final id = (bookingId ?? primaryId).trim();

    _pendingRideSaveGeneration++;

    if (id.isNotEmpty) {
      unawaited(AppPreference.markRideRequestDismissed(id));
      _removeRideCountdown(id);
      _removeFromPendingRideQueue(id);
    }

    if (_presentedSheetBookingId != null &&
        (bookingId == null || _presentedSheetBookingId == id)) {
      _closePresentedRideSheet();
    }

    _syncPrimaryPendingRideFromQueue();
  }

  Future<bool> restorePendingRideRequestFromLocal({
    bool reloadPrefs = false,
  }) async {
    if (reloadPrefs) {
      await AppPreference.reload();
    }
    return restorePendingRideRequestFromLocalSync();
  }

  bool restorePendingRideRequestFromLocalSync() {
    if (_hasActiveOngoingRide()) {
      return false;
    }

    if (!isDriverEffectivelyOnline) {
      LogUtils.printAction(
        '[PENDING_RIDE] skip local restore — driver offline',
      );
      return false;
    }

    final raw = AppPreference.getString(AppPreference.pendingRideRequestData);
    if (raw.isEmpty) return false;

    try {
      final stored = jsonDecode(raw) as Map<String, dynamic>;
      final rideJson = stored['rideData'];
      if (rideJson is! Map) {
        clearPendingRideRequest();
        return false;
      }

      final storedBookingId = stored['bookingId']?.toString().trim() ?? '';

      final model = normalizeRideModel(
        NewRideModel.fromJson(Map<String, dynamic>.from(rideJson)),
        fallbackBookingId: storedBookingId,
      );
      final restoredBookingId = resolveBookingId(
        model,
        fallback: storedBookingId,
      );
      if (shouldIgnoreStaleRideRequest(restoredBookingId)) {
        LogUtils.printAction(
          '[PENDING_RIDE] skip local restore — settled id=$restoredBookingId',
        );
        clearPendingRideRequest();
        return false;
      }
      final activeId = activeBookingId();
      final persistedActiveId = AppPreference.getString(
        AppPreference.activeBookingId,
      ).trim();
      if ((activeId.isNotEmpty && activeId == restoredBookingId) ||
          (persistedActiveId.isNotEmpty &&
              persistedActiveId == restoredBookingId)) {
        clearPendingRideRequest();
        return false;
      }
      final receivedAt = stored['receivedAt'] as int? ?? 0;
      final timerSeconds =
          stored['acceptanceTimer'] as int? ?? model.acceptanceTimer ?? 10;
      final elapsed =
          ((DateTime.now().millisecondsSinceEpoch - receivedAt) / 1000).floor();
      final remaining = timerSeconds - elapsed;

      if (remaining <= 0) {
        clearPendingRideRequest(clearAllCountdowns: true);
        return false;
      }

      final receivedAtMs = receivedAt > 0
          ? receivedAt
          : DateTime.now().millisecondsSinceEpoch;
      _enqueuePendingRide(
        model: model,
        bookingId: restoredBookingId,
        receivedAtMs: receivedAtMs,
        forceNewest: true,
      );
      getRideTimer(
        remaining,
        bookingId: restoredBookingId,
        receivedAtMs: receivedAtMs,
        acceptanceTimerSec: timerSeconds,
      );
      _syncPrimaryPendingRideFromQueue(forceSheetRemount: false);
      return true;
    } catch (e, st) {
      LogUtils.printError("PENDING_RIDE_RESTORE → local parse failed: $e, $st");
      clearPendingRideRequest();
      return false;
    }
  }

  bool recoverPendingRideFromLocalImmediate() {
    if (sheetContext.value != null || _presentedSheetBookingId != null) {
      return true;
    }

    if (_hasActiveOngoingRide()) {
      return false;
    }

    if (isRideAvailable.value == 1 && _hasPresentablePendingRide()) {
      return true;
    }

    return restorePendingRideRequestFromLocalSync();
  }

  void _closePresentedRideSheet() {
    final sheetCtx = sheetContext.value;
    sheetContext.value = null;
    _presentedSheetBookingId = null;
    if (sheetCtx != null) {
      try {
        if (sheetCtx.mounted) {
          Navigator.of(sheetCtx).pop();
        }
      } catch (_) {}
    }
  }

  bool _hasPresentablePendingRide({int? remainingSeconds}) {
    final bookingId = resolveBookingId(rideDataTempModel);
    if (bookingId.isEmpty) return false;
    if (remainingSeconds != null) return remainingSeconds > 0;
    return remainingSecondsFor(bookingId) > 0;
  }

  Future<BuildContext?> _waitForNavigationContext({
    int maxAttempts = 15,
  }) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final context = Get.context;
      if (context != null && context.mounted) return context;
      await Future.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }

  Future<void> presentRideRequestSheet({
    int? remainingSeconds,
    bool isNotificationTap = true,
    bool skipDelay = false,
  }) async {
    if (sheetContext.value != null) return;
    if (_presentedSheetBookingId != null) return;
    if (!_hasPresentablePendingRide(remainingSeconds: remainingSeconds)) {
      return;
    }

    final bookingId = resolveBookingId(rideDataTempModel);
    final remaining = remainingSeconds ?? remainingSecondsFor(bookingId);
    if (remaining <= 0) return;

    final onHome = _isOnHomeRoute();
    if (!onHome) {
      if (_presentedSheetBookingId != null &&
          _presentedSheetBookingId != bookingId) {
        return;
      }
      _presentedSheetBookingId ??= bookingId;
    }

    final context = await _waitForNavigationContext(
      maxAttempts: skipDelay ? 30 : 15,
    );
    if (context == null) {
      _releasePresentedSheetBookingId(bookingId);
      _restoreInlinePendingIfNeeded(bookingId);
      return;
    }
    if (sheetContext.value != null ||
        (_presentedSheetBookingId != null &&
            _presentedSheetBookingId != bookingId)) {
      return;
    }

    if (onHome) {
      if (isRideAvailable.value != 1) {
        isRideAvailable.value = 1;
        update();
      }
      return;
    }

    isRideAvailable.value = -1;
    update();

    var sheetShown = false;
    if (!skipDelay) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (sheetContext.value != null ||
          (_presentedSheetBookingId != null &&
              _presentedSheetBookingId != bookingId)) {
        return;
      }
    }

    final sheetHostContext = await _waitForNavigationContext(
      maxAttempts: skipDelay ? 20 : 15,
    );
    if (sheetHostContext == null) {
      _releasePresentedSheetBookingId(bookingId);
      _restoreInlinePendingIfNeeded(bookingId);
      return;
    }
    if (sheetContext.value != null ||
        (_presentedSheetBookingId != null &&
            _presentedSheetBookingId != bookingId)) {
      return;
    }

    final data = rideDataTempModel;
    final sheetBookingId = resolveBookingId(data);
    if (sheetBookingId.isEmpty) {
      _releasePresentedSheetBookingId(bookingId);
      _restoreInlinePendingIfNeeded(bookingId);
      return;
    }

    _presentedSheetBookingId = sheetBookingId;

    getRideTimer(
      remaining,
      bookingId: sheetBookingId,
      receivedAtMs: _rideReceivedAtMs[sheetBookingId],
      acceptanceTimerSec: _rideAcceptanceTimerSec[sheetBookingId] ?? remaining,
    );

    try {
      await showModalBottomSheet(
        context: sheetHostContext,
        isDismissible: false,
        isScrollControlled: true,
        backgroundColor: AppColors.transparent,
        builder: (sheetContext) {
          this.sheetContext.value = sheetContext;
          _presentedSheetBookingId = sheetBookingId;
          sheetShown = true;
          return SafeArea(
            child: PopScope(
              canPop: false,
              child: Padding(
                padding: EdgeInsetsGeometry.only(
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: _buildRideRequestSheetContent(
                  data,
                  isNotificationTap: isNotificationTap,
                ),
              ),
            ),
          );
        },
      );
    } catch (e, st) {
      LogUtils.printError('PRESENT_RIDE_SHEET → failed to show sheet: $e, $st');
    } finally {
      sheetContext.value = null;
      if (_presentedSheetBookingId == sheetBookingId) {
        _presentedSheetBookingId = null;
      }
      if (!sheetShown) {
        _restoreInlinePendingIfNeeded(sheetBookingId);
      }
    }
  }

  void _restoreInlinePendingIfNeeded(String? bookingId) {
    final id = (bookingId ?? resolveBookingId(rideDataTempModel)).trim();
    if (id.isEmpty) return;
    if (_hasActiveOngoingRide()) return;
    if (shouldIgnoreStaleRideRequest(id)) return;
    if (remainingSecondsFor(id) <= 0) return;
    if (resolveBookingId(rideDataTempModel) != id) return;
    _ensureRideRequestVisibleOnCurrentScreen();
  }

  Widget _buildRideRequestSheetContent(
    NewRideModel data, {
    required bool isNotificationTap,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
            color: AppColors.whiteGrey,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CommonText(
                      string: AppString.rideRequest.tr,
                      fontWeight: FontWeight.w500,
                      fontSize: 16.sp,
                    ),
                    IconWidgets(
                      onTap: () {
                        dismissPendingRideRequest(
                          bookingId: resolveBookingId(data),
                        );
                      },
                      icon: IconAsset.close,
                      ht: 40.w,
                      bgColor: AppColors.whiteGrey,
                    ),
                  ],
                ),
                const Divider(),
                16.verticalSpace,
                ListTileWidget(
                  title: data.customer?.customerName ?? "",
                  image: data.customerProfilePhoto ?? "",
                  trailing: Utils.formatCurrency(data.booking?.estimatedFare),
                  bodyWidget: Row(
                    children: [
                      Icon(
                        Icons.star,
                        color: AppColors.mainPrimaryColor,
                        size: 15,
                      ),
                      CommonText(
                        string: "${data.customer?.customerRating ?? "0"}",
                      ),
                      CommonText(
                        string:
                            "  ${data.customer?.distanceToCustomer ?? "0"} KM (${data.customer?.etaToCustomer ?? ""})",
                        color: AppColors.bodyText,
                      ),
                    ],
                  ),
                ),
                24.verticalSpace,
                OriginDestinationTimeWidget(
                  otitle:
                      "${Utils().getString(data.pickup?.address ?? "").first}",
                  osubtitle:
                      "${Utils().getString(data.pickup?.address ?? "").last}",
                  dtitle:
                      "${Utils().getString(data.dropoff?.address ?? "").first}",
                  dsubtitle:
                      "${Utils().getString(data.dropoff?.address ?? "").last}",
                  child: Row(
                    children: [
                      CommonText(
                        string: "${data.tripDetails?.distance ?? "0"} Km",
                      ),
                      Container(
                        height: 12.sp,
                        width: 1,
                        color: AppColors.titleTextColor,
                        margin: EdgeInsets.symmetric(horizontal: 3.w),
                      ),
                      CommonText(
                        string: "${data.tripDetails?.duration ?? "0"} Min",
                      ),
                    ],
                  ),
                ),
                CustomButton(
                  text: AppString.acceptTrip.tr,
                  onTap: () async {
                    final normalized = normalizeRideModel(data);
                    await updateBookingRideStatus(
                      bookingId: resolveBookingId(normalized),
                      statusNo: RideStatus.accepted.code,
                      dropLatLng: LatLng(
                        double.parse(normalized.dropoff?.latitude ?? "0"),
                        double.parse(normalized.dropoff?.longitude ?? "0"),
                      ),
                      dropAddress: normalized.dropoff?.address ?? "",
                      isNotificationTap: isNotificationTap,
                      rideModel: normalized,
                    );
                  },
                ).paddingSymmetric(vertical: 24.h),
              ],
            ),
          ),
        ),
        Positioned(
          top: -65.h,
          left: 0,
          right: -5.w,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              44.horizontalSpace,
              GestureDetector(
                onTap: () {},
                child: Container(
                  height: 84.h,
                  width: 84.h,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.mainPrimaryColor,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CustomImage(image: IconAsset.timer),
                      Obx(
                        () => CommonText(
                          string: remainingSecondsFor(
                            resolveBookingId(data),
                          ).toString(),
                          fontWeight: FontWeight.w600,
                          fontSize: 16.sp,
                        ),
                      ),
                      CommonText(
                        string: AppString.sec.tr,
                        fontWeight: FontWeight.w600,
                        fontSize: 16.sp,
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 44.h, width: 44.h),
            ],
          ).paddingSymmetric(horizontal: 16.w),
        ),
      ],
    );
  }

  Future<void> recoverPendingRideOnAppOpen() async {
    if (sheetContext.value != null || _presentedSheetBookingId != null) {
      return;
    }

    await AppPreference.reload();

    if (_hasActiveOngoingRide()) {
      return;
    }

    if (!isDriverEffectivelyOnline) return;

    final hadInMemoryPending =
        isRideAvailable.value == 1 && _hasPresentablePendingRide();
    final restoredLocally = await restorePendingRideRequestFromLocal(
      reloadPrefs: false,
    );

    if ((hadInMemoryPending || restoredLocally) &&
        _hasPresentablePendingRide()) {
      _ensureRideRequestVisibleOnCurrentScreen();
      return;
    }

    try {
      await accountController.getUserData(rideRedirect: true);
    } catch (e, st) {
      LogUtils.printError(
        "PENDING_REQUEST_RECOVERY → profile check failed: $e, $st",
      );
    }

    if (sheetContext.value != null || _presentedSheetBookingId != null) {
      return;
    }

    if (_hasActiveOngoingRide()) {
      return;
    }

    if (_hasPresentablePendingRide()) {
      _ensureRideRequestVisibleOnCurrentScreen();
      return;
    }

    if (await restorePendingRideRequestFromLocal(reloadPrefs: true) &&
        _hasPresentablePendingRide()) {
      _ensureRideRequestVisibleOnCurrentScreen();
    }
  }

  StreamSubscription<Map<String, dynamic>>? _notificationStream;

  Future<void> notificationRedirect() async {
    FireBaseNotification().notificationPermission();
    if (_notificationStream != null) return;

    _notificationStream = FireBaseNotification.selectNotificationSubject.listen((
      value,
    ) async {
      try {
        log("Notification::::::${value}");
        final isNotificationTap = value[_notificationTapKey] == true;

        if (_isCustomerCancelNotification(value)) {
          var cancelledId =
              (value[ApiParams.bookingId] ??
                      value[ApiParams.bookingIdCamel] ??
                      value[ApiParams.id] ??
                      '')
                  .toString()
                  .trim();
          if (cancelledId.isEmpty) {
            cancelledId = activeBookingId();
            if (cancelledId.isEmpty) {
              cancelledId = AppPreference.getString(
                AppPreference.activeBookingId,
              ).trim();
            }
            if (cancelledId.isEmpty) {
              cancelledId = resolveBookingId(rideDataModel.value);
            }
          }
          onCustomerCancelledBooking(
            bookingId: cancelledId.isNotEmpty ? cancelledId : null,
            navigateHome: true,
            showCancelDialog: true,
            reason: 'fcm/notification cancel',
          );
          return;
        }

        if (isChatNotificationPayload(value)) {
          if (isNotificationTap) {
            _openChatFromNotification(value);
          }
          return;
        }

        if (NotificationEventType.newRideRequest.matchesAny([
              value[NotificationPayloadKey.eventType.key]?.toString(),
              value[NotificationPayloadKey.type.key]?.toString(),
            ]) ||
            isNewRideRequestPayload(value)) {
          final rideJson = extractRideJsonFromNotificationData(value);
          if (rideJson == null) {
            LogUtils.printAction(
              '[PENDING_RIDE] notification — no ride JSON keys='
              '${value.keys.toList()}',
            );
            return;
          }

          final model = normalizeRideModel(NewRideModel.fromJson(rideJson));
          final bookingId = resolveBookingId(model);

          if (shouldIgnoreStaleRideRequest(bookingId)) {
            LogUtils.printAction(
              '[PENDING_RIDE] skip notification — settled id=$bookingId',
            );
            _clearPendingRideIfBooking(bookingId);
            return;
          }

          if (!isDriverEffectivelyOnline) {
            LogUtils.printAction(
              '[PENDING_RIDE] skip notification — driver offline id=$bookingId',
            );
            return;
          }

          log("NOTIFICATION TAP:::${model.customer?.toJson()}");
          showPendingRideRequest(model);
        } else if (NotificationEventType.paymentCompleted.matchesAny([
          value[NotificationPayloadKey.type.key]?.toString(),
          value[NotificationPayloadKey.eventType.key]?.toString(),
          value[NotificationPayloadKey.event.key]?.toString(),
        ])) {
          onCustomerPaymentNotification(value);
        } else if (isNotificationTap && isDocumentNotificationPayload(value)) {
          _openDocumentsFromNotification();
        } else if (isNotificationTap &&
            NotificationEventType.subscriptionExpiryReminder.matchesAny([
              value[NotificationPayloadKey.type.key]?.toString(),
              value[NotificationPayloadKey.eventType.key]?.toString(),
            ])) {
          if (Get.currentRoute != Routes.subscriptionScreen) {
            Navigation.pushNamed(Routes.subscriptionScreen);
          }
        } else if (isNotificationTap) {
          if (Get.currentRoute != Routes.notificationScreen) {
            Navigation.pushNamed(Routes.notificationScreen);
          }
        } else {
          log(">>>>>>notification Else : ");
        }
      } catch (e, st) {
        LogUtils.printError(">>>>>>notification Error ::$e, $st>");
      }
    });
  }

  void onResumed() {
    close();
  }

  void _openChatFromNotification(Map<String, dynamic> data) {
    var bookingId = extractChatBookingId(data) ?? '';
    if (bookingId.isEmpty) {
      bookingId = activeBookingId().trim();
    }
    if (bookingId.isEmpty) {
      bookingId = AppPreference.getString(AppPreference.activeBookingId).trim();
    }
    if (bookingId.isEmpty) {
      bookingId = resolveBookingId(rideDataModel.value);
    }
    if (bookingId.isEmpty) {
      LogUtils.printAction(
        '[CHAT] notification tap — missing bookingId keys=${data.keys.toList()}',
      );
      return;
    }

    LogUtils.printAction(
      '[CHAT] notification tap → ChatScreen bookingId=$bookingId '
      'route=${Get.currentRoute}',
    );

    void open() {
      if (isClosed) return;
      final onChat =
          Get.currentRoute == Routes.chatScreen ||
          Get.currentRoute.startsWith(Routes.chatScreen);
      final currentBooking = Get.parameters['bookingId']?.toString() ?? '';

      if (onChat && currentBooking == bookingId) return;

      if (onChat) {
        Navigation.popAndPushNamed(
          Routes.chatScreen,
          params: {'bookingId': bookingId},
        );
      } else {
        Navigation.pushNamed(
          Routes.chatScreen,
          params: {'bookingId': bookingId},
        );
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 300), open);
    });
  }

  void _openDocumentsFromNotification() {
    LogUtils.printAction(
      '[DOCUMENT] notification tap → DocumentProfileScreen '
      'route=${Get.currentRoute}',
    );

    void open() {
      if (isClosed) return;
      final onDocuments =
          Get.currentRoute == Routes.documentProfileScreen ||
          Get.currentRoute.startsWith(Routes.documentProfileScreen);
      if (onDocuments) return;
      Navigation.pushNamed(Routes.documentProfileScreen);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 300), open);
    });
  }

  RxInt isRideAvailable = (-1).obs;

  RxInt rideTimerSec = 0.obs;
  Timer? timer;
  final SocketChannelService _socketService = SocketChannelService();
  final RxBool _isUpdatingBookingStatus = false.obs;
  Timer? _pendingRequestRecoveryDebounce;

  void getRideTimer(
    int time, {
    bool closeBottomSheet = false,
    String? bookingId,
    int? receivedAtMs,
    int? acceptanceTimerSec,
  }) {
    final id = (bookingId ?? resolveBookingId(rideDataTempModel)).trim();
    if (id.isEmpty) {
      rideTimerSec.value = time;
      return;
    }

    if (_rideExpireAtMs.containsKey(id)) {
      _ensureCountdownTicker();
      _tickRideCountdowns();
      return;
    }

    final acceptance = acceptanceTimerSec ?? time;
    final received =
        receivedAtMs ??
        DateTime.now().millisecondsSinceEpoch -
            ((acceptance - time).clamp(0, acceptance) * 1000);
    _registerRideCountdown(
      bookingId: id,
      acceptanceTimerSec: acceptance,
      receivedAtMs: received,
    );
  }

  @override
  void onInit() {
    super.onInit();
    debugPrint("HOME INIT ");

    isOnline.value =
        AppPreference.getBoolean(AppPreference.driverIsOnline) ||
        (accountController.userModel.value?.isOnline ?? "0") == "1";
    ensureRideRequestPipelineReady();
    getRideTypeList();
    _listenToConnection();
    unawaited(_bootstrapSocket());
  }

  Future<void> _bootstrapSocket() async {
    final settings = SettingsController.to;

    if (settings.settingsModel.value == null) {
      await settings.fetchAndApply();
    }

    _initializeSocket();
  }

  final RxBool isConnected = false.obs;

  @override
  void onClose() {
    _stopPaymentRecoverTimer();
    if (FireBaseNotification.customerPaymentHandler ==
        onCustomerPaymentNotification) {
      FireBaseNotification.customerPaymentHandler = null;
    }
    if (FireBaseNotification.newRideRequestHandler ==
        onNewRideRequestNotification) {
      FireBaseNotification.newRideRequestHandler = null;
    }
    _socketService.disconnect();
    _socketSubscription?.cancel();
    _socketSubscription = null;
    _notificationStream?.cancel();
    _notificationStream = null;
    super.onClose();
  }

  void _initializeSocket() {
    final url = Constants().pusherWebsocketUrl;
    if (url.isEmpty) {
      LogUtils.printError('Pusher websocket URL is empty');
      return;
    }

    _socketService.initSocket(
      url: url,
      subscriptionData: {"channel": "drivers.all"},
      reconnectInterval: const Duration(seconds: 5),
      maxReconnectAttempts: -1,
    );
  }

  StreamSubscription? _socketSubscription;

  void _listenToSocket() {
    if (_socketSubscription != null) return;

    _socketSubscription = _socketService.onSocketDataListen.listen((event) {
      try {
        if (event != null) {
          final data = jsonDecode(event);

          if (NotificationEventType.connectionEstablished.matches(
            data[NotificationPayloadKey.event.key]?.toString(),
          )) {
            Constants.socketId = jsonDecode(
              data[ApiParams.data],
            )[ApiParams.socketId];
          }
          if (NotificationEventType.newRideRequest.matches(
            data[NotificationPayloadKey.event.key]?.toString(),
          )) {
            final ridePayload = jsonDecode(data[ApiParams.data]);
            if (ridePayload[ApiParams.driverAuthToken] ==
                    AppPreference.getString(AppPreference.userId) &&
                isDriverEffectivelyOnline) {
              final rideModel = NewRideModel.fromJson(ridePayload);
              final requestBookingId = resolveBookingId(rideModel);
              if (shouldIgnoreStaleRideRequest(requestBookingId)) {
                LogUtils.printAction(
                  '[PENDING_RIDE] skip socket request — settled '
                  'id=$requestBookingId',
                );
                _clearPendingRideIfBooking(requestBookingId);
                return;
              }
              showPendingRideRequest(rideModel);
            }
          } else if (_isCustomerCancelSocketEvent(
            data[NotificationPayloadKey.event.key],
          )) {
            final rawData = data[ApiParams.data];
            Map<String, dynamic> cancelPayload = {};
            if (rawData is String && rawData.isNotEmpty) {
              final decoded = jsonDecode(rawData);
              if (decoded is Map) {
                cancelPayload = Map<String, dynamic>.from(decoded);
              }
            } else if (rawData is Map) {
              cancelPayload = Map<String, dynamic>.from(rawData);
            }

            final token =
                cancelPayload[ApiParams.driverAuthToken]?.toString().trim() ??
                '';
            final myId = AppPreference.getString(AppPreference.userId).trim();

            final nestedBooking = cancelPayload[ApiParams.booking];
            final nestedId = nestedBooking is Map
                ? (nestedBooking[ApiParams.id] ??
                          nestedBooking[ApiParams.bookingId] ??
                          '')
                      .toString()
                      .trim()
                : '';
            var cancelledId =
                (cancelPayload[ApiParams.bookingId] ??
                        cancelPayload[ApiParams.bookingIdCamel] ??
                        cancelPayload[ApiParams.id] ??
                        nestedId)
                    .toString()
                    .trim();

            final activeId = activeBookingId();
            final persistedActive = AppPreference.getString(
              AppPreference.activeBookingId,
            ).trim();
            final modelId = resolveBookingId(rideDataModel.value);

            if (cancelledId.isEmpty) {
              cancelledId = activeId.isNotEmpty
                  ? activeId
                  : (persistedActive.isNotEmpty
                        ? persistedActive
                        : (modelId.isNotEmpty
                              ? modelId
                              : (_acceptRaceBookingId?.trim() ?? '')));
              LogUtils.printAction(
                '[RIDE] cancel event missing booking_id — fallback id='
                '$cancelledId keys=${cancelPayload.keys.toList()}',
              );
            }

            if (cancelledId.isEmpty) {
              LogUtils.printAction(
                '[RIDE] skip cancel event — no booking id and no active trip '
                'keys=${cancelPayload.keys.toList()}',
              );
              return;
            }
            if (_handledCustomerCancelIds.contains(cancelledId) ||
                AppPreference.isRidePostTrip(cancelledId) ||
                AppPreference.isRideRequestDismissed(cancelledId)) {
              LogUtils.printAction(
                '[RIDE] skip cancel event — already handled id=$cancelledId',
              );
              return;
            }

            final isForThisDriver =
                (token.isNotEmpty && token == myId) ||
                cancelledId == activeId ||
                cancelledId == persistedActive ||
                cancelledId == modelId ||
                cancelledId == (_acceptRaceBookingId?.trim() ?? '');
            if (!isForThisDriver) {
              LogUtils.printAction(
                '[RIDE] skip cancel event — not for this driver '
                'tokenMatch=${token == myId} id=$cancelledId',
              );
              return;
            }

            onCustomerCancelledBooking(
              bookingId: cancelledId,
              navigateHome: true,
              showCancelDialog: true,
              reason: 'socket ${data[NotificationPayloadKey.event.key]}',
            );
          } else if (NotificationEventType.paymentCompleted.matches(
            data[NotificationPayloadKey.event.key]?.toString(),
          )) {
            final decodedPaymentData = jsonDecode(data[ApiParams.data]);
            if (decodedPaymentData[ApiParams.driverAuthToken] !=
                AppPreference.getString(AppPreference.userId)) {
              return;
            }
            final paymentPayload = (decodedPaymentData as Map)
                .cast<String, dynamic>();
            final txnId =
                paymentPayload[ApiParams.transactionId]?.toString().trim() ??
                '';
            final paymentMethod =
                paymentPayload[ApiParams.paymentMethod]?.toString() ?? '';
            final bookingFromPayload =
                paymentPayload[ApiParams.bookingId]?.toString().trim() ?? '';
            final settledBooking = bookingFromPayload.isNotEmpty
                ? bookingFromPayload
                : activeBookingId();

            applyCustomerPaymentTransaction(
              transactionId: txnId,
              paymentMethod: paymentMethod,
            );

            if ((txnId.isNotEmpty &&
                    AppPreference.isTransactionConfirmed(txnId)) ||
                isBookingAlreadySettled(settledBooking) ||
                Get.currentRoute == Routes.reviewScreen ||
                Get.currentRoute == Routes.tripConfirmationScreen) {
              LogUtils.printAction(
                '[PAYMENT] skip payment_success dialog — already settled '
                'txn=$txnId booking=$settledBooking',
              );
              return;
            }

            _showCustomerPaymentDoneDialog(
              paymentMethod: paymentMethod,
              transactionId: txnId,
            );
          }
        }
      } catch (e, st) {
        debugPrint("SOCKET ERROR ::$e, $st");
      }
    });
  }

  void _listenToConnection() {
    _socketService.connectionStream.listen((connected) {
      isConnected.value = connected;

      if (connected) {
        _pendingRequestRecoveryDebounce?.cancel();
        _pendingRequestRecoveryDebounce = Timer(
          const Duration(milliseconds: 400),
          () async {
            try {
              if (sheetContext.value != null ||
                  _presentedSheetBookingId != null) {
                return;
              }
              if (_hasActiveOngoingRide()) {
                clearPendingRideRequest(clearAllCountdowns: true);
                return;
              }

              if (!isDriverEffectivelyOnline) return;

              if ((isRideAvailable.value == 1 ||
                      _presentedSheetBookingId != null) &&
                  _hasPresentablePendingRide()) {
                return;
              }

              await accountController.getUserData(rideRedirect: true);
              if (_hasActiveOngoingRide()) {
                clearPendingRideRequest(clearAllCountdowns: true);
                return;
              }
              if (_hasPresentablePendingRide()) {
                _ensureRideRequestVisibleOnCurrentScreen();
                return;
              }
              if (await restorePendingRideRequestFromLocal(reloadPrefs: true) &&
                  _hasPresentablePendingRide()) {
                _ensureRideRequestVisibleOnCurrentScreen();
              }
            } catch (e, st) {
              LogUtils.printError(
                "PENDING_REQUEST_RECOVERY → reconnect check failed: $e, $st",
              );
            }
          },
        );
      }
    });
  }

  @override
  void dispose() {
    _socketService.disconnect();
    super.dispose();
  }

  RxBool isOnline = false.obs;

  final accountController = Get.put(AccountController());

  void _applyDriverOnlineState(bool online) {
    final status = online ? '1' : '0';
    isOnline.value = online;
    AppPreference.setBoolean(AppPreference.driverIsOnline, value: online);
    accountController.userModel.update((val) {
      val?.isOnline = status;
    });
    accountController.userModel.refresh();
    AppPreference.setProfileModel(
      jsonEncode(accountController.userModel.value?.toJson()),
    );
    update();
  }

  Future<String> userOnlineOffline(
    LatLng latLng, {
    bool screenRedirect = false,
    required int onlineOffline,
    bool showLoading = true,
    bool optimistic = false,
  }) async {
    String res = "0";
    final goingOnline = onlineOffline == 1;
    final previousOnline = isOnline.value;
    final previousPrefOnline = AppPreference.getBoolean(
      AppPreference.driverIsOnline,
    );
    final previousProfileOnline =
        accountController.userModel.value?.isOnline ?? '0';

    if (optimistic && goingOnline) {
      _applyDriverOnlineState(true);
      ensureRideRequestPipelineReady();
    }

    await processApi(
      () => HomeServices.userOnlineOffline(latLng, onlineOffline),
      result: (data) {
        LogUtils.printAction(">>>>>>>>>$data");
        final onlineStatus = '${data['data']?['is_online'] ?? '0'}';
        res = onlineStatus;
        _applyDriverOnlineState(onlineStatus == '1');

        if (!isOnline.value) {
          clearPendingRideRequest(clearAllCountdowns: true);
        }

        log(
          "DATA:::::${onlineStatus}::::${accountController.userModel.value?.isOnline}",
        );

        refresh();
        update();
        if (screenRedirect) {
          Navigation.popUntilRoute(Routes.homeScreen);
        }
      },
      error: (_, __) {
        if (optimistic && goingOnline) {
          _applyDriverOnlineState(previousOnline);
          AppPreference.setBoolean(
            AppPreference.driverIsOnline,
            value: previousPrefOnline,
          );
          accountController.userModel.update((val) {
            val?.isOnline = previousProfileOnline;
          });
          accountController.userModel.refresh();
          AppPreference.setProfileModel(
            jsonEncode(accountController.userModel.value?.toJson()),
          );
          update();
        }
      },
      loading: showLoading ? handleLoading : null,
    );
    return res;
  }

  RxInt rideStatus = RideStatus.accepted.code.obs;
  RxBool isDrawPoliLine = false.obs;

  Future<void> updateDriverLocation(LatLng latLng) async {
    processApi(
      () => HomeServices.updateDriverLocation(latLng),
      result: (data) {},
    );
  }

  Future<dynamic>? _cancelChargePrefetchFuture;
  dynamic _profileCancelCharge;
  bool _isCancelChargePrefetchComplete = false;
  String? _prefetchBookingId;

  dynamic get profileCancelCharge => _profileCancelCharge;

  bool get isCancelChargePrefetchComplete => _isCancelChargePrefetchComplete;

  Future<dynamic> prefetchCancelCharge({
    bool forceRefresh = false,
    required String bookingId,
  }) {
    if (forceRefresh || _prefetchBookingId != bookingId) {
      resetCancelChargePrefetch();
      _prefetchBookingId = bookingId;
    }
    return _cancelChargePrefetchFuture ??= _loadCancelCharge(bookingId);
  }

  void resetCancelChargePrefetch() {
    _cancelChargePrefetchFuture = null;
    _profileCancelCharge = null;
    _isCancelChargePrefetchComplete = false;
    _prefetchBookingId = null;
  }

  Future<dynamic> _loadCancelCharge(String bookingId) async {
    try {
      final response = await HomeServices.getCancellationCharge(
        bookingId: bookingId,
      );
      final charge = response.data?.cancelCharge;
      _profileCancelCharge = charge;
      _isCancelChargePrefetchComplete = true;
      LogUtils.printAction(
        "CANCEL_CHARGE → cancellation-charge API | cancel_charge: $charge",
      );
      return charge;
    } catch (e, st) {
      LogUtils.printError(
        "CANCEL_CHARGE → cancellation-charge API failed: $e, $st",
      );
      _profileCancelCharge = null;
      _isCancelChargePrefetchComplete = true;
      rethrow;
    }
  }

  static bool hasApplicableCancelCharge(dynamic charge) {
    if (charge == null) return false;

    final chargeStr = charge.toString().trim();
    if (chargeStr.isEmpty || chargeStr.toLowerCase() == 'null') return false;

    final amount = num.tryParse(chargeStr.replaceAll(",", ""));
    return amount != null && amount > 0;
  }

  Future<bool> updateBookingRideStatus({
    NewRideModel? rideModel,
    required String bookingId,
    required int statusNo,
    String dropAddress = "",
    required LatLng dropLatLng,
    String otp = "",
    String cancelReason = "",
    double totalDistance = 0,
    bool isNotificationTap = false,
  }) async {
    if (_isUpdatingBookingStatus.value) return false;
    _isUpdatingBookingStatus.value = true;

    final resolvedBookingId = resolveBookingId(rideModel, fallback: bookingId);
    if (resolvedBookingId.isEmpty) {
      LogUtils.printError(
        "RIDE STATUS → booking id missing | status: $statusNo",
      );
      _isUpdatingBookingStatus.value = false;
      return false;
    }

    final normalizedRide = rideModel != null
        ? normalizeRideModel(rideModel, fallbackBookingId: resolvedBookingId)
        : rideModel;

    try {
      if (statusNo == RideStatus.completed.code) {
        rideCompleteModel.value = null;
        Constants.transactionId.value = "";
      }
      bool isdone = false;

      await processApi(
        () => HomeServices.updateBookingRideStatus(
          bookingId: resolvedBookingId,
          status: statusNo,
          address: dropAddress,
          latLng: dropLatLng,
          otp: otp,
          cancelReason: cancelReason,
          totalDistance: totalDistance,
        ),
        result: (data) {
          LogUtils.printAction("RIDE STATUS:${statusNo}:${data}");
          isdone = true;

          debugPrint("STATUS :$statusNo:::${data}");
          statusData(
            statusNo: statusNo,
            bookingId: resolvedBookingId,
            data: data,
            notificationTap: isNotificationTap,
            newRideModel: normalizedRide,
          );
        },
        error: (error, stack) {
          LogUtils.printError("STATUS UPDATE ERROR::$error, $stack");
        },
        loading: handleLoading,
      );

      return isdone;
    } finally {
      _isUpdatingBookingStatus.value = false;
    }
  }

  void ensureMapNavigationOpen({Duration delay = Duration.zero}) {
    Future(() async {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      for (var i = 0; i < 8; i++) {
        final route = Get.currentRoute;
        if (route == Routes.mapNavigationScreen) return;
        if (route == Routes.cashCollectScreen ||
            route == Routes.reviewScreen ||
            route == Routes.tripConfirmationScreen ||
            route == Routes.otpVerifyScreen) {
          return;
        }
        if (route == Routes.homeScreen || route.startsWith(Routes.homeScreen)) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }

      if (Get.currentRoute == Routes.mapNavigationScreen) return;

      var rideId = resolveBookingId(rideDataModel.value);
      var activeId = AppPreference.getString(
        AppPreference.activeBookingId,
      ).trim();

      if (rideId.isEmpty && activeId.isNotEmpty) {
        await restoreActiveRideFromLocal(openMap: false);
        rideId = resolveBookingId(rideDataModel.value);
        activeId = AppPreference.getString(
          AppPreference.activeBookingId,
        ).trim();
      }

      if (rideId.isEmpty && activeId.isEmpty) {
        LogUtils.printError(
          '[RIDE_RESTORE] skip map open — no ride/active booking',
        );
        return;
      }
      if (rideId.isEmpty) {
        LogUtils.printError(
          '[RIDE_RESTORE] skip map open — ride payload missing '
          'activeId=$activeId',
        );
        return;
      }

      if (Constants.bookingId.trim().isEmpty) {
        Constants.bookingId = rideId;
      }

      LogUtils.printAction(
        '[RIDE_RESTORE] opening MapNavigationScreen '
        'route=${Get.currentRoute} bookingId=$rideId',
      );
      Navigation.pushNamed(Routes.mapNavigationScreen);
    });
  }

  void statusData({
    required int statusNo,
    required String bookingId,
    dynamic data,
    bool redirectProfile = false,
    bool notificationTap = false,
    bool profileCome = false,
    NewRideModel? newRideModel,
  }) {
    if (profileCome) {
      LocationService().checkBackGroundPermission();
      final current = rideStatus.value;
      if (current >= 2 && statusNo >= 1 && statusNo < current) {
        LogUtils.printAction(
          '[RIDE_RESTORE] statusData skip downgrade '
          'api=$statusNo local=$current booking=$bookingId',
        );
        if (newRideModel != null) {
          rideDataModel.value = normalizeRideModel(
            newRideModel,
            fallbackBookingId: bookingId,
          );
        }
        ensureMapNavigationOpen(delay: const Duration(milliseconds: 100));
        return;
      }
    }
    if (statusNo == RideStatus.accepted.code) {
      resetCancelChargePrefetch();
      clearPendingRideRequest(clearAllCountdowns: true);
      if (newRideModel != null) {
        rideDataModel.value = normalizeRideModel(
          newRideModel,
          fallbackBookingId: bookingId,
        );
      }
      rideDataModel.refresh();
      AppPreference.removeKey(AppPreference.driverRideTime);
      isRideAvailable.value = -1;
      rideStatus.value = RideStatus.accepted.code;
      isDrawPoliLine.value = false;
      update();

      unawaited(
        _persistActiveRide(
          bookingId: bookingId,
          statusNo: RideStatus.accepted.code,
          model: rideDataModel.value,
        ),
      );

      final shouldCloseSheet =
          sheetContext.value != null || Get.isBottomSheetOpen == true;
      sheetContext.value = null;
      _presentedSheetBookingId = null;

      if (profileCome) {
        ensureMapNavigationOpen(delay: const Duration(milliseconds: 200));
      } else {
        Future(() {
          if (shouldCloseSheet) {
            try {
              if (Get.isBottomSheetOpen == true) {
                Get.back();
              }
            } catch (_) {}
          }
          ensureMapNavigationOpen(delay: const Duration(milliseconds: 50));
        });
      }
    } else if (statusNo == RideStatus.arrived.code) {
      rideStatus.value = RideStatus.arrived.code;
      isDrawPoliLine.value = false;
      getRideTimer1(
        int.parse(
          rideDataModel.value?.booking?.rideType?.waitingTimeLimit ?? "1",
        ),
      );
      unawaited(
        _persistActiveRide(
          bookingId: bookingId,
          statusNo: RideStatus.arrived.code,
          model: newRideModel ?? rideDataModel.value,
        ),
      );
      if (profileCome) {
        ensureMapNavigationOpen(delay: const Duration(milliseconds: 200));
      }
    } else if (statusNo == RideStatus.started.code) {
      rideStatus.value = RideStatus.started.code;
      isDrawPoliLine.value = false;
      AppPreference.removeKey(AppPreference.driverRideTime);
      unawaited(
        _persistActiveRide(
          bookingId: bookingId,
          statusNo: RideStatus.started.code,
          model: newRideModel ?? rideDataModel.value,
        ),
      );
      if (profileCome) {
        ensureMapNavigationOpen(delay: const Duration(milliseconds: 200));
      }
    } else if (statusNo == RideStatus.completed.code) {
      final settledId = bookingId.trim();
      if (settledId.isNotEmpty && isBookingAlreadySettled(settledId)) {
        LogUtils.printAction(
          '[PAYMENT] skip CashCollect — already settled booking=$settledId',
        );
        _openReviewIfNeeded();
        return;
      }
      if (_isOnPostTripSettlementRoute()) {
        if (data != null) {
          try {
            rideCompleteModel.value = RideCompleteModel.fromJson(data);
          } catch (_) {}
        }
        return;
      }
      AppPreference.removeKey(AppPreference.activeBookingId);
      AppPreference.removeKey(AppPreference.activeRideData);
      _acceptRaceBookingId = null;
      if (bookingId.trim().isNotEmpty) {
        unawaited(AppPreference.markRidePostTrip(bookingId.trim()));
      }
      final pendingRaw = AppPreference.getString(
        AppPreference.pendingRideRequestData,
      );
      if (pendingRaw.isNotEmpty) {
        try {
          final pending = jsonDecode(pendingRaw) as Map<String, dynamic>;
          final pendingId = pending['bookingId']?.toString().trim() ?? '';
          if (pendingId.isEmpty || pendingId == bookingId.trim()) {
            clearPendingRideRequest(clearAllCountdowns: true);
          }
        } catch (_) {
          clearPendingRideRequest(clearAllCountdowns: true);
        }
      }
      rideCompleteModel.value = RideCompleteModel.fromJson(data);
      Navigation.pushNamed(Routes.cashCollectScreen);
    } else if (statusNo == RideStatus.cancelled.code) {
      resetCancelChargePrefetch();
      clearPendingRideRequest(clearAllCountdowns: true);
      prepareForNextRide();
      Navigation.popUntilRoute(Routes.homeScreen);
    }
  }

  Rxn<RideCompleteModel> rideCompleteModel = Rxn<RideCompleteModel>();

  String activeBookingId() {
    final fromRide = rideDataModel.value?.bookingId?.trim();
    if (fromRide != null && fromRide.isNotEmpty) return fromRide;

    final fromRideBooking = rideDataModel.value?.booking?.id?.trim();
    if (fromRideBooking != null && fromRideBooking.isNotEmpty) {
      return fromRideBooking;
    }

    final fromComplete = rideCompleteModel.value?.booking?.id?.trim();
    if (fromComplete != null && fromComplete.isNotEmpty) return fromComplete;

    return Constants.bookingId.trim();
  }

  void _markReviewPending() {
    final bookingId = activeBookingId().trim();
    if (bookingId.isEmpty) return;

    final customerName = rideDataModel.value?.customer?.customerName ?? "";
    final customerPhoto = rideDataModel.value?.customerProfilePhoto ?? "";
    final totalAmount =
        rideCompleteModel.value?.fare?.totalAmount?.toString() ?? "";

    AppPreference.setString(
      AppPreference.pendingReviewData,
      jsonEncode({
        "bookingId": bookingId,
        "customerName": customerName,
        "customerPhoto": customerPhoto,
        "totalAmount": totalAmount,
        "createdAt": DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  Future customerOtpVerify({
    required String bookinId,
    required String otp,
  }) async {
    processApi(
      () => HomeServices.customerOtpVerify(bookingId: bookinId, otp: otp),
      result: (data) async {
        Navigation.pushNamed(Routes.tripConfirmationScreen);
      },
    );
  }

  Future<bool> driverReviewAdd({
    required int bookingId,
    required double rating,
    required String comment,
  }) async {
    var success = false;
    await processApi(
      () => HomeServices.driverReview(
        bookingId: bookingId,
        rating: rating,
        comment: comment,
      ),
      result: (data) {
        success = true;
        AppPreference.removeKey(AppPreference.pendingReviewData);
        unawaited(
          AppPreference.markPaymentConfirmed(bookingId: bookingId.toString()),
        );
      },
      loading: handleLoading,
    );

    if (!success) return false;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.currentRoute == Routes.tripConfirmationScreen) return;
      Navigation.popAndPushNamed(Routes.tripConfirmationScreen);
    });

    unawaited(accountController.refreshDriverRating());
    unawaited(accountController.getUserData());
    return true;
  }

  Future<void> driverPaymentAccept({
    required double amount,
    required int id,
  }) async {
    processApi(
      () => HomeServices.driverAcceptPayment(amount: amount, paymentId: id),
      result: (data) {
        unawaited(_persistPaymentConfirmed());
        _markReviewPending();
        if (Get.currentRoute != Routes.reviewScreen) {
          Navigation.pushNamed(Routes.reviewScreen);
        }
      },
      loading: handleLoading,
    );
  }

  RxInt waitingTime = 0.obs;
  Timer? timer1;
  void getRideTimer1(int time) {
    String lastTime = AppPreference.getString(AppPreference.driverRideTime);
    int diffSeconds = 0;

    if (lastTime.isNotEmpty) {
      Map getData = jsonDecode(lastTime);
      if (getData['bookingId'] == "${rideDataModel.value?.booking?.id}") {
        DateTime lastshowTime = DateTime.fromMillisecondsSinceEpoch(
          getData['time'],
        );
        ;
        DateTime now = DateTime.now();
        diffSeconds = now.difference(lastshowTime).inSeconds;
      }
    }

    if (diffSeconds > time * 60) {
      waitingTime.value = 0;
    } else {
      waitingTime.value = (time * 60) - diffSeconds;
      if (lastTime.isEmpty) {
        AppPreference.setString(
          AppPreference.driverRideTime,
          jsonEncode({
            'bookingId': "${rideDataModel.value?.booking?.id}",
            'time': DateTime.now().millisecondsSinceEpoch,
          }),
        );
      }
    }

    if (timer1?.isActive ?? false) timer1?.cancel();
    timer1 = Timer.periodic(Duration(seconds: 1), (timer) {
      if (waitingTime.value > 0) {
        waitingTime.value--;
      } else {
        timer.cancel();
        this.timer1?.cancel();
        AppPreference.removeKey(AppPreference.driverRideTime);
      }
    });
  }

  Future<Map> reportSubmit({
    required int bookingId,
    required int selected,
    required String description,
  }) async {
    List<String> issueList = [
      "rider_didnt_show_up",
      "wrong_pickup",
      "rider_delayed",
      "traffic_issue",
      "navigation_problem",
      "custom",
    ];

    String issueType = "";
    if (selected == -1) {
      issueType = issueList.last;
    } else {
      issueType = issueList[selected];
    }

    Map res = {};
    await processApi(
      () => HomeServices.reportIssueSubmit(
        bookingId: bookingId,
        description: description,
        issueType: issueType,
      ),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );

    return res;
  }

  bool _cashConfirmInFlight = false;

  Future<Map> driverConfirmCashPayment({
    required String transactionId,
    required String status,
  }) async {
    Map res = {};
    final txn = transactionId.trim();
    if (txn.isEmpty) return res;

    if (AppPreference.isTransactionConfirmed(txn) ||
        isBookingAlreadySettled(activeBookingId())) {
      LogUtils.printAction(
        '[PAYMENT] cash already confirmed txn=$txn → Review',
      );
      final completedBookingId = activeBookingId();
      _markReviewPending();
      _clearPendingRideIfBooking(completedBookingId);
      isRideAvailable.value = -1;
      _goToReviewAfterCashCollect();
      return res;
    }

    if (_cashConfirmInFlight) return res;
    _cashConfirmInFlight = true;

    var success = false;
    try {
      await processApi(
        () => HomeServices.driverConfirmCashPayment(
          transactionId: txn,
          status: status,
        ),
        result: (data) {
          res = data;
          success = true;
          _markReviewPending();
        },
        loading: handleLoading,
      );
    } finally {
      _cashConfirmInFlight = false;
    }

    if (!success) return res;

    final completedBookingId = activeBookingId();
    await _persistPaymentConfirmed(transactionId: txn);
    _stopPaymentRecoverTimer();
    _clearPendingRideIfBooking(completedBookingId);
    isRideAvailable.value = -1;
    _goToReviewAfterCashCollect();
    return res;
  }

  void _goToReviewAfterCashCollect() {
    Constants.transactionId.value = "";

    void openReview() {
      if (Get.currentRoute == Routes.reviewScreen ||
          Get.currentRoute == Routes.tripConfirmationScreen) {
        return;
      }
      if (Get.currentRoute == Routes.cashCollectScreen) {
        Navigation.popAndPushNamed(Routes.reviewScreen);
        return;
      }
      Navigation.pushNamed(Routes.reviewScreen);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isDialogOpen == true) {
        Get.back();
        WidgetsBinding.instance.addPostFrameCallback((_) => openReview());
        return;
      }
      openReview();
    });
  }

  RxList<rideType.RideType> rideTypeList = <rideType.RideType>[].obs;

  Future<void> getRideTypeList() async {
    final dbData = AppPreference.getString(AppPreference.driverRideType);
    if (dbData.isNotEmpty) {
      rideTypeList.value =
          rideType.RideTypeListModel.fromJson(
            jsonDecode(dbData),
          ).data?.rideTypes ??
          [];
    }
    processApi(
      () => HomeServices.getRideTypeList(),
      result: (data) {
        rideTypeList.value = data.data?.rideTypes ?? [];
        AppPreference.setString(
          AppPreference.driverRideType,
          jsonEncode(data.toJson()),
        );
      },
    );
  }
}
