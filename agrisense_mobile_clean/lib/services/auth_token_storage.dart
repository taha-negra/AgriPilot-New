import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stockage simple du token JWT.
///
/// - Sur natif (iOS/Android/Windows) : utilise `flutter_secure_storage` (Keychain/Keystore).
/// - Sur Web : retombe sur `shared_preferences` car le secure storage n'existe pas.
///
/// API volontairement minimaliste : `read`, `write`, `clear`.
class AuthTokenStorage {
  AuthTokenStorage({FlutterSecureStorage? secure})
    : _secure = secure ?? const FlutterSecureStorage();

  static const _key = 'agrisense.jwt';

  final FlutterSecureStorage _secure;

  Future<String?> read() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    }
    return _secure.read(key: _key);
  }

  Future<void> write(String token) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
      return;
    }
    await _secure.write(key: _key, value: token);
  }

  Future<void> clear() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      return;
    }
    await _secure.delete(key: _key);
  }
}
