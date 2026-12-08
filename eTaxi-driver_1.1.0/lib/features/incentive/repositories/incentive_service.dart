import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';

import 'package:e_taxi/features/incentive/models/incentive_model.dart';

class IncentiveService {
  static Future<IncentiveModel> getIncentive({required String date}) async =>
      IncentiveModel.fromJson(
        await Api().getJson("${ApiConstants.incentive}$date"),
      );
}
