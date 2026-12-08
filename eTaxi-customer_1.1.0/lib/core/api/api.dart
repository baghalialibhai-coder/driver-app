import "dart:async";
import "dart:convert";
import "dart:io";

import "package:e_taxi/utils/log_utils.dart";
import "package:http/http.dart" as http;
import "package:http_interceptor/http_interceptor.dart";

import "package:e_taxi/core/api/api_constants.dart";
import "package:e_taxi/core/api/exception/app_exception.dart";
import "package:e_taxi/core/api/responce_handler.dart";
import "package:e_taxi/utils/app_preferences.dart" show AppPreference;
import "package:e_taxi/core/api/logger_interceptor.dart";

Future<Map<String, String>> headers({bool includeAuthToken = true}) async {
  final Map<String, String> headers = <String, String>{};
  headers["accept"] = "*/*";
  headers["Content-Type"] = "application/json";
  final token = AppPreference.getString(AppPreference.userToken);
  if (includeAuthToken && token.trim().isNotEmpty) {
    headers["Authorization"] = "Bearer $token";
  }
  LogUtils.printWhite("HEADERS::$headers");

  return headers;
}

class Api {
  static final Api _instance = Api._();

  static final http.Client dio = InterceptedClient.build(
    interceptors: [LoggerInterceptor()],
  );

  factory Api() => _instance;

  Api._();

  Future<http.Response> post(
    String url, {
    Map<String, dynamic>? bodyData = const <String, dynamic>{},
    Map<String, String>? header,
    bool includeAuthToken = true,
    bool showToast = true,
  }) {
    return _guardedRequest(() async {
      final requestHeaders =
          header ?? await headers(includeAuthToken: includeAuthToken);
      return dio.post(
        getUrl(url),
        body: jsonEncode(bodyData),
        headers: requestHeaders,
      );
    }, showToast: showToast);
  }

  /// POSTs [bodyData], checks the status code and returns the decoded JSON.
  /// [showException] only covers error responses from the server; network
  /// failures are reported by [showToast] as for [post].
  Future<dynamic> postJson(
    String url, {
    Map<String, dynamic>? bodyData = const <String, dynamic>{},
    Map<String, String>? header,
    bool showToast = true,
    bool showException = true,
    bool includeAuthToken = true,
    String? apiTag,
  }) async {
    final response = await post(
      url,
      bodyData: bodyData,
      header: header,
      includeAuthToken: includeAuthToken,
      showToast: showToast,
    );
    return _decodeChecked(
      response,
      showException: showException,
      apiTag: apiTag,
    );
  }

  /// GETs [url], checks the status code and returns the decoded JSON.
  Future<dynamic> getJson(
    String url, {
    Map<String, dynamic>? queryData,
    bool includeAuthToken = true,
    bool showException = true,
  }) async {
    final response = await get(
      url,
      queryData: queryData,
      includeAuthToken: includeAuthToken,
    );
    return _decodeChecked(response, showException: showException);
  }

  /// DELETEs [url], checks the status code and returns the decoded JSON.
  Future<dynamic> deleteJson(String url) async {
    return _decodeChecked(await delete(url));
  }

  Future<dynamic> _decodeChecked(
    http.Response response, {
    bool showException = true,
    String? apiTag,
  }) async {
    await ResponseHandler.checkResponseError(
      response,
      showException: showException,
      apiTag: apiTag,
    );
    return jsonDecode(response.body);
  }

  Future<dynamic> sendMultipartRequestPost(
    String url, {
    Map<String, String>? bodyData,
    List<String>? profileImage,
    required List<String> imageName,
    bool showToast = true,
  }) async {
    LogUtils.printWhite("BODY::$bodyData");
    try {
      final request = http.MultipartRequest('POST', getUrl(url));
      request.headers.addAll(await headers());
      final images = profileImage ?? const <String>[];
      for (int i = 0; i < imageName.length && i < images.length; i++) {
        request.files.add(
          await http.MultipartFile.fromPath(imageName[i], images[i]),
        );
      }

      if (bodyData != null) request.fields.addAll(bodyData);
      final response = await request.send().timeout(
        const Duration(seconds: 130),
      );
      final jsonData = jsonDecode(await response.stream.bytesToString());
      LogUtils.printSuccess(
        "API RESPONSE~MULTIPART~~~~~~${response.statusCode}_____$jsonData",
      );

      return jsonData;
    } catch (e, st) {
      LogUtils.printError("multipart upload error $e :$st");
      throw _toAppException(e, showToast: showToast);
    }
  }

  Future<http.Response> delete(
    String url, {
    bool includeAuthToken = true,
    bool showToast = true,
  }) {
    return _guardedRequest(() async {
      return dio.delete(
        getUrl(url),
        body: jsonEncode(<String, dynamic>{}),
        headers: await headers(includeAuthToken: includeAuthToken),
      );
    }, showToast: showToast);
  }

  Future<http.Response> get(
    String url, {
    Map<String, dynamic>? queryData,
    Map<String, String>? getHeaders,
    bool includeAuthToken = true,
    bool showToast = true,
  }) {
    return _guardedRequest(() async {
      final requestHeaders =
          getHeaders ?? await headers(includeAuthToken: includeAuthToken);
      return dio
          .get(getUrl(url, queryParameters: queryData), headers: requestHeaders)
          .timeout(const Duration(seconds: 300));
    }, showToast: showToast);
  }

  Future<http.Response> _guardedRequest(
    Future<http.Response> Function() request, {
    bool showToast = true,
  }) async {
    try {
      return await request();
    } catch (e) {
      LogUtils.printError("API ERROR $e");
      throw _toAppException(e, showToast: showToast);
    }
  }

  /// Maps a request failure to the [AppException] shown to the user.
  AppException _toAppException(Object error, {required bool showToast}) {
    if (error is AppException) return error;
    final exception = switch (error) {
      SocketException() => AppException(
        message: "Internet connection is very poor!",
        errorCode: -1,
      ),
      TimeoutException() => AppException(
        message: "Connection timed out!",
        errorCode: -2,
      ),
      _ => AppException(message: "Unexpected error occurred!", errorCode: -3),
    };
    if (showToast) exception.show();
    return exception;
  }
}

Uri getUrl(String endpoint, {Map<String, dynamic>? queryParameters}) {
  final base = Uri.parse("${ApiConstants.baseUrl}$endpoint");
  final merged = Map<String, String>.from(base.queryParameters);

  if (queryParameters != null) {
    for (final entry in queryParameters.entries) {
      if (entry.value != null) {
        merged[entry.key] = '${entry.value}';
      }
    }
  }

  if (!merged.containsKey('code')) {
    final lang = AppPreference.getLanguage().trim();
    if (lang.isNotEmpty) {
      merged['code'] = lang;
    }
  }

  final uri = base.replace(queryParameters: merged);
  LogUtils.showLogs(message: uri.toString());
  return uri;
}
