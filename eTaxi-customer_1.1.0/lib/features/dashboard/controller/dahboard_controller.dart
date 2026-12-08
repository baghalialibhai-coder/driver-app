import 'package:get/get.dart';

import 'package:e_taxi/utils/common_api_caller.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';

class DashBoardController extends GetxController
    with LoadingMixin, LoadingApiMixin {
  RxInt selectedIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    getSettingsData();
  }

  Future<void> getSettingsData() async {
    // Delegates to SettingsController.fetchAndApply() — the single
    // canonical "restore the app's language/settings" flow — instead of
    // reimplementing the fetch-settings/match-language/apply sequence here.
    await processApi<void>(
      () => SettingsController.to.fetchAndApply(),
      result: (_) => update(),
    );
  }
}
