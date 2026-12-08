import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/features/trip_activity/repositories/trip_service.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/trip_activity/models/trip_activity_model.dart';

class TripController extends GetxController with LoadingApiMixin, LoadingMixin {
  Rx<TripActivityModel> todayTripModel = TripActivityModel().obs;
  int page = 1;
  RxBool todayPaginationLoading = false.obs;
  RxBool todayTripLoading = false.obs;
  bool isMoreTodayAvailable = true;

  Future<void> getTodayTrip({bool isFirstTime = true}) async {
    if (todayPaginationLoading.value && isFirstTime == false) {
      return;
    }

    if (isFirstTime) {
      page = 1;
      isMoreTodayAvailable = true;
      todayTripLoading(true);
    } else {
      todayPaginationLoading(true);
    }
    Map<String, dynamic> query = {"period": "today", "page": page};

    if (todayFilterOn.value) {
      if (todayTripTypeF.value != -1) {
        if (todayTripTypeF.value == 0) {
          query['status'] = _tripType[todayTripTypeF.value];
        } else {
          query['cancelled_by'] = _tripType[todayTripTypeF.value];
          query['status'] = RideStatus.cancelled.aliases.first;
        }
      }
      if (todayAmountF.value != -1) {
        query['amount_min'] = todayAmountF.value != 4
            ? _amount[todayAmountF.value].split("-").first
            : todayMinAmountF;
        query['amount_max'] = todayAmountF.value != 4
            ? _amount[todayAmountF.value].split("-").last
            : todayMaxAmountF;
      }
      if (todayDistanceF.value != -1) {
        query['distance_min'] = _distance[todayDistanceF.value]
            .split("-")
            .first;
        query['distance_max'] = _distance[todayDistanceF.value].split("-").last;
      }
    }

    await processApi(
      () => TripService.getTripList(query),
      result: (data) {
        final shouldFilterByPayment =
            todayFilterOn.value && todayPaymentModeF.value != -1;
        final filteredTrips = shouldFilterByPayment
            ? _filterTripsByPaymentMode(
                data.data?.trips ?? [],
                todayPaymentModeF.value,
              )
            : data.data?.trips ?? [];

        if (isFirstTime) {
          todayTripModel.value = data;
          todayTripModel.value.data?.trips = filteredTrips;

          if ((todayTripModel.value.data?.summary?.totalOnlineHours ?? "")
              .isNotEmpty) {
            Get.find<AccountController>().updateOnlineTime(
              todayTripModel.value.data?.summary?.totalOnlineHours ?? "",
            );
          }
        } else {
          (todayTripModel.value.data?.trips ?? []).addAll(filteredTrips);
        }
        todayTripModel.value.data?.summary = data.data?.summary;

        if ((data.data?.trips ?? []).length != 10) {
          isMoreTodayAvailable = false;
        }
        page++;

        todayTripModel.refresh();
      },
    );

    todayTripLoading(false);
    todayPaginationLoading(false);
  }


  Rx<TripActivityModel> weeklyTripModel = TripActivityModel().obs;
  int pageWeekly = 1;
  RxBool weeklyPaginationLoading = false.obs;
  RxBool weeklyTripLoading = false.obs;
  bool weeklyMoreAvailable = true;

  Future<void> getWeekTrip({bool isFirstTime = true}) async {
    if (weeklyPaginationLoading.value && isFirstTime == false) {
      return;
    }

    if (isFirstTime) {
      pageWeekly = 1;

      weeklyMoreAvailable = true;
      weeklyTripLoading(true);
    } else {
      weeklyPaginationLoading(true);
    }

    Map<String, dynamic> query = {"period": "weekly", "page": pageWeekly};

    if (weeklyFilterOn.value) {
      if (weeklyDateF.value != -1) {
        query['date_from'] = weeklyDateF.value != 3
            ? Utils().dateSendServer1(
                _date[weeklyDateF.value].split("@@").first,
              )
            : weeklyStartDateF.value;
        query['date_to'] = weeklyDateF.value != 3
            ? Utils().dateSendServer1(_date[weeklyDateF.value].split("@@").last)
            : weeklyEndDateF.value;
      }

      if (weeklyTripTypeF.value != -1) {
        if (weeklyTripTypeF.value == 0) {
          query['status'] = _tripType[weeklyTripTypeF.value];
        } else {
          query['cancelled_by'] = _tripType[weeklyTripTypeF.value];
          query['status'] = RideStatus.cancelled.aliases.first;
        }
      }
      if (weeklyAmountF.value != -1) {
        query['amount_min'] = weeklyAmountF.value != 4
            ? _amount[weeklyAmountF.value].split("-").first
            : weeklyMinAmountF;
        query['amount_max'] = weeklyAmountF.value != 4
            ? _amount[weeklyAmountF.value].split("-").last
            : weeklyMaxAmountF;
      }
      if (weeklyDistanceF.value != -1) {
        query['distance_min'] = _distance[weeklyDistanceF.value]
            .split("-")
            .first;
        query['distance_max'] = _distance[weeklyDistanceF.value]
            .split("-")
            .last;
      }
    }

    await processApi(
      () => TripService.getTripList(query),
      result: (data) {
        final shouldFilterByPayment =
            weeklyFilterOn.value && weeklyPaymentModeF.value != -1;
        final filteredTrips = shouldFilterByPayment
            ? _filterTripsByPaymentMode(
                data.data?.trips ?? [],
                weeklyPaymentModeF.value,
              )
            : data.data?.trips ?? [];

        if (isFirstTime) {
          weeklyTripModel.value = data;
          weeklyTripModel.value.data?.trips = filteredTrips;
        } else {
          (weeklyTripModel.value.data?.trips ?? []).addAll(filteredTrips);
        }

        weeklyTripModel.value.data?.summary = data.data?.summary;
        if ((data.data?.trips ?? []).length != 10) {
          weeklyMoreAvailable = false;
        }
        pageWeekly++;

        weeklyTripModel.refresh();
      },
    );
    weeklyPaginationLoading(false);
    weeklyTripLoading(false);
  }

  List<String> _tripType = [RideStatus.completed.aliases.first, 'driver', 'user'];
  List<String> _todayPayment = ['cash', 'wallet', 'online'];

  static const Set<String> _onlinePaymentMethods = {
    'online',
    'razorpay',
    'stripe',
    'card',
    'upi',
    'netbanking',
    'paypal',
  };

  List<Trip> _filterTripsByPaymentMode(List<Trip> trips, int paymentModeIndex) {
    if (paymentModeIndex == -1) {
      return trips;
    }

    final paymentFilter = _todayPayment[paymentModeIndex];
    return trips
        .where((trip) => _tripMatchesPaymentMode(trip, paymentFilter))
        .toList();
  }

  bool _tripMatchesPaymentMode(Trip trip, String paymentFilter) {
    final method = _tripPaymentValue(trip);

    switch (paymentFilter) {
      case 'cash':
        return _isCashPayment(method, trip);
      case 'wallet':
        return _isWalletPayment(method, trip);
      case 'online':
        return _isOnlinePayment(method, trip);
      default:
        return method == paymentFilter;
    }
  }

  String _tripPaymentValue(Trip trip) {
    return (trip.paymentMethod ?? trip.paymentMode ?? trip.paymentMethodLabel ?? '')
        .toLowerCase()
        .trim();
  }

  bool _hasPositiveAmount(String? amount) {
    final value = double.tryParse(amount ?? '') ?? 0;
    return value > 0;
  }

  bool _containsAny(String value, List<String> keywords) {
    return keywords.any((keyword) => value.contains(keyword));
  }

  bool _isCashPayment(String method, Trip trip) {
    if (_containsAny(method, ['cash'])) {
      return true;
    }
    return _hasPositiveAmount(trip.cashAmount) &&
        !_hasPositiveAmount(trip.onlinePaidAmount);
  }

  bool _isWalletPayment(String method, Trip trip) {
    if (_containsAny(method, ['wallet'])) {
      return true;
    }
    return _hasPositiveAmount(trip.walletAmount) &&
        !_hasPositiveAmount(trip.onlinePaidAmount) &&
        !_hasPositiveAmount(trip.cashAmount);
  }

  bool _isOnlinePayment(String method, Trip trip) {
    if (_isCashPayment(method, trip) || _isWalletPayment(method, trip)) {
      return false;
    }

    if (_hasPositiveAmount(trip.onlinePaidAmount)) {
      return true;
    }

    if (method.isEmpty) {
      return false;
    }

    return _containsAny(method, _onlinePaymentMethods.toList()) ||
        _containsAny(
          (trip.paymentMethodLabel ?? '').toLowerCase(),
          ['online', 'razorpay', 'stripe', 'card', 'upi', 'netbanking'],
        );
  }
  List<String> _amount = ['0-25', '25-50', '50-100', '100-'];
  List<String> _distance = ['0-5', '5-10', '10-15', '15-'];

  List<String> _date = [
    "${DateTime(DateTime.now().year, DateTime.now().month, 1)}@@${DateTime.now()}",
    "${DateTime.now().subtract(Duration(days: 30))}@@${DateTime.now()}",
    "${DateTime.now().subtract(Duration(days: 90))}@@${DateTime.now()}",
  ];
  RxInt todayTripTypeF = (-1).obs;
  RxInt todayPaymentModeF = (-1).obs;
  RxInt todayAmountF = (-1).obs;
  RxInt todayDistanceF = (-1).obs;
  RxString todayStartDate = "".obs;
  RxString todayEndDate = "".obs;
  RxBool todayFilterOn = false.obs;
  String todayMinAmountF = "";
  String todayMaxAmountF = "";

  void clearTodayFilter() {
    todayTripTypeF.value = -1;
    todayPaymentModeF.value = -1;
    todayAmountF.value = -1;
    todayDistanceF.value = -1;
    todayStartDate.value = "";
    todayEndDate.value = "";
    todayFilterOn.value = false;
    todayMinAmountF = "";
    todayMaxAmountF = "";
  }


  RxString weeklyStartDateF = "".obs;
  RxString weeklyEndDateF = "".obs;
  RxInt weeklyTripTypeF = (-1).obs;
  RxInt weeklyPaymentModeF = (-1).obs;
  RxInt weeklyAmountF = (-1).obs;
  String weeklyMinAmountF = '';
  String weeklyMaxAmountF = '';
  RxInt weeklyDistanceF = (-1).obs;
  RxInt weeklyDateF = (-1).obs;
  RxBool weeklyFilterOn = false.obs;

  void clearWeeklyFilter() {
    weeklyStartDateF.value = "";
    weeklyEndDateF.value = "";
    weeklyTripTypeF.value = -1;
    weeklyPaymentModeF.value = -1;
    weeklyAmountF.value = -1;
    weeklyMinAmountF = '';
    weeklyMaxAmountF = '';
    weeklyDistanceF.value = -1;
    weeklyDateF.value = -1;
    weeklyFilterOn.value = false;
  }

  Future<Map> tripSupportTicket({
    required List<String> imageList,
    required String bookingId,
    required String msg,
    required String subject,
  }) async {
    Map res = {};

    await processApi(
      () => TripService.tripSupport(
        imageList: imageList,
        bookingId: bookingId,
        msg: msg,
        subject: subject,
      ),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );

    return res;
  }
}
