import 'dart:async';

import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/features/auth/models/ride_type_list_model.dart';
import 'package:e_taxi/features/auth/repositories/auth_service.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/models/place_model.dart';
import 'package:e_taxi/commons/repositories/places_service.dart';
import 'package:e_taxi/features/auth/models/req_doc_model.dart';

class RegisterController extends GetxController
    with LoadingMixin, LoadingApiMixin {
  Timer? debounce;

  void closeDebounce() {
    if (debounce?.isActive ?? false) debounce?.cancel();
  }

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
      );
      if (requestId == _searchRequestId) searchList.value = results;
    } catch (e, st) {
      LogUtils.printError("Place search failed: $e, $st");
    } finally {
      if (requestId == _searchRequestId) searchLoading(false);
    }
  }

  RxMap selectedAddress = {}.obs;

  Map tempAddress = {};
  String inPlace = "";

  Future<void> getPlaceDetails(String placeId, String inPlace) async {
    this.inPlace = inPlace;
    selectedAddress.value = {};
    selectedIndx.value = 1;

    handleLoading(true);
    try {
      final place = await PlacesService.details(
        placeId: placeId,
        sessionToken: _placesSession.token,
      );
      _placesSession.reset();
      tempAddress = {
        "name": place.name,
        "formatted_address": place.formattedAddress,
      };
      await checkService(place.latitude, place.longitude);
    } catch (e, st) {
      selectedIndx.value = 0;
      LogUtils.printError("Place details failed: $e, $st");
    } finally {
      handleLoading(false);
    }
  }

  RxInt selectedIndx = 0.obs;

  Future<bool> checkService(
    double lat,
    double long, {
    bool isDeviceLocation = false,
  }) async {
    bool isload = false;
    await processApi(
      () async {
        return await AuthService.registerZero(lat: lat, long: long);
      },
      result: (data) {
        isload = true;
        LogUtils.printAction("data $data");

        selectedAddress.value = tempAddress;
        if (isDeviceLocation) {
          tempAddress = LocationService().locationSelect;
        }
      },
      error: (error, stack) {
        if (isDeviceLocation) {
          tempAddress = LocationService().locationSelect;
        }
        selectedIndx.value = 2;
      },
      loading: handleLoading,
    );
    return isload;
  }

  RxBool searchLoading = false.obs;

  Rx<XFile?> profileImage = Rxn<XFile>();

  Future<void> getProfileImage() async {
    var image = await Utils().getImage();
    if (image != null) {
      profileImage.value = image;
    }
  }

  Future<String?> selectDate() async {
    DateTime now = DateTime.now();
    DateTime? value = await Utils().selectDate(
      lastDate: DateTime(now.year - 18, now.month, now.day - 1),
    );

    if (value != null) {
      return Utils().formatDate(value);
    } else {
      return null;
    }
  }

  Future<void> profileDateUpload({
    required String name,
    required String phone,
    required String dob,
    String email = "",
    String referCode = "",
    String password = "",
    required String countryCode,
  }) async {
    processApi(
      () => AuthService.registerFirst(
        countryCode: countryCode,
        phone: phone,
        dob: dob,
        name: name,
        email: email,
        imagePath: profileImage.value?.path ?? "",
        referCode: referCode,
        password: password,
      ),
      result: (data) {
        LogUtils.printAction("DATA:::::::${data}");
        Navigation.pushNamed(Routes.vehicleSetupScreen);
        AppPreference.setInt(
          AppPreference.userStep,
          RegistrationStep.vehicle.value,
        );
      },

      loading: handleLoading,
    );
  }

  Future<void> vehicleDateUpload({
    required int rideType,
    required String noPlate,
  }) async {
    processApi(
      () => AuthService.registerSecound(rideType: rideType, noPlate: noPlate),
      result: (data) {
        AppPreference.setInt(
          AppPreference.userStep,
          RegistrationStep.document.value,
        );

        Navigation.pushNamed(Routes.documentScreen);
      },
      loading: handleLoading,
      error: (error, stack) {
        LogUtils.printError("ERROR ::$error, $stack");
      },
    );
  }

  Future<void> documentUpload({
    required List<String> imageList,
    required String make,
    required String model,
    required String year,
    required List<String> fileNameList,
  }) async {
    processApi(
      () => AuthService.registerThird(
        imageList: imageList,
        make: make,
        model: model,
        year: year,
        imageFileName: fileNameList,
      ),
      result: (data) {
        docUpload = true;
        if (govDocUpload) {
          Navigation.replaceAll(Routes.accountReview);
          AppPreference.setInt(
            AppPreference.userStep,
            RegistrationStep.home.value,
          );
        } else {
          AppSnackBar.showErrorSnackBar(message: AppString.uploadGovDocs.tr);
        }
      },
      loading: handleLoading,
    );
  }

  bool govDocUpload = false;
  bool docUpload = false;

  Future<bool> govIdUpload(List<String> imageList) async {
    bool res = false;
    await processApi(
      () => AuthService.registerGovIdUpload(imageList: imageList),
      result: (data) {
        govDocUpload = true;
        if (docUpload) {
          Navigation.replaceAll(Routes.accountReview);
          AppPreference.setInt(
            AppPreference.userStep,
            RegistrationStep.home.value,
          );
        } else {
          res = true;
        }
      },
      loading: handleLoading,
    );
    return res;
  }

  RxList<RideType> rideTypeList = <RideType>[].obs;

  Future<void> getRideTypeList() async {
    processApi(
      () => AuthService.getRideTypeList(),
      result: (data) {
        rideTypeList.value = data.data?.rideTypes ?? [];
      },
    );
  }

  Rxn<RequiredDocModel> reqDocList = Rxn<RequiredDocModel>();
  RxBool reqDocLoading = true.obs;
  Map<String, List<Document>> requiredMap = {};

  Future<void> getDocList() async {
    reqDocLoading(true);
    await processApi(
      () => AuthService.getRequiredDoc(),
      result: (data) {
        reqDocList.value = data;
        for (Document doc in data.data?.documents ?? []) {
          if (doc.isRequired == true) {
            final type = doc.type;
            if (!requiredMap.containsKey(type)) {
              requiredMap[type ?? ""] = [];
            }
            requiredMap[type]!.add(doc);
          }
        }
        reqDocLoading(false);
      },
      error: (error, stack) {
        reqDocLoading(false);
      },
    );
  }

  Rx<XFile?> docFront = Rxn<XFile>();
  Rx<XFile?> docBack = Rxn<XFile>();
}
