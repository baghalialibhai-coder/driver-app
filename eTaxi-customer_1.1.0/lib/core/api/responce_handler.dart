import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;

import 'package:e_taxi/core/api/exception/app_exception.dart';

class ResponseHandler {
  static const Set<int> _successCodes = {200, 201, 204};

  static Future<void> checkResponseError(
    http.Response response, {
    bool showException = true,
    String? apiTag,
  }) async {
    final statusCode = response.statusCode;
    if (_successCodes.contains(statusCode)) return;

    final body = response.body;
    final isHtml = _looksLikeHtml(body);

    String message;
    if (isHtml) {
      message =
          'Server returned HTML instead of JSON (status $statusCode). Backend may be down or restarting.';
    } else {
      final decoded = _tryDecode(body);
      if (decoded == null) {
        message = 'Invalid server response (status $statusCode)';
      } else {
        message =
            _firstFieldError(decoded['errors']) ??
            decoded['message']?.toString() ??
            'Something went wrong..!';
      }
    }

    final tag = apiTag ?? 'unknown API';
    final bodyPreview = body.length > 200
        ? '${body.substring(0, 200)}...'
        : body;
    log('[ERROR_TRACE] ResponseHandler.checkResponseError');
    log('[ERROR_TRACE] API: $tag');
    log('[ERROR_TRACE] Status: $statusCode');
    log('[ERROR_TRACE] Body preview: $bodyPreview');
    if (isHtml) log('[ERROR_TRACE] Parse skipped — response is HTML, not JSON');

    _throwError(
      message: message,
      errorCode: statusCode,
      showException: showException,
    );
  }

  /// First message from a 422 `errors` map, e.g.
  /// `{"phone": ["The phone field is required."]}`.
  static String? _firstFieldError(dynamic errors) {
    if (errors is! Map) return null;
    for (final value in errors.values) {
      if (value is List && value.isNotEmpty) return value.first.toString();
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  static bool _looksLikeHtml(String body) {
    final trimmed = body.trimLeft();
    return trimmed.startsWith('<!DOCTYPE') || trimmed.startsWith('<html');
  }

  static Map<String, dynamic>? _tryDecode(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e) {
      log('[ERROR_TRACE] jsonDecode failed in ResponseHandler: $e');
      return null;
    }
  }

  static Never _throwError({
    required String message,
    required int errorCode,
    required bool showException,
  }) {
    final exception = AppException(message: message, errorCode: errorCode);
    if (showException) exception.show();
    throw exception;
  }
}
