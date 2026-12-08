import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:get/get.dart' hide Response;
import 'package:http_interceptor/http_interceptor.dart';

import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';

class LoggerInterceptor implements HttpInterceptor {
  static bool _isForceLoggingOut = false;

  /// Status codes that can carry a force-logout (expired token, logged in on
  /// another device, account blocked). Other responses skip body parsing.
  static const _authFailureCodes = {400, 401, 403, 423};

  @override
  Future<BaseRequest> interceptRequest({required BaseRequest request}) async {
    log('----- Request -----');
    log(request.toString());
    log(request.headers.toString());
    return request;
  }

  @override
  Future<BaseResponse> interceptResponse({
    required BaseResponse response,
  }) async {
    log('----- Response -----');
    log('Code: ${response.statusCode}');
    if (!_authFailureCodes.contains(response.statusCode)) return response;

    // InterceptedClient routes get/post through send(), so interceptors
    // receive a StreamedResponse. Buffer it to read the body, then hand back
    // a fresh StreamedResponse since the original stream can only be read once.
    var body = '';
    if (response is Response) {
      body = response.body;
    } else if (response is StreamedResponse) {
      final bytes = await response.stream.toBytes();
      body = utf8.decode(bytes, allowMalformed: true);
      response = StreamedResponse(
        Stream.value(bytes),
        response.statusCode,
        contentLength: bytes.length,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    }

    try {
      var data = <String, dynamic>{};
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        data = Map<String, dynamic>.from(decoded);
      }

      final message = _extractMessage(data);
      final shouldLogout = _shouldForceLogout(
        statusCode: response.statusCode,
        message: message,
        data: data,
      );

      if (shouldLogout) {
        await _forceLogoutToLogin(reason: message);
      }
      return response;
    } catch (e) {
      return response;
    }
  }

  @override
  FutureOr<bool> shouldInterceptRequest({required BaseRequest request}) => true;

  @override
  FutureOr<bool> shouldInterceptResponse({required BaseResponse response}) =>
      true;

  static String _extractMessage(Map<String, dynamic> data) {
    final candidates = [
      data['message'],
      data['error'],
      data['error_message'],
      data['msg'],
      if (data['data'] is Map) (data['data'] as Map)['message'],
    ];
    for (final c in candidates) {
      final text = c?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  static bool _shouldForceLogout({
    required int statusCode,
    required String message,
    required Map<String, dynamic> data,
  }) {
    final normalized = message.toLowerCase().trim();

    if (statusCode == 401 &&
        (normalized == 'invalid or expired token' ||
            normalized == 'user logged in on another device')) {
      return true;
    }

    final isAuthFailure = _authFailureCodes.contains(statusCode);
    final successFlag = data['success'];
    final markedFailed =
        successFlag == false ||
        successFlag == 0 ||
        successFlag == 'false' ||
        '${data['error'] ?? ''}'.toLowerCase().contains('block');

    if (_isAccountBlockedMessage(normalized) &&
        (isAuthFailure || markedFailed || _isExactBlockedPhrase(normalized))) {
      return true;
    }

    final errorCode =
        '${data['error_code'] ?? data['code'] ?? data['errorCode'] ?? ''}'
            .toLowerCase()
            .trim();
    if (isAuthFailure &&
        (errorCode.contains('account_block') ||
            errorCode.contains('account_blocked') ||
            errorCode == 'blocked' ||
            errorCode == 'user_blocked' ||
            errorCode == 'driver_blocked')) {
      return true;
    }

    final status = '${data['status'] ?? ''}'.toLowerCase().trim();
    if (isAuthFailure && (status == 'blocked' || status == 'block')) {
      return true;
    }

    return false;
  }

  static bool _isExactBlockedPhrase(String normalized) {
    const exact = {
      'account is block',
      'account is blocked',
      'account blocked',
      'your account is blocked',
      'your account has been blocked',
      'user is blocked',
      'user account is blocked',
      'driver is blocked',
      'driver account is blocked',
      'this account is blocked',
    };
    return exact.contains(normalized);
  }

  static bool _isAccountBlockedMessage(String normalized) {
    if (normalized.isEmpty) return false;
    if (_isExactBlockedPhrase(normalized)) return true;

    final hasBlock =
        normalized.contains('block') || normalized.contains('blocked');
    if (!hasBlock) return false;
    return normalized.contains('account') ||
        normalized.contains('user') ||
        normalized.contains('driver');
  }

  static Future<void> _forceLogoutToLogin({required String reason}) async {
    if (_isForceLoggingOut) return;
    if (AppPreference.getString(AppPreference.userToken).isEmpty) return;

    _isForceLoggingOut = true;
    try {
      log('FORCE_LOGOUT → $reason');
      try {
        if (Get.isRegistered<HomeController>()) {
          Get.find<HomeController>().clearPendingRideRequest(
            clearAllCountdowns: true,
          );
          Get.delete<HomeController>(force: true);
        }
      } catch (_) {}

      await AppPreference.clearSharedPreferences();
      try {
        await SettingsController.to.resetToAdminDefaultLanguage();
      } catch (_) {}

      // Not awaited: offAllNamed only completes when the pushed route is
      // popped, which would block this response and keep the guard set.
      if (Get.currentRoute != Routes.registerScreen) {
        unawaited(Navigation.replaceAll(Routes.registerScreen));
      }
    } finally {
      _isForceLoggingOut = false;
    }
  }
}
