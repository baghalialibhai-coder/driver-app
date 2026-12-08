import 'dart:developer';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:get/get.dart' hide Response;
import 'package:http_interceptor/http_interceptor.dart';

import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/log_utils.dart';

class LoggerInterceptor implements HttpInterceptor {
  /// Set while a forced logout is running so the burst of parallel 401s
  /// (e.g. the dashboard's startup calls) only logs out once.
  static bool _loggingOut = false;

  @override
  Future<BaseRequest> interceptRequest({required BaseRequest request}) async {
    if (!kReleaseMode) {
      final redactedHeaders = Map<String, String>.from(request.headers);
      if (redactedHeaders.containsKey('Authorization')) {
        redactedHeaders['Authorization'] = 'Bearer <redacted>';
      }
      log('----- Request -----');
      log(request.toString());
      log(redactedHeaders.toString());
    }
    return request;
  }

  @override
  Future<BaseResponse> interceptResponse({
    required BaseResponse response,
  }) async {
    try {
      log('Code: ${response.statusCode}');
      _logResponse(response);
      // A 401 on a request that carried a token means the session is over.
      // Requests without a token (login, OTP) are left to their callers.
      if (response.statusCode == 401 &&
          response.request?.headers.containsKey('Authorization') == true) {
        await _forceLogout();
      }

      return response;
    } catch (e) {
      return response;
    }
  }

  /// Prints every response body: green for 2xx, red for errors. Split into
  /// chunks because logcat cuts long lines.
  static void _logResponse(BaseResponse response) {
    if (kReleaseMode || response is! Response) return;
    final code = response.statusCode;
    final isError = code < 200 || code >= 300;
    final print = isError ? LogUtils.printError : LogUtils.printSuccess;
    print(
      '----- ${isError ? 'Error ' : ''}Response $code '
      '${response.request?.method} ${response.request?.url} -----',
    );
    final body = response.body;
    for (var i = 0; i < body.length; i += 800) {
      print(body.substring(i, (i + 800).clamp(0, body.length)));
    }
  }

  static Future<void> _forceLogout() async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      await SettingsService.clearSessionAndResetLanguage();
      Get.delete<HomeController>(force: true);
      await Navigation.replaceAll(Routes.loginScreen);
    } finally {
      _loggingOut = false;
    }
  }

  @override
  bool shouldInterceptRequest({required BaseRequest request}) => true;

  @override
  bool shouldInterceptResponse({required BaseResponse response}) => true;
}
