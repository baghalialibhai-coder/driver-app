import 'dart:io';
import 'dart:ui' as ui;
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/localization/app_translations.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/loading_mixin.dart';

import 'package:flutter_svg/svg.dart';

class Utils with LoadingMixin {
  Utils._();

  static final Utils _internal = Utils._();

  factory Utils() => _internal;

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

  BitmapDescriptor? customIcon;
  BitmapDescriptor? carIcon;

  static const double vehicleMarkerSize = 48;
  static const int vehicleMarkerAssetTargetWidth = 84;
  static final Map<String, BitmapDescriptor?> _vehicleMarkerCache = {};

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

  static String resolveNetworkImageUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }

    final path = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    if (path.startsWith('storage/')) {
      return '${ApiConstants.domain}/$path';
    }
    return '${ApiConstants.domain}/storage/$path';
  }

  static bool isGoogleProfilePhoto(String? url) {
    final trimmed = (url ?? '').trim();
    if (trimmed.isEmpty) return false;
    return trimmed.contains('googleusercontent.com') ||
        trimmed.contains('ggpht.com');
  }

  static String userProfileImageUrl(String? url) {
    final trimmed = (url ?? '').trim();
    if (trimmed.isEmpty || isGoogleProfilePhoto(trimmed)) return '';
    return resolveNetworkImageUrl(trimmed);
  }

  static String userProfileInitial(String? name) {
    final trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return '?';
    return trimmed[0].toUpperCase();
  }

  Future<void> setCurrentMarker() async {
    customIcon = await getMarkerIcon(IconAsset.userLocation, logicalSize: 60);
  }

  Future<void> setCarMarker() async {
    carIcon = await getMarkerIcon(IconAsset.car);
  }

  Future<void> warmUpMapMarkers() async {
    await Future.wait([setCurrentMarker(), setCarMarker()]);
  }

  Future<BitmapDescriptor> ensureCurrentIcon() async {
    if (customIcon != null) return customIcon!;
    await setCurrentMarker();
    return customIcon ?? BitmapDescriptor.defaultMarker;
  }

  Future<BitmapDescriptor> getMarkerIcon(
    String path, {
    double logicalSize = vehicleMarkerSize,
  }) async {
    if (path.toLowerCase().endsWith('.svg')) {
      final svgString = await rootBundle.loadString(path);
      return _svgStringToBitmapDescriptor(svgString, logicalSize: logicalSize);
    }

    final double dpr = _devicePixelRatio();
    final int targetWidth = (logicalSize * dpr).round();

    final ByteData data = await rootBundle.load(path);
    return (await _imageBytesToBitmapDescriptor(
      data.buffer.asUint8List(),
      targetWidth: targetWidth,
      logicalSize: logicalSize,
    ))!;
  }

  /// Decodes [bytes] at [targetWidth] pixels into a marker icon drawn at
  /// [logicalSize].
  Future<BitmapDescriptor?> _imageBytesToBitmapDescriptor(
    Uint8List bytes, {
    required int targetWidth,
    required double logicalSize,
  }) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: targetWidth,
    );
    final frame = await codec.getNextFrame();
    final byteData = await frame.image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (byteData == null) return null;
    return BitmapDescriptor.bytes(
      byteData.buffer.asUint8List(),
      width: logicalSize,
      height: logicalSize,
    );
  }

  Future<BitmapDescriptor?> _getMarkerIconFromUrl(String path) async {
    try {
      final resolvedUrl = resolveNetworkImageUrl(path);
      const logicalSize = vehicleMarkerSize;
      final dpr = _devicePixelRatio();

      final response = await http.get(Uri.parse(resolvedUrl));
      if (response.statusCode != 200) {
        LogUtils.printAction(
          'Failed to load marker from $resolvedUrl (${response.statusCode})',
        );
        return null;
      }

      return await _imageBytesToBitmapDescriptor(
        response.bodyBytes,
        targetWidth: (logicalSize * dpr).round(),
        logicalSize: logicalSize,
      );
    } catch (e) {
      LogUtils.printAction('marker URL error: $e');
      return null;
    }
  }

  Future<BitmapDescriptor?> _svgNetworkToBitmapDescriptor(
    String svgUrl, {
    double logicalSize = vehicleMarkerSize,
  }) async {
    try {
      final resolvedUrl = resolveNetworkImageUrl(svgUrl);
      final response = await http.get(Uri.parse(resolvedUrl));
      if (response.statusCode != 200) {
        throw Exception('Failed to load SVG from $resolvedUrl');
      }

      return await _svgStringToBitmapDescriptor(
        response.body,
        logicalSize: logicalSize,
      );
    } catch (e) {
      LogUtils.printAction('SVG marker error: $e');
      return null;
    }
  }

  Future<BitmapDescriptor> _svgStringToBitmapDescriptor(
    String svgString, {
    double logicalSize = vehicleMarkerSize,
  }) async {
    final pictureInfo = await vg.loadPicture(SvgStringLoader(svgString), null);

    final dpr = _devicePixelRatio();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(
      logicalSize * dpr / pictureInfo.size.width,
      logicalSize * dpr / pictureInfo.size.height,
    );
    canvas.drawPicture(pictureInfo.picture);
    pictureInfo.picture.dispose();

    final image = await recorder.endRecording().toImage(
      (logicalSize * dpr).round(),
      (logicalSize * dpr).round(),
    );
    final bytes = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();

    return BitmapDescriptor.bytes(
      bytes,
      width: logicalSize,
      height: logicalSize,
    );
  }

  Future<BitmapDescriptor> ensureCarIcon() async {
    if (carIcon != null) return carIcon!;
    await setCarMarker();
    return carIcon ?? BitmapDescriptor.defaultMarker;
  }

  /// Marker for the ride type's map icon, or the default car.
  static Future<BitmapDescriptor> resolveDriverMapIcon({String? mapIcon}) =>
      _remoteIconOrCar(mapIcon, cacheKeyPrefix: 'map::');

  /// Marker for the ride type's icon, or the default car.
  static Future<BitmapDescriptor> resolveDriverMarkerIcon(String? iconUrl) =>
      _remoteIconOrCar(iconUrl);

  static Future<BitmapDescriptor> _remoteIconOrCar(
    String? url, {
    String cacheKeyPrefix = '',
  }) async {
    final utils = Utils();
    if (url != null && url.trim().isNotEmpty) {
      final remote = await utils._resolveMarkerIcon(
        url,
        cacheKeyPrefix: cacheKeyPrefix,
      );
      if (remote != null) return remote;
    }
    return utils.ensureCarIcon();
  }

  Future<BitmapDescriptor?> markerMapIconToSet(String url) =>
      _resolveMarkerIcon(url, cacheKeyPrefix: 'map::');

  Future<BitmapDescriptor?> _resolveMarkerIcon(
    String url, {
    String cacheKeyPrefix = '',
  }) async {
    try {
      final cacheKey = '$cacheKeyPrefix${resolveNetworkImageUrl(url.trim())}';
      if (_vehicleMarkerCache.containsKey(cacheKey)) {
        final cached = _vehicleMarkerCache[cacheKey];
        if (cached != null) return cached;
      }

      BitmapDescriptor? result;
      if (url.toLowerCase().contains('.svg')) {
        result = await _svgNetworkToBitmapDescriptor(url);
      } else {
        result = await _getMarkerIconFromUrl(url);
      }

      if (result != null) {
        _vehicleMarkerCache[cacheKey] = result;
      }
      return result;
    } catch (e) {
      LogUtils.printAction('marker icon error: $e');
      return null;
    }
  }

  String convertFullTime(String dateStr) {
    if (dateStr.isEmpty) {
      return "";
    }
    DateTime dateTime = DateTime.parse(dateStr).toLocal();

    return DateFormat("dd MMM yyyy, h:mm a").format(dateTime);
  }

  String convertDate(String dateStr) {
    if (dateStr.isEmpty) {
      return "";
    }
    DateTime dateTime = DateTime.parse(dateStr).toLocal();

    return DateFormat("dd MMM yyyy").format(dateTime);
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

  Future<void> launchDialer(String phoneNumber) async {
    final Uri uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      throw 'Could not launch dialer for $phoneNumber';
    }
  }

  Future<void> launchWeb(String url) async {
    try {
      Uri uri = Uri.parse(url);
      await launchUrl(uri);
    } catch (e) {
      LogUtils.printAction("e:$e");
    }
  }

  static int compareVersions(String current, String latest) {
    List<int> parse(String version) {
      return version
          .split(RegExp(r'[^0-9]+'))
          .where((part) => part.isNotEmpty)
          .map((part) => int.tryParse(part) ?? 0)
          .toList();
    }

    final currentParts = parse(current);
    final latestParts = parse(latest);
    final length = currentParts.length > latestParts.length
        ? currentParts.length
        : latestParts.length;

    for (var i = 0; i < length; i++) {
      final a = i < currentParts.length ? currentParts[i] : 0;
      final b = i < latestParts.length ? latestParts[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    return 0;
  }

  static String platformLatestAppVersion() {
    final c = AppConstant();
    if (Platform.isIOS) return c.iosAppVersion.trim();
    return c.androidAppVersion.trim();
  }

  static bool isForceUpdateEnabled() {
    final c = AppConstant();
    if (Platform.isIOS) return c.iosForceUpdate;
    return c.androidForceUpdate;
  }

  static Future<bool> isAppUpdateAvailable() async {
    final latest = platformLatestAppVersion();
    if (latest.isEmpty) return false;
    final info = await PackageInfo.fromPlatform();
    final current = info.version.trim();
    if (current.isEmpty) return false;
    return compareVersions(current, latest) < 0;
  }

  static Future<bool> isForceUpdateRequired() async {
    if (!isForceUpdateEnabled()) return false;
    return isAppUpdateAvailable();
  }

  static Future<void> openAppStore() async {
    final c = AppConstant();
    String url = '';
    if (Platform.isIOS) {
      url = c.iosLink.trim();
      if (url.isEmpty && c.appStoreId.trim().isNotEmpty) {
        url = 'https://apps.apple.com/app/id${c.appStoreId.trim()}';
      }
    } else {
      url = c.androidLink.trim();
    }
    if (url.isEmpty) return;
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      LogUtils.printAction('openAppStore error: $e');
    }
  }

  /// Builds a [Locale] from a raw code/country pair, normalizing and
  /// defaulting them the same way everywhere this app does (see
  /// [Constants.normalizeLanguageCode]/[Constants.resolveCountryCode]),
  /// without applying it to [Get].
  static Locale resolveLocale(String code, {String? countryCode}) {
    final normalizedCode = Constants.normalizeLanguageCode(code);
    final resolvedCountry = Constants.resolveCountryCode(
      normalizedCode,
      countryCode: countryCode,
    );
    return Locale(normalizedCode, resolvedCountry);
  }

  static Locale updateLanguageByCode(String code, {String? countryCode}) {
    final locale = resolveLocale(code, countryCode: countryCode);
    Get.updateLocale(locale);
    AppTranslations.localeVersion.value++;
    Get.forceAppUpdate();
    return locale;
  }

  /// First of [values] with text in it, trimmed; null when none has.
  static String? firstNonEmpty(Iterable<String?> values) {
    for (final value in values) {
      final trimmed = value?.trim() ?? "";
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  /// "18 min" and "7.4 km" parts for a trip's [duration] (minutes) and
  /// [distance] (km); a part that isn't a number is shown as is, an empty one
  /// is left out.
  static List<String> tripDurationDistance(String? duration, String? distance) {
    final time = (duration ?? "").trim();
    final length = (distance ?? "").trim();
    final minutes = num.tryParse(time);
    final km = num.tryParse(length);
    return [
      if (time.isNotEmpty)
        minutes == null ? time : "${minutes.round()} ${AppString.min.tr}",
      if (length.isNotEmpty)
        km == null ? length : "${km.toStringAsFixed(1)} ${AppString.km.tr}",
    ];
  }

  /// Opens the system share sheet with [text], anchored to [context]'s
  /// widget (needed on iPad).
  static Future<void> shareText(BuildContext context, String text) {
    final box = context.findRenderObject() as RenderBox?;
    return SharePlus.instance.share(
      ShareParams(
        text: text,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  static bool isPaymentStatusSettled(String? paymentStatus) {
    final status = (paymentStatus ?? '').trim().toLowerCase();
    return status == 'paid' ||
        status == 'completed' ||
        status == 'success' ||
        status == 'settled';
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

  /// [amount] in the app currency; 0 when it's missing or not a number.
  static String formatCurrency(String? amount) {
    final finalAmount =
        double.tryParse((amount ?? "").replaceAll(",", "").trim()) ?? 0;

    final appConstant = AppConstant();
    final symbol = appConstant.currencySymbol.isNotEmpty
        ? appConstant.currencySymbol
        : NumberFormat.simpleCurrency(
            name: appConstant.currency,
          ).currencySymbol;

    final format = NumberFormat.currency(
      locale: appConstant.local,
      symbol: symbol,
    );
    return format.format(finalAmount);
  }

  static String localizedPaymentMethod(String? method) {
    switch ((method ?? '').trim().toLowerCase()) {
      case 'cash':
        return AppString.cash.tr;
      case 'wallet':
        return AppString.wallet.tr;
      case 'razorpay':
        return AppString.razorpay.tr;
      case 'stripe':
        return AppString.stripe.tr;
      case 'paypal':
        return AppString.paypal.tr;
      case 'paytm':
        return AppString.paytm.tr;
      default:
        return (method ?? '').trim();
    }
  }

  String time(String timeString) {
    if (timeString.isEmpty) {
      return "";
    }
    DateTime dt = DateTime.parse(timeString).toLocal();

    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> downloadPdf(String url, String fileName) async {
    try {
      handleLoading(true);

      if (Platform.isAndroid) {
        if (await _isAndroid13OrAbove()) {
        } else {
          var status = await Permission.storage.request();
          if (!status.isGranted) {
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
        return;
      }

      final filePath = '${dir.path}/$fileName.pdf';
      final response = await Api.dio.get(
        Uri.parse(url),
        headers: await headers(),
      );
      if (response.statusCode == 200) {
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        AppSnackBar.showErrorSnackBar(
          message: AppString.receiptSaveSuuccessflly.tr,
        );
        handleLoading(false);
        await OpenFilex.open(filePath);
      } else {
        AppSnackBar.showErrorSnackBar(
          message: AppString.tryAgain.tr,
          isError: true,
        );
      }
    } catch (e) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.tryAgain.tr,
        isError: true,
      );
    } finally {
      handleLoading(false);
    }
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

  bool checkPlatForm = Platform.isAndroid;
}
