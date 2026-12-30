import 'package:geolocator/geolocator.dart';

import '../models/location_choice.dart';

class AppLocationService {
  Future<LocationChoice> determineCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const AppLocationException(
        'Activez la localisation de votre appareil puis réessayez',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      throw const AppLocationException(
        'La localisation est bloquée. Autorisez ENA-AgriPilot dans les paramètres.',
      );
    }

    if (permission == LocationPermission.denied) {
      throw const AppLocationException(
        'Autorisation refusée. Vous pouvez saisir les coordonnées manuellement',
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );

    return LocationChoice(
      allowed: true,
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
      capturedAt: DateTime.now(),
    );
  }
}

class AppLocationException implements Exception {
  const AppLocationException(this.message);

  final String message;
}
