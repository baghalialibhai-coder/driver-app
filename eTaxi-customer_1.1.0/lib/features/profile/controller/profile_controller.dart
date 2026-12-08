import 'dart:async';
import 'dart:developer';

import 'package:e_taxi/core/enums/ride_status.dart';
import 'package:e_taxi/features/profile/models/emergency_model.dart';
import 'package:e_taxi/features/profile/models/user_model.dart';
import 'package:e_taxi/features/profile/repositories/profile_service.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:get/get.dart';

import 'package:e_taxi/utils/common_api_caller.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/models/socket_data_model.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';
import 'package:e_taxi/features/profile/models/notification_model.dart';
import 'package:e_taxi/features/profile/models/referral_stats_model.dart';

class ProfileController extends GetxController
    with LoadingMixin, LoadingApiMixin {
  Rxn<UserModel> userModel = Rxn<UserModel>();
  Rxn<ReferralStatsData> referralStats = Rxn<ReferralStatsData>();
  RxBool referralStatsLoading = false.obs;

  bool isCall = false;

  void _applyCurrentBooking(SocketDataModel? currentBooking) {
    if (currentBooking == null) {
      return;
    }

    var mergedBooking = mergeSavedDriverIntoBooking(currentBooking);
    final bookingId =
        (mergedBooking.booking?.id ?? mergedBooking.bookingId ?? '').trim();

    if (bookingId.isNotEmpty &&
        isBookingPaymentSettledLocally(bookingId) &&
        !isBookingPaymentSettled(
          paymentStatus: mergedBooking.booking?.paymentStatus,
        )) {
      mergedBooking = mergedBooking.copyWith(
        booking: mergedBooking.booking?.copyWith(paymentStatus: 'paid'),
      );
    }

    riderBookingModel.value = NewRideModel(data: mergedBooking);
    AppConstant().bookingId = riderBookingModel.value?.data?.booking?.id ?? "";
    persistBookingFareFromModel(riderBookingModel.value?.data);
    unawaited(persistDriverProfileFromModel(riderBookingModel.value?.data));
  }

  Future<bool> refreshCurrentBooking() async {
    try {
      final data = await ProfileService.getUserProfile();
      if (data.currentBooking == null) {
        return false;
      }

      final status =
          data.currentBooking?.booking?.rideStatus ?? RideStatus.unknown;
      final isActiveRide = status != RideStatus.unknown && !status.isTerminal;

      if ((isActiveRide && (data.isCash ?? 0) == 0) ||
          isBookingAwaitingPayment(data: data.currentBooking)) {
        _applyCurrentBooking(data.currentBooking);
        return true;
      }
    } catch (e) {
      LogUtils.printError("refreshCurrentBooking: $e");
    }
    return false;
  }

  Future<void> restorePendingPaymentIfNeeded({
    SocketDataModel? currentBooking,
  }) async {
    if (!isBookingAwaitingPayment(data: currentBooking)) {
      return;
    }

    final bookingId =
        (currentBooking?.booking?.id ?? currentBooking?.bookingId ?? '').trim();

    if (bookingId.isNotEmpty && currentBooking != null) {
      final settled = await confirmBookingPaymentSettledFromBackend(
        bookingId: bookingId,
        currentBooking: currentBooking,
      );
      if (settled) {
        _applyCurrentBooking(riderBookingModel.value?.data ?? currentBooking);
        return;
      }
    }

    _applyCurrentBooking(currentBooking);

    await Future.delayed(const Duration(milliseconds: 300));
    await Get.find<HomeController>().checkPendingPayment();
  }

  Future<void> checkPendingPaymentOnResume() async {
    try {
      final data = await ProfileService.getUserProfile();
      if (data.data != null) {
        userModel.value = data.data;
      }

      final status =
          data.currentBooking?.booking?.rideStatus ?? RideStatus.unknown;
      final isActiveRide = status != RideStatus.unknown && !status.isTerminal;

      if (isActiveRide) {
        return;
      }

      if (Get.currentRoute == Routes.paymentSelectScreen) {
        if (data.currentBooking != null) {
          _applyCurrentBooking(data.currentBooking);
          riderBookingModel.refresh();
        }
        final bookingId =
            data.currentBooking?.booking?.id ??
            data.currentBooking?.bookingId ??
            '';

        var settled = isBookingPaymentSettled(
          paymentStatus: resolveBookingPaymentStatus(
            booking: data.currentBooking?.booking,
            data: data.currentBooking,
          ),
          bookingId: bookingId,
        );

        if (!settled && bookingId.trim().isNotEmpty) {
          settled = await confirmBookingPaymentSettledFromBackend(
            bookingId: bookingId,
            currentBooking:
                data.currentBooking ?? riderBookingModel.value?.data,
          );
        }

        if (settled) {
          Get.find<HomeController>().navigateAfterPaymentSuccess(
            data: riderBookingModel.value?.data ?? data.currentBooking,
          );
        }
        return;
      }

      await restorePendingPaymentIfNeeded(currentBooking: data.currentBooking);

      // After kill/resume: reopen rate screen if review still pending.
      if (Get.currentRoute != Routes.paymentSelectScreen &&
          Get.currentRoute != Routes.rateDriverScreen) {
        await Get.find<HomeController>().checkPendingDriverReview();
      }
    } catch (e) {
      LogUtils.printError("checkPendingPaymentOnResume: $e");
    }
  }

  Future<void> getUserData({bool isRedirect = false}) async {
    if (isCall) {
      return;
    }
    isCall = true;
    await processApi(
      () => ProfileService.getUserProfile(),
      result: (data) async {
        userModel.value = data.data;

        if (isRedirect) {
          try {
            clearStalePendingDriverReview(currentBooking: data.currentBooking);

            if (data.currentBooking != null) {
              final status =
                  data.currentBooking?.booking?.rideStatus ??
                  RideStatus.unknown;
              final isActiveRide =
                  status != RideStatus.unknown && !status.isTerminal;

              if (isActiveRide && (data.isCash ?? 0) == 0) {
                _applyCurrentBooking(data.currentBooking);
                log("PRofile::${data.currentBooking?.toJson()}");

                await Future.delayed(const Duration(seconds: 1));
                Get.find<HomeController>().socketData(isFirstTime: true);
              } else if (isBookingAwaitingPayment(data: data.currentBooking)) {
                await restorePendingPaymentIfNeeded(
                  currentBooking: data.currentBooking,
                );
              } else if (shouldPromptDriverReview(data: data.currentBooking)) {
                _applyCurrentBooking(data.currentBooking);
              }
            }

            await Future.delayed(const Duration(milliseconds: 800));
            await Get.find<HomeController>().checkPendingDriverReview();
          } catch (e) {
            LogUtils.printError("ASdasdsadasdd:::$e");
          }
        }
      },
    );
    isCall = false;
  }

  Future<void> updateProfile({
    required String name,
    required String email,
    required String address,
    String imagePath = "",
  }) async {
    Map<String, String> map = {
      "name": name,
      "email": email,
      "address": address,
    };

    processApi(
      () => ProfileService.updateProfile(
        body: map,
        imageList: imagePath.isEmpty ? [] : [imagePath],
        imageName: ['profile_photo'],
      ),
      result: (data) {
        userModel.update((data1) {
          data1?.email = data['user']['email'];
          data1?.name = data['user']['name'];
          data1?.address = data['user']['address'];
        });
        if ((data['user']['profile_photo']).toString().isNotEmpty) {
          userModel.update((value) {
            value?.profilePhoto = data['user']['profile_photo'];
          });
        }
        handleLoading(false);
        Get.back();
        AppSnackBar.showErrorSnackBar(
          message: AppString.profileUpdateSuccessfully.tr,
        );
        userModel.refresh();
      },
      loading: handleLoading,
    );
  }

  RxList<Contact> contactList = <Contact>[].obs;

  Future<void> getEmergencyContact() async {
    if (contactList.isNotEmpty) {
      return;
    }
    await processApi(
      () => ProfileService.getEmergency(),
      result: (data) {
        contactList.value = data.data?.contacts ?? [];
      },
    );
  }

  Future<Map> addEmergencyContact({
    required String name,
    required String phone,
  }) async {
    Map res = {};
    await processApi(
      () => ProfileService.addEmergency(name: name, phone: phone),
      result: (data) {
        res = data;

        var model = data['data']['contact'];
        contactList.add(
          Contact(
            id: model['id'],
            name: model['name'],
            mobileNumber: model['mobile_number'],
            formattedMobile: model['formatted_mobile'],
            isPrimary: model['is_primary'],
            createdAt: model['created_at'],
            updatedAt: model['updated_at'],
          ),
        );
        contactList.refresh();
      },
      loading: handleLoading,
    );

    return res;
  }

  Future<Map> deleteEmergency(int id, int index) async {
    Map res = {};
    await processApi(
      () => ProfileService.deleteEmergency(id),
      result: (data) {
        res = data;
        contactList.removeAt(index);
      },
      loading: handleLoading,
    );
    return res;
  }

  RxList<Notification> notificationList = RxList<Notification>();

  int notificationPage = 1;
  bool isMoreNotiDataAvailable = true;
  RxBool notiPaginationLoading = false.obs;
  RxBool notificationLoading = false.obs;
  bool _isFetchingNotifications = false;

  Future<void> getNotificaionList({bool isFirstTime = true}) async {
    if (_isFetchingNotifications && !isFirstTime) return;

    final pageToFetch = isFirstTime ? 1 : notificationPage;

    if (isFirstTime) {
      if (notificationList.isEmpty) {
        notificationLoading(true);
      }
      isMoreNotiDataAvailable = true;
      notificationPage = 1;
      notiPaginationLoading(false);
    } else {
      if (!isMoreNotiDataAvailable) return;
      notiPaginationLoading(true);
    }

    _isFetchingNotifications = true;
    try {
      await processApi(
        () => ProfileService.getNotificationList(page: pageToFetch),
        result: (data) {
          final notifications = data.data?.notifications ?? [];
          if (isFirstTime) {
            notificationList.value = notifications;
            notificationPage = 2;
          } else {
            final existingIds = notificationList
                .map((n) => n.id)
                .whereType<int>()
                .toSet();
            final unique = notifications.where((n) {
              final id = n.id;
              return id == null || !existingIds.contains(id);
            });
            notificationList.addAll(unique);
            notificationPage = pageToFetch + 1;
          }

          final hasMore = data.data?.pagination?.hasMore;
          if (hasMore != null) {
            isMoreNotiDataAvailable = hasMore;
          } else {
            isMoreNotiDataAvailable = notifications.length >= 10;
          }
        },
      );
    } finally {
      _isFetchingNotifications = false;
      notificationLoading(false);
      notiPaginationLoading(false);
    }
  }

  /// Returns the API's success message, or null when it failed.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    String? message;
    await processApi(
      () => ProfileService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      ),
      result: (data) => message = data['message'] ?? "",
      loading: handleLoading,
      error: (error, stack) {},
    );
    return message;
  }

  Future<Map> deleteAccount() async {
    Map res = {};

    await processApi(
      () => ProfileService.deleteAccount(),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );
    return res;
  }

  /// Confirm ke baad turant local logout + login.
  /// Logout API token clear se pehle start hoti hai (headers snapshot).
  Future<void> logOutAccount() async {
    final token = AppPreference.getString(AppPreference.userToken);
    final logoutHeaders = <String, String>{
      'accept': '*/*',
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    unawaited(
      Future(() async {
        try {
          await ProfileService.logOutAccount(header: logoutHeaders);
        } catch (e, st) {
          LogUtils.printError('Logout API error: $e, $st');
        }
      }),
    );

    await AppPreference.clearSharedPreferences();
    Utils.updateLanguageByCode(Constants.defaultLanguageCode);
    Get.delete<HomeController>(force: true);
    Navigation.replaceAll(Routes.loginScreen);
    unawaited(SettingsService.applyDefaultLanguageFromSettings());
  }

  Future<void> getReferralStats() async {
    if (referralStats.value != null) return;

    referralStatsLoading(true);
    await processApi(
      () => ProfileService.getReferralStats(),
      result: (data) {
        referralStats.value = data.data;
      },
    );
    referralStatsLoading(false);
  }
}
