/// Which part of a booking the ride tracking screen is showing.
enum TripStage {
  /// Booking created, looking for a driver.
  searching,

  /// Driver accepted and is heading to the pickup, or is waiting there
  /// (`HomeController.isDriverCome` tells the two apart).
  arriving,

  /// Ride started, on the way to the drop-off.
  onTrip,
}
