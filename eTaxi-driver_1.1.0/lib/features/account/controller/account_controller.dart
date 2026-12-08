import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:camera/camera.dart' show XFile;
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/account/models/user_model.dart';
import 'package:e_taxi/features/account/repositories/account_service.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/models/place_model.dart';
import 'package:e_taxi/commons/repositories/places_service.dart';
import 'package:e_taxi/features/auth/repositories/auth_service.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/models/new_ride_model.dart'
    show NewRideModel;
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/features/account/models/cash_collection_model.dart';
import 'package:e_taxi/features/account/models/location_list_model.dart';
import 'package:e_taxi/features/account/models/notification_model.dart';
import 'package:e_taxi/features/account/models/performer_model.dart';
import 'package:e_taxi/features/account/models/referral_stats_model.dart';

class AccountController extends GetxController
    with LoadingApiMixin, LoadingMixin {
  Rxn<UserModel> userModel = Rxn<UserModel>();

  int? _rideStatusNoFromApi(String status) {
    final rideStatus = RideStatus.fromApiValue(status);
    if (rideStatus == null ||
        rideStatus == RideStatus.completed ||
        rideStatus == RideStatus.cancelled) {
      return null;
    }
    return rideStatus.code;
  }

  @override
  void onInit() {
    super.onInit();
    _loadCachedUserProfile();
  }

  void _loadCachedUserProfile() {
    try {
      final data = AppPreference.getProfileData();
      if (data.isNotEmpty) {
        userModel.value = UserModel.fromJson(jsonDecode(data));
      }
    } catch (e, st) {
      LogUtils.printError("CACHED_PROFILE → parse failed: $e, $st");
    }
  }

  Future<void> getUserData({
    bool isLoading = false,
    bool checkDocument = false,
    bool rideRedirect = false,
  }) async {
    if (userModel.value == null) {
      _loadCachedUserProfile();
    }

    if (isLoading) {
      handleLoading(true);
    }

    await processApi(
      () => AccountService.getUserProfile(),
      result: (data) {
        userModel.value = data.data;
        AppPreference.setProfileModel(jsonEncode(userModel.value?.toJson()));
        if ((userModel.value?.isVerified ?? "0") == "1") {
          AppPreference.setBoolean(AppPreference.profileApprove, value: true);
        }

        if (checkDocument) {
          if ((userModel.value?.isVerified ?? "0") == "0") {
            AppPreference.setBoolean(
              AppPreference.profileApprove,
              value: false,
            );
            Navigation.replaceAll(Routes.accountDeActiveScreen);
          }
        }

        final profileTxn = (data.transsactionId ?? '').toString().trim();
        if (profileTxn.isNotEmpty &&
            (Get.currentRoute == Routes.cashCollectScreen || rideRedirect)) {
          try {
            Get.find<HomeController>().applyCustomerPaymentTransaction(
              transactionId: profileTxn,
              paymentMethod: data.currentRide?.booking?.paymentMethod,
            );
          } catch (_) {
            Constants.transactionId.value = profileTxn;
          }
        }

        if (rideRedirect && data.currentRide != null) {
          try {
            final homeController = Get.find<HomeController>();
            final datashow = data.currentRide?.booking;

            homeController.isDrawPoliLine.value = false;

            final status = (data.currentRide?.booking?.status ?? '')
                .toString()
                .trim()
                .toLowerCase();
            final bookingIdForRestore =
                (data.currentRide?.booking?.id ??
                        data.currentRide?.bookingId ??
                        '')
                    .toString();

            rideDataModel.value = homeController.normalizeRideModel(
              data.currentRide ?? NewRideModel(),
              fallbackBookingId: bookingIdForRestore,
            );

            final statusNo = _rideStatusNoFromApi(status);

            if (RideStatus.fromApiValue(status) == RideStatus.cancelled) {
              homeController.onCustomerCancelledBooking(
                bookingId: bookingIdForRestore,
                navigateHome: true,
                showCancelDialog: !status.startsWith('driver_'),
                reason: 'profile status=$status',
              );
              return;
            }

            if (bookingIdForRestore.isNotEmpty &&
                AppPreference.isRidePostTrip(bookingIdForRestore) &&
                statusNo == null &&
                RideStatus.fromApiValue(status) != RideStatus.completed) {
              homeController.clearPendingRideRequest(clearAllCountdowns: true);
              LogUtils.printAction(
                'RIDE_REDIRECT → skip settled booking as pending '
                'booking=$bookingIdForRestore status=$status',
              );
              return;
            }

            if (statusNo == null &&
                RideStatus.fromApiValue(status) != RideStatus.completed &&
                bookingIdForRestore.isNotEmpty) {
              try {
                if (homeController.shouldIgnoreStaleRideRequest(
                  bookingIdForRestore,
                )) {
                  homeController.clearPendingRideRequest(
                    clearAllCountdowns: true,
                  );
                  LogUtils.printAction(
                    'RIDE_REDIRECT → skip dismissed/stale pending '
                    'booking=$bookingIdForRestore',
                  );
                  return;
                }
                if (!homeController.isDriverEffectivelyOnline) {
                  LogUtils.printAction(
                    'RIDE_REDIRECT → skip pending — driver offline '
                    'booking=$bookingIdForRestore',
                  );
                  return;
                }
                if (homeController.hasActiveOngoingRide) {
                  homeController.clearPendingRideRequest(
                    clearAllCountdowns: true,
                  );
                  Constants.bookingId = bookingIdForRestore;
                  unawaited(
                    AppPreference.setString(
                      AppPreference.activeBookingId,
                      bookingIdForRestore,
                    ),
                  );
                  unawaited(
                    homeController.restoreActiveRideFromLocal(openMap: true),
                  );
                  return;
                }
                homeController.showPendingRideRequest(
                  data.currentRide ?? NewRideModel(),
                  remainingSeconds: data.currentRide?.acceptanceTimer ?? 10,
                );
              } catch (e, st) {
                LogUtils.printError(
                  "RIDE_REDIRECT → failed restoring pending request: $e, $st",
                );
              }
              return;
            }

            homeController.clearPendingRideRequest(clearAllCountdowns: true);

            if (statusNo != null) {
              final currentStatus = homeController.rideStatus.value;
              final sameBooking =
                  HomeController.resolveBookingId(rideDataModel.value) ==
                      bookingIdForRestore ||
                  AppPreference.getString(
                        AppPreference.activeBookingId,
                      ).trim() ==
                      bookingIdForRestore;
              if (sameBooking &&
                  currentStatus >= 2 &&
                  statusNo < currentStatus) {
                LogUtils.printAction(
                  'RIDE_REDIRECT → skip status downgrade '
                  'api=$statusNo local=$currentStatus booking=$bookingIdForRestore',
                );
                homeController.ensureMapNavigationOpen(
                  delay: const Duration(milliseconds: 80),
                );
                return;
              }

              homeController.statusData(
                statusNo: statusNo,
                bookingId: bookingIdForRestore.isNotEmpty
                    ? bookingIdForRestore
                    : (datashow?.id ?? ""),
                data: data.completeTrip,
                profileCome: true,
                newRideModel: data.currentRide,
              );
            } else if (RideStatus.fromApiValue(status) ==
                RideStatus.completed) {
              final bookingId = (datashow?.id ?? "").toString().trim();
              if (bookingId.isEmpty) return;

              if (AppPreference.isRideBookingSettled(bookingId)) {
                LogUtils.printAction(
                  "RIDE_REDIRECT → skipped settled completed ride | bookingId: $bookingId",
                );
                if (Get.currentRoute == Routes.cashCollectScreen) {
                  final pending = AppPreference.getString(
                    AppPreference.pendingReviewData,
                  );
                  if (pending.isNotEmpty) {
                    Navigation.popAndPushNamed(Routes.reviewScreen);
                  } else {
                    Navigation.replaceAll(Routes.homeScreen);
                  }
                }
                return;
              }

              bool pendingReviewForBooking = false;
              final pendingReviewRaw = AppPreference.getString(
                AppPreference.pendingReviewData,
              );
              if (pendingReviewRaw.isNotEmpty) {
                try {
                  final pending = (jsonDecode(pendingReviewRaw) as Map)
                      .cast<String, dynamic>();
                  pendingReviewForBooking =
                      (pending['bookingId']?.toString().trim() ?? '') ==
                      bookingId;
                } catch (_) {}
              }

              final txn = (data.transsactionId ?? '').toString().trim();
              if (txn.isNotEmpty) {
                homeController.applyCustomerPaymentTransaction(
                  transactionId: txn,
                  paymentMethod: datashow?.paymentMethod,
                );
              }

              if (pendingReviewForBooking) {
                final route = Get.currentRoute;
                if (route == Routes.cashCollectScreen) {
                  Navigation.popAndPushNamed(Routes.reviewScreen);
                } else if (route != Routes.reviewScreen &&
                    route != Routes.tripConfirmationScreen) {
                  Navigation.pushNamed(Routes.reviewScreen);
                }
                LogUtils.printAction(
                  "RIDE_REDIRECT → pending review restore bookingId: $bookingId",
                );
                return;
              }

              final route = Get.currentRoute;
              if (route == Routes.cashCollectScreen ||
                  route == Routes.reviewScreen ||
                  route == Routes.tripConfirmationScreen) {
                return;
              }

              homeController.statusData(
                statusNo: RideStatus.completed.code,
                bookingId: bookingId,
                data: data.completeTrip,
                redirectProfile: true,
                profileCome: true,
              );
            }
          } catch (e, st) {
            LogUtils.printError("ERROR ON REDIRECT ::$e, $st");
          }
        } else if (rideRedirect &&
            AppPreference.getString(
              AppPreference.activeBookingId,
            ).trim().isNotEmpty) {
          try {
            final homeController = Get.find<HomeController>();
            final activeId = AppPreference.getString(
              AppPreference.activeBookingId,
            ).trim();
            final showDialog =
                activeId.isNotEmpty &&
                !AppPreference.isRidePostTrip(activeId) &&
                !AppPreference.isRideBookingSettled(activeId);
            homeController.onCustomerCancelledBooking(
              bookingId: activeId,
              navigateHome: true,
              showCancelDialog: showDialog,
              reason: 'profile has no current_ride',
            );
          } catch (_) {}
        }
      },
    );

    handleLoading(false);
  }

  Future<String?> selectDate(DateTime? current) async {
    DateTime now = DateTime.now();
    DateTime? value = await Utils().selectDate(
      lastDate: DateTime(now.year - 18, now.month, now.day - 1),
      firstDate: current,
    );

    if (value != null) {
      return Utils().formatDate(value);
    } else {
      return null;
    }
  }

  void updateOnlineTime(String time) {
    final model = userModel.value;

    var static = model?.statistics;

    userModel.value = model?.copyWith(
      statistics: static?.copyWith(totalTimeOnline: time),
    );
  }

  Future<Map> updateProfile({
    required String name,
    required String dob,
    required String email,
    required String imagePath,
  }) async {
    Map res = {};
    await processApi(
      () => AccountService.updateProfile(
        name: name,
        dob: dob,
        email: email,
        imagePath: imagePath,
      ),
      result: (data) {
        res = data;

        userModel.value = userModel.value?.copyWith(
          email: email,
          name: name,
          dateOfBirth: dob,
          profilePhoto: data['driver']['profile_photo'],
        );

        userModel.refresh();
      },
      loading: handleLoading,
    );

    return res;
  }

  RxBool searchLoading = false.obs;
  RxList<PlaceSuggestion> searchList = <PlaceSuggestion>[].obs;
  final PlacesSearchSession _placesSession = PlacesSearchSession();

  /// Incremented per search so a slow, older response can't overwrite the
  /// results of a newer one.
  int _searchRequestId = 0;

  Future<void> searchPlace(String value) async {
    final input = value.trim();
    final requestId = ++_searchRequestId;
    if (input.isEmpty) {
      searchList.clear();
      return;
    }
    try {
      searchLoading(true);
      final results = await PlacesService.autocomplete(
        input: input,
        sessionToken: _placesSession.token,
        near: LocationService().currentUserLatLg.value,
      );
      if (requestId == _searchRequestId) searchList.value = results;
    } catch (e, st) {
      LogUtils.printError("Place search failed: $e, $st");
    } finally {
      if (requestId == _searchRequestId) searchLoading(false);
    }
  }

  RxBool tapLoading = false.obs;

  /// Details of the tapped suggestion, or `null` if the call failed (the
  /// error has already been shown as a snackbar).
  Future<PlaceDetails?> getPlaceDetails(String placeId) async {
    tapLoading(true);
    try {
      final place = await PlacesService.details(
        placeId: placeId,
        sessionToken: _placesSession.token,
      );
      _placesSession.reset();
      return place;
    } catch (e, st) {
      LogUtils.printError("Place details failed: $e, $st");
      return null;
    } finally {
      tapLoading(false);
    }
  }

  Timer? debounce;

  /// Returns the success message (possibly empty), or null on failure;
  /// errors (wrong current password, no password set, …) are shown by the
  /// API layer. The caller shows the success message after closing its page —
  /// `Get.back()` would otherwise dismiss the snackbar instead of the page.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    String? successMessage;
    await processApi(
      () => AccountService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      ),
      result: (data) {
        successMessage = data is Map
            ? '${data['message'] ?? ''}'.trim()
            : '';
      },
      error: (error, stack) {
        LogUtils.printError("CHANGE PASSWORD ERROR ::$error, $stack");
      },
      loading: handleLoading,
    );
    return successMessage;
  }

  Future<Map> userAccountDelete() async {
    Map res = {};
    await processApi(
      () => AccountService.accountDelete(),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );
    return res;
  }

  Future<Map> userAccountLogout() async {
    Map res = {};
    await processApi(
      () => AccountService.accountLogout(),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );
    return res;
  }

  RxList<NotificationList> notificationList = RxList<NotificationList>();

  int notificationPage = 1;
  bool isMoreNotiDataAvailable = true;
  RxBool notiPaginationLoading = false.obs;
  RxBool notificationLoading = false.obs;

  Future<void> getNotificaionList({bool isFirstTime = true}) async {
    if (!isFirstTime && notiPaginationLoading.value) {
      return;
    }
    if (!isFirstTime && !isMoreNotiDataAvailable) {
      return;
    }

    if (isFirstTime) {
      if (notificationList.isEmpty) {
        notificationLoading(true);
      }
      isMoreNotiDataAvailable = true;
      notificationPage = 1;
      notiPaginationLoading(false);
    } else {
      notiPaginationLoading(true);
    }

    await processApi(
      () => AccountService.getNotificationList(page: notificationPage),
      result: (data) {
        final pageItems = data.data?.notifications ?? [];
        final pagination = data.data?.pagination;

        if (isFirstTime) {
          notificationList.assignAll(pageItems);
        } else {
          notificationList.addAll(pageItems);
        }

        if (pagination?.hasMore != null) {
          isMoreNotiDataAvailable = pagination!.hasMore!;
        } else if (pagination?.currentPage != null &&
            pagination?.lastPage != null) {
          isMoreNotiDataAvailable =
              pagination!.currentPage! < pagination.lastPage!;
        } else {
          final perPage = pagination?.perPage ?? 10;
          isMoreNotiDataAvailable = pageItems.length >= perPage;
        }

        if (isMoreNotiDataAvailable) {
          notificationPage = (pagination?.currentPage ?? notificationPage) + 1;
        }
      },
      error: (_, __) {},
    );

    notificationLoading(false);
    notiPaginationLoading(false);
  }

  Rxn<PerformerDataModel> performerModel = Rxn<PerformerDataModel>();
  RxBool performanceLoading = false.obs;

  String get driverAvgRating {
    final performanceRating =
        performerModel.value?.data?.allTimePerformance?.avgRating;
    if (performanceRating != null && performanceRating.isNotEmpty) {
      return performanceRating;
    }

    final statisticsRating = userModel.value?.statistics?.avgRating;
    if (statisticsRating != null && statisticsRating.isNotEmpty) {
      return statisticsRating;
    }

    return userModel.value?.driverProfile?.rating ?? "0";
  }

  void _syncDriverAvgRating(String avgRating) {
    if (avgRating.isEmpty) return;

    final model = userModel.value;
    if (model == null) return;

    userModel.value = model.copyWith(
      statistics: (model.statistics ?? Statistics()).copyWith(
        avgRating: avgRating,
      ),
      driverProfile: model.driverProfile?.copyWith(rating: avgRating),
    );
    AppPreference.setProfileModel(jsonEncode(userModel.value?.toJson()));
  }

  Future<void> refreshDriverRating() => getPerformanceData();

  Future<void> getPerformanceData() async {
    performanceLoading(true);

    await processApi(
      () => AccountService.getPerformancedata(),
      result: (data) {
        performerModel.value = data;
        final avgRating = data.data?.allTimePerformance?.avgRating;
        if (avgRating != null && avgRating.isNotEmpty) {
          _syncDriverAvgRating(avgRating);
        }
      },
    );
    performanceLoading(false);
  }

  RxList<LocationList> locationList = RxList<LocationList>();

  Future<void> addLocation({
    required String title,
    required String address,
    required LatLng latLang,
    required String name,
  }) async {
    await processApi(
      () => AccountService.addLocationData(
        title: title,
        address: address,
        latLang: latLang,
        name: name,
      ),
      result: (data) {
        locationList.add(
          LocationList(
            address: data['data']['address'],
            id: data['data']['id'],
            name: data['data']['name'],
            latitude: data['data']['latitude'],
            longitude: data['data']['longitude'],
            type: data['data']['type'],
            isDefault: data['data']['is_default'],
          ),
        );
        Navigation.popUntilRoute(Routes.saveLocationScreen);
        AppSnackBar.showErrorSnackBar(message: "Location are save");
      },
      loading: handleLoading,
    );
  }

  RxBool locationLoading = false.obs;

  Future<void> getLocationList() async {
    if (locationList.isEmpty) {
      locationLoading(true);
    }
    await processApi(
      () => AccountService.getLocationList(),
      result: (data) {
        locationList.value = data.data ?? [];
      },
    );
    locationLoading(false);
  }

  Rxn<CashCollectedModel> cashPoint = Rxn<CashCollectedModel>();
  RxBool cashPointLoading = false.obs;

  Future<void> getCashPoint({bool isRefresh = false}) async {
    cashPointLoading(true);

    CashCollectedModel? apiData;
    await processApi(
      () => AccountService.getCashCollectionPoint(),
      result: (data) {
        apiData = data;
      },
    );

    if (apiData != null) {
      cashPoint.value = await _filterCashPointsByCurrentLocation(apiData!);
    }
    cashPointLoading(false);
  }

  Future<CashCollectedModel> _filterCashPointsByCurrentLocation(
    CashCollectedModel response,
  ) async {
    final existingData = response.data;
    final currentCity = await LocationService().getCurrentCityName();

    if (currentCity == null || currentCity.isEmpty) {
      return response.copyWith(
        data: existingData?.copyWith(
          cashCollectionPoints: [],
          totalPoints: '0',
        ),
      );
    }

    final filteredPoints = (existingData?.cashCollectionPoints ?? [])
        .where((point) => _matchesCurrentCity(point.cityName, currentCity))
        .toList();

    return response.copyWith(
      data: existingData?.copyWith(
        cashCollectionPoints: filteredPoints,
        totalPoints: filteredPoints.length.toString(),
      ),
    );
  }

  bool _matchesCurrentCity(String? pointCityName, String currentCity) {
    final normalizedCurrent = currentCity.trim().toLowerCase();
    if (normalizedCurrent.isEmpty) return false;

    final normalizedPoint = (pointCityName ?? '').trim().toLowerCase();
    if (normalizedPoint.isEmpty) return false;

    final pointPrimaryCity = normalizedPoint.split(',').first.trim();
    return pointPrimaryCity == normalizedCurrent ||
        normalizedPoint.contains(normalizedCurrent);
  }

  Future<bool> licenplateUpdate({required String licence}) async {
    bool res = false;
    await processApi(
      () => AccountService.licenceUpdate(licence: licence),
      result: (data) {
        res = true;
      },
      loading: handleLoading,
    );

    return res;
  }

  RxMap<String, XFile> userDoc = <String, XFile>{}.obs;

  Future<void> uploadDoc({
    required List<String> imageList,
    required List<String> fileNameList,
  }) async {
    try {
      handleLoading(true);

      await processApi(
        () => AuthService.registerThird(
          imageList: imageList,
          make: "",
          model: "",
          year: "",
          imageFileName: fileNameList,
        ),
        result: (data) async {
          log("DATA:::$data");
          await getUserData();
          userDoc.clear();
        },
      );
    } catch (e) {
    } finally {
      handleLoading(false);
    }
  }

  Rxn<ReferralStatsModel> referralStats = Rxn<ReferralStatsModel>();
  RxBool referralStatsLoading = false.obs;

  Future<void> getReferralStats({bool showLoading = true}) async {
    if (showLoading) {
      referralStatsLoading(true);
    }
    await processApi(
      () => AccountService.getReferralStats(),
      result: (data) {
        referralStats.value = data;
      },
    );
    if (showLoading) {
      referralStatsLoading(false);
    }
  }
}
