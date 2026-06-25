import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_api.dart';
import '../services/auth_token_storage.dart';

/// Etat global de l'authentification : utilisateur courant + jeton JWT.
///
/// Cette classe est expose via `ChangeNotifierProvider` au-dessus de l'application
/// (cf. main.dart). Les ecrans peuvent y acceder via `context.watch<AuthState>()`
/// (re-build automatique) ou `context.read<AuthState>()` (acces ponctuel).
class AuthState extends ChangeNotifier {
  AuthState({AuthApi? authApi, AuthTokenStorage? storage})
    : _authApi = authApi ?? AuthApi(),
      _storage = storage ?? AuthTokenStorage();

  final AuthApi _authApi;
  final AuthTokenStorage _storage;

  AppUser? _currentUser;
  String? _accessToken;

  AppUser? get currentUser => _currentUser;
  String? get accessToken => _accessToken;
  bool get isAuthenticated => _currentUser != null && _accessToken != null;

  /// Connecte un utilisateur a partir de la reponse JSON renvoyee par `/exploitants/login`.
  /// Persiste le token JWT et met a jour l'utilisateur courant.
  Future<void> applyLoginResponse(
    Map<String, dynamic> response, {
    bool persistToken = true,
  }) async {
    final user = AppUser.fromJson(response);
    final token = response['access_token'];
    if (token is String && token.isNotEmpty) {
      _accessToken = token;
      // Le stockage persistant est best-effort : un echec (plugin manquant,
      // localStorage plein, crypto.subtle indisponible...) ne doit jamais
      // bloquer la connexion. Le token reste valide en memoire pour la session.
      try {
        if (persistToken) {
          await _storage.write(token);
        } else {
          await _storage.clear();
        }
      } catch (e, st) {
        debugPrint('AuthState: persist token failed (ignored): $e\n$st');
      }
    } else if (!persistToken) {
      try {
        await _storage.clear();
      } catch (e, st) {
        debugPrint('AuthState: clear token failed (ignored): $e\n$st');
      }
    }
    _currentUser = user;
    notifyListeners();
  }

  /// Restaure un utilisateur deja connecte au demarrage de l'app, si un jeton
  /// JWT est disponible dans le stockage securise.
  /// Retourne `true` si la session a pu etre restauree.
  Future<bool> restoreSession() async {
    String? token;
    try {
      token = await _storage.read();
    } catch (e, st) {
      debugPrint('AuthState: restore session failed (ignored): $e\n$st');
      return false;
    }
    if (token == null || token.isEmpty) return false;
    _accessToken = token;
    // On ne dispose pas de l'identifiant cote token sans le decoder ; on laisse
    // l'utilisateur courant null et c'est aux ecrans qui exigent l'utilisateur
    // de reappeler explicitement /exploitants/:id si necessaire.
    notifyListeners();
    return true;
  }

  /// Met a jour l'utilisateur courant apres un PUT /exploitants/:id.
  void updateUser(AppUser user) {
    _currentUser = user;
    notifyListeners();
  }

  /// Vide la session : token efface du stockage, utilisateur remis a null.
  Future<void> logout() async {
    _accessToken = null;
    _currentUser = null;
    try {
      await _storage.clear();
    } catch (e, st) {
      debugPrint('AuthState: clear storage failed (ignored): $e\n$st');
    }
    notifyListeners();
  }

  AuthApi get authApi => _authApi;
}
