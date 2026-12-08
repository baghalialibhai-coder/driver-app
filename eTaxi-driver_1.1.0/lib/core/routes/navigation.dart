import 'package:get/get.dart';

class Navigation {
  static Future pushNamed(
    String routeName, {
    dynamic arg,
    Map<String, String>? params,
  }) async {
    return await Get.toNamed<dynamic>(
      routeName,
      arguments: arg,
      parameters: params,
    );
  }

  static void popAndPushNamed(
    String routeName, {
    dynamic arg,
    Map<String, String>? params,
  }) {
    Get.offAndToNamed<dynamic>(routeName, arguments: arg, parameters: params);
  }

  static Future<void> replace(String routeName, {dynamic arguments}) async {
    await Get.offNamed<dynamic>(routeName, arguments: arguments);
  }

  static void pop({Map<String, dynamic>? data}) {
    Get.back<dynamic>(result: data);
  }

  static void popUntilRoute(String routeName) {
    if (Get.currentRoute == routeName) return;

    final navigator = Get.key.currentState;
    if (navigator == null) {
      Get.offAllNamed(routeName);
      return;
    }

    var found = false;
    navigator.popUntil((route) {
      final name = route.settings.name;
      if (name == routeName) {
        found = true;
        return true;
      }
      if (route.isFirst) return true;
      return false;
    });

    if (!found || Get.currentRoute != routeName) {
      Get.offAllNamed(routeName);
    }
  }

  static Future<void> replaceAll(
    String routeName, {
    dynamic arg,
    Map<String, String>? params,
  }) async {
    await Get.offAllNamed(routeName, arguments: arg, parameters: params);
  }
}
