import 'package:shared_preferences/shared_preferences.dart';

/// Memorise le dernier identifiant utilise au login (email ou nom complet)
/// afin de le pre-remplir au prochain demarrage de l'application.
///
/// On ne sauvegarde JAMAIS le mot de passe ici — uniquement l'identifiant.
class LoginMemory {
  static const _key = 'agrisense.last_login_identifier';

  Future<String?> readLastIdentifier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_key);
      if (value == null || value.trim().isEmpty) return null;
      return value;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastIdentifier(String identifier) async {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, trimmed);
    } catch (_) {
      // Best-effort : un echec de stockage ne doit pas perturber l'app.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
