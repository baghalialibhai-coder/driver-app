import 'dart:developer';

import 'package:e_taxi/features/trip/models/trip_details_model.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/trip/repositories/trip_service.dart';

class TripController extends GetxController with LoadingMixin, LoadingApiMixin {
  RxList<TripHistory> tripHistoryList = <TripHistory>[].obs;

  @override
  void onInit() {
    // TODO: implement onInit
    super.onInit();
    getTripHistory();
  }

  @override
  void onClose() {
    super.onClose();
  }

  RxBool loading = false.obs;

  RxBool isPagination = false.obs;
  bool moreAvailable = true;
  int pageNo = 1;
  bool _isFetchingTrips = false;
  int _tripRequestId = 0;

  bool get isFetchingTrips => _isFetchingTrips;

  Future<void> getTripHistory({bool isFirst = true}) async {
    if (_isFetchingTrips && !isFirst) return;

    final requestId = ++_tripRequestId;
    final pageToFetch = isFirst ? 1 : pageNo;

    if (isFirst) {
      if (tripHistoryList.isEmpty) {
        loading(true);
      }
      moreAvailable = true;
      isPagination.value = false;
      pageNo = 1;
    } else {
      isPagination.value = true;
    }

    _isFetchingTrips = true;
    try {
      await processApi(
        () => TripService.getTripList(pageToFetch),
        result: (data) {
          if (requestId != _tripRequestId) return;

          final trips = data.data?.tripHistory ?? [];
          if (isFirst) {
            tripHistoryList.value = trips;
            pageNo = 2;
          } else {
            final existingIds = tripHistoryList
                .map((trip) => trip.tripInfo?.id)
                .whereType<String>()
                .toSet();
            final uniqueTrips = trips.where((trip) {
              final id = trip.tripInfo?.id;
              return id == null || !existingIds.contains(id);
            }).toList();
            tripHistoryList.addAll(uniqueTrips);
            pageNo = pageToFetch + 1;
          }

          moreAvailable = trips.length == 10;
        },
      );
    } finally {
      if (requestId == _tripRequestId) {
        _isFetchingTrips = false;
        loading(false);
        isPagination(false);
      }
    }
  }

  Future<void> refundReqSend({
    required String bookingId,
    required String reason,
    required String des,
    required int index,
  }) async {
    if (index < 0 || index >= tripHistoryList.length) return;

    final trip = tripHistoryList[index];
    if (!Utils.isPaymentStatusSettled(trip.tripInfo?.paymentStatus)) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.refundRequiresPaidTrip.tr,
        isError: true,
      );
      return;
    }

    await processApi(
      () => TripService.refundRequest(
        bookingId: bookingId,
        reason: reason,
        des: des,
      ),
      result: (data) {
        log("DATA:::::$data");
        tripHistoryList[index].refundStatus = data['refund_request']['status'];
        tripHistoryList.refresh();
        handleLoading(false);
        Get.back();
        AppSnackBar.showErrorSnackBar(message: data['message']);
      },
      loading: handleLoading,
    );
  }
}
