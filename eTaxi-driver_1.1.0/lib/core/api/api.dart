import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart';

import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/core/api/logger_interceptor.dart';
import 'package:e_taxi/core/api/responce_handler.dart';

Map<String, String> headers() {
  final Map<String, String> headers = <String, String>{};
  headers["Content-Type"] = "application/json";
  headers["accept"] = "*/*";
  String authorizationToken = AppPreference.getString(AppPreference.userToken);
  if (authorizationToken.isNotEmpty) {
    headers["Authorization"] = "Bearer $authorizationToken";
  }
  LogUtils.printAction("API HEADERS $headers");
  return headers;
}

class Api with LoadingMixin {
  static Api? _instance;
  static http.Client? _dio;

  static http.Client get dio =>
      _dio ??= InterceptedClient.build(interceptors: [LoggerInterceptor()]);

  factory Api() => _instance ??= Api._();

  Api._();

  Future<http.Response> post(
    String url, {
    Map<String, dynamic>? bodyData,
    bool showToast = true,
  }) {
    LogUtils.printAction("post  $bodyData");
    return _guardedRequest(
      () =>
          dio.post(getUrl(url), body: jsonEncode(bodyData), headers: headers()),
      showToast: showToast,
    );
  }

  Future<http.Response> get(
    String url, {
    Map<String, dynamic>? queryData,
    bool showToast = true,
  }) {
    final requestHeaders = headers();
    log("get $requestHeaders");
    log("get $queryData");
    return _guardedRequest(
      () => dio
          .get(getUrl(url, queryParameters: queryData), headers: requestHeaders)
          .timeout(const Duration(seconds: 300)),
      showToast: showToast,
    );
  }

  Future<http.Response> delete(String url) {
    return _guardedRequest(() => dio.delete(getUrl(url), headers: headers()));
  }

  /// GET [url], fail on a non-2xx status (see [ResponseHandler]) and return
  /// the decoded JSON body.
  Future<dynamic> getJson(
    String url, {
    Map<String, dynamic>? queryData,
    bool showToast = true,
  }) => _decode(
    url,
    get(url, queryData: queryData, showToast: showToast),
    showToast: showToast,
  );

  /// POST counterpart of [getJson].
  Future<dynamic> postJson(
    String url, {
    Map<String, dynamic>? bodyData,
    bool showToast = true,
  }) => _decode(
    url,
    post(url, bodyData: bodyData, showToast: showToast),
    showToast: showToast,
  );

  /// DELETE counterpart of [getJson].
  Future<dynamic> deleteJson(String url) => _decode(url, delete(url));

  Future<dynamic> _decode(
    String url,
    Future<http.Response> request, {
    bool showToast = true,
  }) async {
    try {
      final response = await request;
      await ResponseHandler.checkResponseError(
        response,
        showException: showToast,
      );
      return jsonDecode(response.body);
    } catch (e, st) {
      LogUtils.printError("API $url failed: $e\n$st");
      rethrow;
    }
  }

  /// Runs [request], converting transport failures into an [AppException]
  /// (optionally shown as a toast). An [AppException] thrown by [request]
  /// itself is passed through untouched.
  Future<T> _guardedRequest<T>(
    Future<T> Function() request, {
    bool showToast = true,
  }) async {
    AppException exception;
    try {
      return await request();
    } on AppException {
      rethrow;
    } on SocketException catch (e) {
      LogUtils.printError("SOCKET ERROR $e");
      exception = AppException(
        message: "Internet connection is very poor!",
        errorCode: -1,
      );
    } on TimeoutException catch (e) {
      LogUtils.printError("TimeOut ERROR $e");
      exception = AppException(message: "Connection timed out!", errorCode: -2);
    } catch (e, st) {
      LogUtils.printError("Request error $e :$st");
      exception = AppException(
        message: "Unexpected error occurred!",
        errorCode: -3,
      );
    }
    handleLoading(false);
    if (showToast) exception.show();
    throw exception;
  }

  /// Sends a multipart POST request. Pass either [fieldName] to upload every
  /// entry in [files] under the same field name, or [fieldNames] to pair each
  /// file with its own field name positionally. Empty paths in [files] are
  /// skipped. Throws [AppException] on failure.
  Future<dynamic> multiPartRequest(
    String url,
    List<String> files, {
    Map<String, String> mapBodyData = const {},
    String? fieldName,
    List<String>? fieldNames,
  }) async {
    assert(
      (fieldName == null) != (fieldNames == null),
      'Provide exactly one of fieldName or fieldNames',
    );
    assert(
      fieldNames == null || fieldNames.length >= files.length,
      'fieldNames must have at least as many entries as files',
    );

    return _guardedRequest(() async {
      final request = http.MultipartRequest('POST', getUrl(url));
      request.headers.addAll(headers());
      if (mapBodyData.isNotEmpty) {
        request.fields.addAll(mapBodyData);
      }

      for (int i = 0; i < files.length; i++) {
        final path = files[i];
        if (path.isEmpty) continue;
        request.files.add(
          await http.MultipartFile.fromPath(
            fieldNames != null ? fieldNames[i] : fieldName!,
            path,
          ),
        );
      }

      LogUtils.printAction(
        "multiPartRequest $url fields:${request.fields} files:${request.files.map((f) => f.field)}",
      );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 130),
      );
      final body = await streamedResponse.stream.bytesToString();
      final jsonData = jsonDecode(body);
      LogUtils.printSuccess(
        "API RESPONSE~MULTIPART~~~~~~${streamedResponse.statusCode}_____$jsonData",
      );
      return jsonData;
    });
  }

  /// [multiPartRequest] that also treats a `success: false` body as a
  /// failure: its `message` is shown and an [AppException] is thrown.
  Future<dynamic> multiPartJson(
    String url,
    List<String> files, {
    Map<String, String> mapBodyData = const {},
    String? fieldName,
    List<String>? fieldNames,
  }) async {
    final res = await multiPartRequest(
      url,
      files,
      mapBodyData: mapBodyData,
      fieldName: fieldName,
      fieldNames: fieldNames,
    );
    if (res is Map && res['success'] == false) {
      final exception = AppException(
        message: res['message']?.toString() ?? 'Something went wrong..!',
        errorCode: -4,
      );
      exception.show();
      LogUtils.printError("API $url failed: $res");
      throw exception;
    }
    return res;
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
    final langCode = AppPreference.getLanguage().trim();
    if (langCode.isNotEmpty) {
      merged['code'] = langCode;
    }
  }

  final uri = base.replace(queryParameters: merged);
  log(uri.toString());
  return uri;
}
