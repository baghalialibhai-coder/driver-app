import 'package:flutter/material.dart';
import 'package:e_taxi/core/theme/app_colors.dart';

/// Status of a ride/trip/booking as returned by the API in `status` fields
/// (e.g. `Booking.status`, `TripInfo.status`, socket `status`).
enum RideStatus {
  accepted,
  arrived,
  started,
  completed,
  cancelled,
  expired,
  unknown;

  static RideStatus fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return RideStatus.values.firstWhere(
      (status) => status.name == normalized,
      orElse: () => RideStatus.unknown,
    );
  }

  /// True once the ride has reached a final state and no further
  /// status transitions are expected.
  bool get isTerminal =>
      this == RideStatus.completed ||
      this == RideStatus.cancelled ||
      this == RideStatus.expired;

  Color get textColor {
    switch (this) {
      case RideStatus.completed:
        return AppColors.successColor;
      case RideStatus.cancelled:
        return AppColors.errorColor;
      default:
        return AppColors.warningColor;
    }
  }

  Color get bgColor {
    switch (this) {
      case RideStatus.completed:
        return AppColors.successContainer;
      case RideStatus.cancelled:
        return AppColors.errorBgColor;
      default:
        return AppColors.warningBgColor;
    }
  }
}
