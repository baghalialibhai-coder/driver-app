import 'package:connectivity_plus/connectivity_plus.dart';

extension ConnectivityResultsX on List<ConnectivityResult> {
  /// Anything other than an explicit "none" counts as online (wifi/mobile,
  /// but also ethernet/vpn/bluetooth/other), rather than allow-listing
  /// wifi/mobile only, which misreported those other transports as offline.
  bool get isOnline => isNotEmpty && !contains(ConnectivityResult.none);
}
