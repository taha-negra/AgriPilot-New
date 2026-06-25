class LocationChoice {
  const LocationChoice({
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.capturedAt,
    required this.allowed,
  });

  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final bool allowed;

  bool get hasCoordinates => latitude != null && longitude != null;
}
