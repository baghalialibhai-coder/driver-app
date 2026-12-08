import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';

class LogUtils {
  static showLogs({String? tag, String? message}) {
    if (!kReleaseMode) {
      log(message ?? '', name: tag ?? '');
    }
  }

  static void _colorPrint(String text, String ansiCode) {
    if (!kDebugMode) return;
    if (Platform.isAndroid) {
      debugPrint('\x1B[${ansiCode}m$text\x1B[0m');
    } else {
      debugPrint(text);
    }
  }

  static void printError(String text) => _colorPrint(text, '91');

  static void printSuccess(String text) => _colorPrint(text, '92');

  static void printWarning(String text) => _colorPrint(text, '93');

  static void printAction(String text) => _colorPrint(text, '94');

  static void printCancel(String text) => _colorPrint(text, '96');

  static void printWhite(String text) => _colorPrint(text, '97');
}
