import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/features/wallet/models/walllet_model.dart';
import 'package:e_taxi/core/api/api_constants.dart';

class WalletService {
  static Future<WalletDataModel> getWalletData() async {
    return WalletDataModel.fromJson(
      await Api().getJson(ApiConstants.getWalletData),
    );
  }
}
