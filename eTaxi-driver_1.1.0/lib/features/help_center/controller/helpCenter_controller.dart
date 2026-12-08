import 'dart:developer';

import 'package:e_taxi/features/help_center/models/support_model.dart';
import 'package:e_taxi/features/help_center/models/ticket_support_model.dart';
import 'package:e_taxi/features/help_center/repositories/hepcenter_service.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/help_center/models/emergency_model.dart';

class HelpCenterController extends GetxController
    with LoadingApiMixin, LoadingMixin {
  static const List<String> _categoryKeys = [
    AppString.rideIssues,
    AppString.paymentAndWallet,
    AppString.promotionAndOffers,
    AppString.appTroublehooting,
  ];

  static const List<String> _categoryDescriptionKeys = [
    AppString.acceptRideTracking,
    AppString.addFundRefund,
    AppString.howToApplyPromo,
    AppString.fixingCrashes,
  ];

  RxList<Contact> contactList = <Contact>[].obs;

  @override
  void onInit() {
    // TODO: implement onInit
    super.onInit();
    getEmergencyContact();
    getContactSupport();
  }

  Future<void> getEmergencyContact() async {
    if (contactList.isNotEmpty) {
      return;
    }
    await processApi(
      () => HelpCenterService.getEmergency(),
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
    LogUtils.printAction(
      '[EMERGENCY_CONTACT] add requested name=$name phone=$phone',
    );
    await processApi(
      () => HelpCenterService.addEmergency(name: name, phone: phone),
      result: (data) {
        res = data;
        LogUtils.printSuccess('[EMERGENCY_CONTACT] add success response=$data');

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
      error: (error, stack) {
        final message = error?.toString() ?? 'Unknown add emergency error';
        LogUtils.printError(
          '[EMERGENCY_CONTACT] add failed error=$message stack=$stack',
        );
        res = {'message': message};
      },
      loading: handleLoading,
    );

    return res;
  }

  Future<Map> deleteEmergency(int id, int index) async {
    Map res = {};
    await processApi(
      () => HelpCenterService.deleteEmergency(id),
      result: (data) {
        res = data;
        contactList.removeAt(index);
      },
      loading: handleLoading,
    );
    return res;
  }

  RxBool supportLoading = false.obs;
  Rxn<SupportModel> supportModel = Rxn<SupportModel>();
  String? _lastSupportLocale;

  Future<void> getContactSupport({bool forceRefresh = false}) async {
    final locale = Constants.currentLanguageCode;
    if (!forceRefresh &&
        _lastSupportLocale == locale &&
        supportModel.value != null) {
      return;
    }

    supportLoading(true);
    await processApi(
      () => HelpCenterService.contactSupport(),
      result: (data) {
        supportModel.value = data;
        _lastSupportLocale = locale;
      },
    );
    supportLoading(false);
  }

  Category? categoryById(String? id) {
    if (id == null || id.isEmpty) return null;
    final categories = supportModel.value?.data?.categories;
    if (categories == null) return null;

    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  int getCategoryIndex(String? title) {
    if (title == null || title.isEmpty) return -1;

    final exactIndex = _categoryKeys.indexOf(title);
    if (exactIndex >= 0) return exactIndex;

    for (var i = 0; i < _categoryKeys.length; i++) {
      if (_categoryKeys[i].tr == title) return i;
    }

    final normalized = title.toLowerCase();
    if (normalized.contains('ride')) return 0;
    if (normalized.contains('payment') || normalized.contains('wallet')) {
      return 1;
    }
    if (normalized.contains('promo') || normalized.contains('offer')) {
      return 2;
    }
    if (normalized.contains('app')) return 3;
    return -1;
  }

  String localizedCategoryTitle(String? title) {
    final index = getCategoryIndex(title);
    if (index >= 0) return _categoryKeys[index].tr;
    return title ?? '';
  }

  String localizedCategoryDescription(String? title, String? description) {
    final index = getCategoryIndex(title);
    if (index >= 0) return _categoryDescriptionKeys[index].tr;
    return description ?? '';
  }

  String localizedTopicTitle(Topic topic) {
    final localized = _localizedField(topic.rawJson, 'title');
    if (localized.isNotEmpty) return localized;
    return topic.title ?? '';
  }

  String localizedTopicDescription(Topic topic) {
    final localized = _localizedField(topic.rawJson, 'description');
    if (localized.isNotEmpty) return localized;
    return topic.description ?? '';
  }

  String localizedTicketStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'closed':
        return AppString.ticketClosed.tr;
      case 'resolved':
        return AppString.ticketResolved.tr;
      case 'open':
        return AppString.ticketOpen.tr;
      case 'pending':
        return AppString.pending.tr;
      default:
        return status ?? '';
    }
  }

  String formatFaqQuestion(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed.endsWith('?') ? trimmed : '$trimmed?';
  }

  String _localizedField(Map<String, dynamic>? json, String field) {
    if (json == null) return '';

    final locale = Constants.currentLanguageCode;
    final localeVariants = _localeVariants(locale);

    for (final variant in localeVariants) {
      final directKey = json['${field}_$variant'];
      if (_hasText(directKey)) return directKey.toString().trim();
    }

    final fieldValue = json[field];
    if (fieldValue is Map) {
      for (final variant in localeVariants) {
        final localized = fieldValue[variant];
        if (_hasText(localized)) return localized.toString().trim();
      }
      final englishValue = fieldValue[Constants.defaultLanguageCode];
      if (_hasText(englishValue)) return englishValue.toString().trim();
    }

    final translations = json['translations'];
    if (translations is List) {
      for (final item in translations) {
        if (item is! Map) continue;
        final itemLocale = item['locale']?.toString();
        if (itemLocale == null ||
            !_localeVariants(itemLocale).any(localeVariants.contains)) {
          continue;
        }
        final value = item[field];
        if (_hasText(value)) return value.toString().trim();
      }
    }

    final localizedMap = json['${field}_translations'];
    if (localizedMap is Map) {
      for (final variant in localeVariants) {
        final localized = localizedMap[variant];
        if (_hasText(localized)) return localized.toString().trim();
      }
    }

    if (_hasText(fieldValue) && fieldValue is! Map) {
      return fieldValue.toString().trim();
    }

    return '';
  }

  List<String> _localeVariants(String locale) {
    final normalized = locale.replaceAll('-', '_');
    final parts = normalized.split('_');
    final languageCode = parts.first;
    return {
      locale,
      normalized,
      languageCode,
      if (parts.length > 1) '${languageCode}_${parts[1]}',
    }.where((value) => value.isNotEmpty).toList();
  }

  bool _hasText(dynamic value) =>
      value != null && value.toString().trim().isNotEmpty;

  Rxn<TicketSupportModel> ticketSupportModel = Rxn<TicketSupportModel>();
  RxBool ticketLoading = false.obs;

  Future getTicketDetails({required String id}) async {
    ticketLoading(true);
    ticketSupportModel.value = null;

    await processApi(
      () => HelpCenterService.getSupportDetails(id),
      result: (data) {
        ticketSupportModel.value = data;
      },
    );
    ticketLoading(false);
  }

  Future supportDocUpdate({
    required String id,
    required int index,
    required String imagePath,
    required int idAttechment,
  }) async {
    Map map = {};
    await processApi(
      () => HelpCenterService.supportDocumentUpdate(
        id: id,
        index: idAttechment,
        imageList: [imagePath],
      ),
      result: (data) {
        map = data;
        log("DATA GET ::::${data}");
        ticketSupportModel.value?.data?.attachments?[index].imageUrl =
            data['data']['attachment']['image_url'];
        ticketSupportModel.refresh();
      },
      loading: handleLoading,
    );

    AppSnackBar.showErrorSnackBar(message: map['message']);
  }

  Future supportDocDelete({
    required String id,
    required int index,
    required int idAttechment,
  }) async {
    Map res = {};
    await processApi(
      () => HelpCenterService.supportDocDelete(id: id, index: idAttechment),
      result: (data) {
        res = data;
        ticketSupportModel.value?.data?.attachments?.removeAt(index);
        ticketSupportModel.refresh();
      },
      loading: handleLoading,
    );

    Get.back();

    AppSnackBar.showErrorSnackBar(message: res['message']);
  }

  Future<Map> raiseTicket({
    required String title,
    required String des,
    required List<String> imagePath,
  }) async {
    LogUtils.printAction(">>>>>$des");
    Map res = {};
    await processApi(
      () => HelpCenterService.raiseTicket(
        title: title,
        des: des,
        imagePath: imagePath,
      ),
      result: (data) {
        res = data;

        log("_______$data");
      },
      error: (error, stack) {
        LogUtils.printError("asd:::::$error$stack");
      },
      loading: handleLoading,
    );
    return res;
  }
}
