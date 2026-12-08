import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';

class Utils with LoadingMixin {
  static void hideKeyboardInApp(BuildContext context) {
    var currentFocus = FocusScope.of(context);
    if (!currentFocus.hasPrimaryFocus && currentFocus.focusedChild != null) {
      FocusManager.instance.primaryFocus!.unfocus();
    }
  }

  static String urlWithSavedLanguage(String url) {
    final code = AppPreference.getLanguage().trim();
    if (code.isEmpty) return url;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      return url.contains('?') ? '$url&code=$code' : '$url?code=$code';
    }
    final params = Map<String, String>.from(uri.queryParameters);
    params['code'] = code;
    return uri.replace(queryParameters: params).toString();
  }

  Utils._();

  static final Utils _internal = Utils._();

  factory Utils() => _internal;

  static const double mapVehicleIconLogicalSize = 45;

  static String resolveImageUrl(String? image) {
    if (image == null || image.trim().isEmpty) return "";
    final trimmed = image.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final path = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    return "${ApiConstants.domain}/storage/$path";
  }

  BitmapDescriptor? customIcon;
  BitmapDescriptor? carIcon;

  Completer<void>? _markersCompleter;

  Future<void> ensureMapMarkersReady() async {
    if (customIcon != null && carIcon != null) return;
    if (_markersCompleter != null) return _markersCompleter!.future;

    _markersCompleter = Completer<void>();
    try {
      final futures = <Future<void>>[];
      if (customIcon == null) futures.add(setCurrentMarker());
      if (carIcon == null) futures.add(setCarMarker());
      if (futures.isNotEmpty) {
        await Future.wait(futures);
      }
      _markersCompleter!.complete();
    } catch (error, stackTrace) {
      _markersCompleter!.completeError(error, stackTrace);
      _markersCompleter = null;
      rethrow;
    }
  }

  double _devicePixelRatio() {
    final context = Get.context;
    if (context != null) {
      return MediaQuery.devicePixelRatioOf(context);
    }
    return WidgetsBinding
        .instance
        .platformDispatcher
        .views
        .first
        .devicePixelRatio;
  }

  Future<void> setCurrentMarker() async {
    customIcon = await getMarkerIcon(ImagesAsset.userLocation);
  }

  Future<void> setCarMarker() async {
    carIcon = await getMarkerIcon(IconAsset.carSvg);
  }

  Future<BitmapDescriptor> _codecToBitmapDescriptor(
    ui.Codec codec, {
    double logicalSize = mapVehicleIconLogicalSize,
  }) async {
    final ui.FrameInfo fi = await codec.getNextFrame();
    final Uint8List bytes = (await fi.image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    return BitmapDescriptor.bytes(
      bytes,
      width: logicalSize,
      height: logicalSize,
    );
  }

  Future<BitmapDescriptor> getMarkerIcon(
    String path, {
    double logicalSize = mapVehicleIconLogicalSize,
  }) async {
    if (path.endsWith('.svg')) {
      return _svgToBitmapDescriptor(
        SvgAssetLoader(path),
        logicalSize: logicalSize,
      );
    }
    final double dpr = _devicePixelRatio();
    final ByteData data = await rootBundle.load(path);
    final ui.Codec codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: (logicalSize * dpr).round(),
    );
    return _codecToBitmapDescriptor(codec, logicalSize: logicalSize);
  }

  Future<XFile?> getImage({ImageSource source = ImageSource.gallery}) async {
    return await ImagePicker().pickImage(source: source, imageQuality: 40);
  }

  Future<BitmapDescriptor?> _getMarkerIconFromUrl(String path) async {
    const double logicalSize = mapVehicleIconLogicalSize;
    final double dpr = _devicePixelRatio();

    final response = await http.get(Uri.parse(path));
    if (response.statusCode != 200) {
      throw Exception('Failed to load image from $path');
    }

    final ui.Codec codec = await ui.instantiateImageCodec(
      response.bodyBytes,
      targetWidth: (logicalSize * dpr).round(),
    );
    return _codecToBitmapDescriptor(codec, logicalSize: logicalSize);
  }

  Future<BitmapDescriptor> _svgToBitmapDescriptor(
    SvgLoader loader, {
    double logicalSize = mapVehicleIconLogicalSize,
  }) async {
    final PictureInfo pictureInfo = await vg.loadPicture(loader, null);

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);

    final double dpr = _devicePixelRatio();

    canvas.scale(
      logicalSize * dpr / pictureInfo.size.width,
      logicalSize * dpr / pictureInfo.size.height,
    );

    canvas.drawPicture(pictureInfo.picture);

    final ui.Picture scaledPicture = recorder.endRecording();
    pictureInfo.picture.dispose();

    final ui.Image image = await scaledPicture.toImage(
      (logicalSize * dpr).round(),
      (logicalSize * dpr).round(),
    );
    scaledPicture.dispose();

    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();

    return BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: logicalSize,
      height: logicalSize,
    );
  }

  Future<BitmapDescriptor?> _svgNetworkToBitmapDescriptor(
    String svgUrl, {
    double logicalSize = mapVehicleIconLogicalSize,
  }) async {
    try {
      final response = await http.get(Uri.parse(svgUrl));
      if (response.statusCode != 200) {
        throw Exception('Failed to load SVG from $svgUrl');
      }
      return await _svgToBitmapDescriptor(
        SvgStringLoader(response.body),
        logicalSize: logicalSize,
      );
    } catch (e) {
      return null;
    }
  }

  Future<BitmapDescriptor?> markerUrlToSet(String url) async {
    if (url.contains(".svg")) {
      return _svgNetworkToBitmapDescriptor(url);
    } else {
      return _getMarkerIconFromUrl(url);
    }
  }

  Future selectDate({DateTime? firstDate, DateTime? lastDate}) async {
    return await showDatePicker(
      context: Get.context!,
      firstDate: DateTime(1900),
      lastDate: lastDate ?? DateTime.now(),
      currentDate: firstDate ?? DateTime.now(),
    );
  }

  String formatDate(DateTime date) {
    return DateFormat('dd/MM/yyyy').format(date);
  }

  String dateSendServer(String date) {
    final parsedDate = DateFormat("dd/MM/yyyy").parse(date);
    return DateFormat('yyyy-MM-dd').format(parsedDate);
  }

  String dateSendServer1(String dates) {
    final date = DateTime.parse(dates);
    return DateFormat('yyyy-MM-dd').format(date);
  }

  String serverToShow(String date) {
    if (date.isEmpty) return "";
    final parsedDate = DateFormat("yyyy-MM-dd").parse(date);
    return DateFormat('dd/MM/yyyy').format(parsedDate);
  }

  DateTime? stringToDateTime(String date) {
    if (date.isEmpty) return null;
    return DateFormat("dd/MM/yyyy").parse(date);
  }

  DateTime? calenderDate(String date) {
    if (date.isEmpty) return null;
    return DateTime.parse(date);
  }

  String convertFullTime(String dateStr) {
    if (dateStr.isEmpty) {
      return "";
    }
    try {
      DateTime dateTime = DateTime.parse(dateStr).toLocal();
      return DateFormat("dd MMM yyyy, h:mm a").format(dateTime);
    } catch (e) {
      return dateStr;
    }
  }

  List<String> getString(String address) {
    List<String> data = ['', ''];

    if (address.isNotEmpty) {
      int commaIndex = address.indexOf(',');
      if (commaIndex != -1) {
        data[0] = address.substring(0, commaIndex).trim();
        data[1] = address.substring(commaIndex + 1).trim();
      } else {
        data[0] = address.trim();
        data[1] = "";
      }
    }

    return data;
  }

  String serverDesDate(DateTime time) {
    return DateFormat("yyyy-MM-dd").format(time);
  }

  Future<void> launchDialer(String phoneNumber) async {
    final Uri uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      throw 'Could not launch dialer for $phoneNumber';
    }
  }

  String dateMonth(DateTime date) {
    return DateFormat("d MMM").format(date);
  }

  bool checkPlatForm = Platform.isAndroid;

  String dateMonthWeek(int a) {
    DateTime now = DateTime.now().subtract(Duration(days: 7 * a));

    DateTime from = now.subtract(Duration(days: now.weekday - 1));
    DateTime to = now.add(Duration(days: DateTime.daysPerWeek - now.weekday));
    return "${Utils().dateMonth(from)} - ${Utils().dateMonth(to)}";
  }

  Map<String, String> getWeekRange(int week) {
    DateTime currentWeekStart = DateTime.now().subtract(
      Duration(days: DateTime.now().weekday - 1),
    );

    currentWeekStart = currentWeekStart.subtract(Duration(days: 7 * week));

    DateTime weekStart = currentWeekStart;
    DateTime weekEnd = currentWeekStart.add(const Duration(days: 6));

    return {"start": serverDesDate(weekStart), "end": serverDesDate(weekEnd)};
  }

  Future<void> downloadPdf(String url, String fileName) async {
    try {
      handleLoading(true);
      if (Platform.isAndroid) {
        if (await _isAndroid13OrAbove()) {
          LogUtils.printAction("Android 13+ → No storage permission required");
        } else {
          var status = await Permission.storage.request();
          if (!status.isGranted) {
            LogUtils.printError('Storage permission not granted');
            return;
          }
        }
      }

      Directory? dir;

      if (Platform.isAndroid) {
        if (await _isAndroid13OrAbove()) {
          dir = await getDownloadsDirectory();
          dir ??= await getExternalStorageDirectory();
        } else {
          dir = Directory('/storage/emulated/0/Download');
          if (!await dir.exists()) {
            dir = await getExternalStorageDirectory();
          }
        }
      } else if (Platform.isIOS) {
        dir = await getApplicationDocumentsDirectory();
      }

      if (dir == null) {
        LogUtils.printError("Couldn't get storage directory");
        return;
      }

      final filePath = '${dir.path}/$fileName.pdf';
      LogUtils.printAction("Saving to: $filePath:::$url");

      final response = await http.get(Uri.parse(url), headers: headers());
      if (response.statusCode == 200) {
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        LogUtils.printSuccess('PDF saved successfully!');
        AppSnackBar.showErrorSnackBar(
          message: AppString.ReceiptSaveSuuccessflly.tr,
        );
        handleLoading(false);
        await OpenFile.open(filePath);
      } else {
        LogUtils.printError(
          'Failed to download. Status: ${response.statusCode}',
        );
        AppSnackBar.showErrorSnackBar(
          message: AppString.tryAgain.tr,
          isError: true,
        );
      }
    } catch (e) {
      LogUtils.printError('downloadPdf error: $e');
      AppSnackBar.showErrorSnackBar(
        message: AppString.tryAgain.tr,
        isError: true,
      );
    } finally {
      handleLoading(false);
    }
  }

  /// Makes sure camera and microphone are granted (needed for the live
  /// selfie), asking up to twice and then sending the user to the app
  /// settings. Returns whether both are granted.
  static Future<bool> ensureCameraAndMicPermission() async {
    bool granted(PermissionStatus camera, PermissionStatus mic) =>
        camera.isGranted && mic.isGranted;

    var camera = await Permission.camera.status;
    var microphone = await Permission.microphone.status;
    for (
      var attempt = 0;
      attempt < 2 && !granted(camera, microphone);
      attempt++
    ) {
      camera = await Permission.camera.request();
      microphone = await Permission.microphone.request();
    }
    if (granted(camera, microphone)) return true;
    await openAppSettings();
    return false;
  }

  Future<bool> _isAndroid13OrAbove() async {
    if (!Platform.isAndroid) return false;
    final version = await _getAndroidSdkInt();
    return version >= 33;
  }

  Future<int> _getAndroidSdkInt() async {
    try {
      final sdk = await File('/system/build.prop')
          .readAsLines()
          .then(
            (lines) => lines.firstWhere(
              (l) => l.startsWith('ro.build.version.sdk'),
              orElse: () => '',
            ),
          )
          .then((line) => int.tryParse(line.split('=').last.trim()) ?? 0);
      return sdk;
    } catch (_) {
      return 33;
    }
  }

  String stringToTime(String time) {
    if (time.isEmpty) return "";

    return DateFormat('h:mm a').format(DateTime.parse(time));
  }

  String getdateTimeDateWise({required String date}) {
    if (date.isEmpty) {
      return "";
    }

    DateTime getTime = DateTime.parse(date);
    DateTime nowUtc = DateTime.now().toUtc();
    DateTime now = DateTime(
      nowUtc.year,
      nowUtc.month,
      nowUtc.day,
      nowUtc.hour,
      nowUtc.minute,
      nowUtc.second,
      nowUtc.millisecond,
    );

    Duration duration = now.difference(getTime).abs();

    if (duration.inSeconds < 60) {
      return '${duration.inSeconds} Seconds';
    } else if (duration.inMinutes < 60) {
      return '${duration.inMinutes} Minute${duration.inMinutes > 1 ? 's' : ''}';
    } else if (duration.inHours < 24) {
      return '${duration.inHours} Hour${duration.inHours > 1 ? 's' : ''}';
    } else if (duration.inDays < 7) {
      return '${duration.inDays} Day${duration.inDays > 1 ? 's' : ''}';
    } else {
      int weeks = (duration.inDays / 7).floor();
      if (weeks < 52) {
        return '$weeks Week${weeks > 1 ? 's' : ''}';
      } else {
        int years = (weeks / 52).floor();
        return '$years Year${years > 1 ? 's' : ''}';
      }
    }
  }

  /// [symbol] overrides the admin currency symbol, for amounts the API
  /// returns with their own `currency_symbol`.
  static String formatCurrency(String? amount, {String? symbol}) {
    try {
      if (amount == null || amount.isEmpty) {
        amount = "0.0";
      }

      num finalAmount = num.parse(amount.replaceAll(",", ""));

      final hasFraction =
          (finalAmount.toDouble() - finalAmount.roundToDouble()).abs() >
          0.0000001;

      final format = NumberFormat.currency(
        locale: Constants().local,
        symbol: (symbol == null || symbol.isEmpty)
            ? Constants().currencySymbol
            : symbol,
        decimalDigits: hasFraction ? 2 : 0,
      );
      return format.format(finalAmount);
    } catch (e, st) {
      LogUtils.printError("formatCurrency error: $e,$st");
      return "0";
    }
  }

  /// Builds a [ui.Locale] from a raw code/country pair, normalizing and
  /// defaulting them the same way everywhere this app does (see
  /// [Constants.normalizeLanguageCode]/[Constants.resolveCountryCode]),
  /// without applying it to [Get].
  static ui.Locale resolveLocale(String code, {String? countryCode}) {
    final normalizedCode = Constants.normalizeLanguageCode(code);
    final resolvedCountry = Constants.resolveCountryCode(
      normalizedCode,
      countryCode: countryCode,
    );
    return ui.Locale(normalizedCode, resolvedCountry);
  }

  static ui.Locale updateLanguageByCode(String code, {String? countryCode}) {
    final locale = resolveLocale(code, countryCode: countryCode);
    Get.updateLocale(locale);
    return locale;
  }

  String time12Hr(String time24) {
    if (time24.isEmpty) {
      return "";
    }
    DateTime dt = DateFormat("HH:mm:ss").parse(time24);

    return DateFormat("h:mm a").format(dt);
  }

  String time(String timeString) {
    if (timeString.isEmpty) {
      return "";
    }
    DateTime dt = DateTime.parse(timeString).toLocal();

    return DateFormat('hh:mm a').format(dt);
  }

  static String getDocumentDisplayName({String? type, String? name}) {
    final normalizedType = (type ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(' ', '_')
        .replaceAll('-', '_');
    final normalizedName = (name ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');

    switch (normalizedType) {
      case 'selfi':
      case 'selfie':
      case 'live_selfie':
        return AppString.liveSelfie.tr;
      case 'driving_license':
      case 'driving_licence':
      case 'license':
      case 'licence':
        return AppString.drivingLicense.tr;
      case 'vehicle_rc':
      case 'rc':
      case 'rc_book':
      case 'registration_certificate':
        return AppString.vehicleRc.tr;
      case 'vehicle_insurance':
      case 'insurance':
        return AppString.vehicleInsurance.tr;
      case 'government_id':
      case 'gov_id':
      case 'govid':
        return AppString.govId.tr;
      case 'gov_id_front':
      case 'government_id_front':
      case 'govid_front':
        return AppString.govIdFront.tr;
      case 'gov_id_back':
      case 'government_id_back':
      case 'govid_back':
        return AppString.govIdBack.tr;
    }

    switch (normalizedName) {
      case 'selfi':
      case 'selfie':
      case 'live selfie':
        return AppString.liveSelfie.tr;
      case 'driving license':
      case 'driving licence':
        return AppString.drivingLicense.tr;
      case 'vehicle rc':
      case 'rc book':
      case 'vehicle registration certificate':
        return AppString.vehicleRc.tr;
      case 'vehicle insurance':
      case 'vehicle insurance certificate':
        return AppString.vehicleInsurance.tr;
      case 'government id':
      case 'gov id':
      case 'govid':
        return AppString.govId.tr;
      case 'government id front':
      case 'gov id front':
      case 'govid front':
      case 'governmentid front':
        return AppString.govIdFront.tr;
      case 'government id back':
      case 'gov id back':
      case 'govid back':
      case 'governmentid back':
        return AppString.govIdBack.tr;
    }

    if (normalizedName.contains('front') &&
        (normalizedName.contains('gov') ||
            normalizedName.contains('government') ||
            normalizedName.contains('id'))) {
      return AppString.govIdFront.tr;
    }
    if (normalizedName.contains('back') &&
        (normalizedName.contains('gov') ||
            normalizedName.contains('government') ||
            normalizedName.contains('id'))) {
      return AppString.govIdBack.tr;
    }

    return name?.trim().isNotEmpty == true ? name!.trim() : (type ?? '');
  }

  static int compareVersions(String current, String latest) {
    List<int> parse(String version) {
      return version.split('.').map((part) {
        final match = RegExp(r'\d+').firstMatch(part.trim());
        return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
      }).toList();
    }

    final a = parse(current);
    final b = parse(latest);
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  Future<bool> isAppUpdateAvailable() async {
    final constants = Constants();
    final latest = Platform.isIOS
        ? constants.iosAppVersion
        : constants.androidAppVersion;

    if (latest.trim().isEmpty) return false;

    try {
      final info = await PackageInfo.fromPlatform();
      final current = info.version.trim();
      if (current.isEmpty) return false;
      return compareVersions(current, latest.trim()) < 0;
    } catch (_) {
      return false;
    }
  }

  bool isForceUpdateEnabled() {
    final constants = Constants();
    return Platform.isIOS
        ? constants.iosForceUpdate
        : constants.androidForceUpdate;
  }

  Future<bool> isForceUpdateRequired() async {
    if (!isForceUpdateEnabled()) return false;
    return isAppUpdateAvailable();
  }

  Future<void> openAppStore() async {
    final constants = Constants();
    String url = Platform.isIOS ? constants.iosLink : constants.androidLink;

    if (Platform.isIOS && url.isEmpty && constants.appStoreId.isNotEmpty) {
      url = 'https://apps.apple.com/app/id${constants.appStoreId}';
    }

    if (url.trim().isEmpty) return;

    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
