class CancellationChargeModel {
  final bool success;
  final CancellationChargeData? data;

  CancellationChargeModel({
    required this.success,
    this.data,
  });

  factory CancellationChargeModel.fromJson(Map<String, dynamic> json) {
    return CancellationChargeModel(
      success: json['success'] == true,
      data: json['data'] == null
          ? null
          : CancellationChargeData.fromJson(
              json['data'] is Map<String, dynamic>
                  ? json['data'] as Map<String, dynamic>
                  : Map<String, dynamic>.from(json['data'] as Map),
            ),
    );
  }

  Map<String, dynamic> toJson() => {
    'success': success,
    'data': data?.toJson(),
  };
}

class CancellationChargeData {
  final String? bookingId;
  final String? bookingCode;
  final String? status;
  final dynamic cancelCharge;
  final String? cancellationCharge;
  final String? currency;
  final String? isCancelled;
  final String? isChargeable;
  final String? bookingDurationSeconds;
  final String? freeCancellationWindowSeconds;
  final String? isWithinFreeWindow;

  CancellationChargeData({
    this.bookingId,
    this.bookingCode,
    this.status,
    this.cancelCharge,
    this.cancellationCharge,
    this.currency,
    this.isCancelled,
    this.isChargeable,
    this.bookingDurationSeconds,
    this.freeCancellationWindowSeconds,
    this.isWithinFreeWindow,
  });

  factory CancellationChargeData.fromJson(Map<String, dynamic> json) {
    return CancellationChargeData(
      bookingId: json['booking_id']?.toString(),
      bookingCode: json['booking_code']?.toString(),
      status: json['status']?.toString(),
      cancelCharge: json['cancel_charge'],
      cancellationCharge: json['cancellation_charge']?.toString(),
      currency: json['currency']?.toString(),
      isCancelled: json['is_cancelled']?.toString(),
      isChargeable: json['is_chargeable']?.toString(),
      bookingDurationSeconds: json['booking_duration_seconds']?.toString(),
      freeCancellationWindowSeconds:
          json['free_cancellation_window_seconds']?.toString(),
      isWithinFreeWindow: json['is_within_free_window']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'booking_id': bookingId,
    'booking_code': bookingCode,
    'status': status,
    'cancel_charge': cancelCharge,
    'cancellation_charge': cancellationCharge,
    'currency': currency,
    'is_cancelled': isCancelled,
    'is_chargeable': isChargeable,
    'booking_duration_seconds': bookingDurationSeconds,
    'free_cancellation_window_seconds': freeCancellationWindowSeconds,
    'is_within_free_window': isWithinFreeWindow,
  };
}
