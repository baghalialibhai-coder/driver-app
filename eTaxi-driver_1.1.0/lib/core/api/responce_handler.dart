import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:e_taxi/core/api/exception/app_exception.dart';

class ResponseHandler {
  static bool _isHtmlBody(String body) {
    final trimmed = body.trimLeft();
    return trimmed.startsWith('<!DOCTYPE') ||
        trimmed.startsWith('<!doctype') ||
        trimmed.startsWith('<html');
  }

  static String _safeMessage(http.Response response) {
    if (_isHtmlBody(response.body)) {
      return 'Server returned HTML instead of JSON (status ${response.statusCode})';
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return 'Something went wrong..!';
  }

  static Future<void> checkResponseError(
    http.Response response, {
    bool showException = true,
  }) async {
    switch (response.statusCode) {
      case 200:
      case 201:
      case 204:
        return;
      default:
        var exception = AppException(
          message: _safeMessage(response),
          errorCode: response.statusCode,
        );
        if (showException) exception.show();
        throw exception;
    }
  }
}
