import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';
import '../services/auth_api.dart';
import '../services/auth_token_storage.dart';
import '../models/country.dart';

/// Etat global de l'authentification : utilisateur courant + jeton JWT.
///
/// Cette classe est expose via `ChangeNotifierProvider` au-dessus de l'application
/// (cf. main.dart). Les ecrans peuvent y acceder via `context.watch<AuthState>()`
/// (re-build automatique) ou `context.read<AuthState>()` (acces ponctuel).
class AuthState extends ChangeNotifier {
  AuthState({
    AuthApi? authApi,
    AuthTokenStorage? storage,
    this.onSessionExpired,
  }) : _authApi = authApi ?? AuthApi(),
       _storage = storage ?? AuthTokenStorage() {
    ApiSession.onExpired = _handleExpiredSession;
  }

  final AuthApi _authApi;
  final AuthTokenStorage _storage;

  /// Appele une seule fois quand le serveur ne reconnait plus la session.
  final VoidCallback? onSessionExpired;

  AppUser? _currentUser;

  AppUser? get currentUser => _currentUser;
  String? get accessToken => ApiSession.accessToken;
  bool get isAuthenticated => _currentUser != null && accessToken != null;

  /// Connecte un utilisateur a partir de la reponse JSON renvoyee par
  /// `/exploitants/login` ou par l'inscription.
  /// Persiste le token JWT et met a jour l'utilisateur courant.
  Future<void> applyLoginResponse(
    Map<String, dynamic> response, {
    bool persistToken = true,
  }) async {
    final user = AppUser.fromJson(response);
    final token = response['access_token'];
    if (token is String && token.isNotEmpty) {
      ApiSession.accessToken = token;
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
      await _clearStoredToken();
    }
    _setUser(user);
  }

  /// Le pays du compte règle la monnaie et les libellés de toute l'app.
  void _setUser(AppUser? user) {
    _currentUser = user;
    Country.current = user?.country ?? Country.ofDevice();
    notifyListeners();
  }

  /// Reprend la session de [savedUser] au demarrage de l'application.
  ///
  /// Retourne `false` si le serveur ne la reconnait plus : il faut alors se
  /// reconnecter. Si le serveur est injoignable, la session est reprise et les
  /// ecrans affichent eux-memes l'erreur reseau.
  Future<bool> resumeSession(AppUser savedUser) async {
    try {
      ApiSession.accessToken = await _storage.read();
    } catch (e, st) {
      debugPrint('AuthState: read token failed (ignored): $e\n$st');
    }

    var user = savedUser;
    try {
      user = await _authApi
          .findProfile(savedUser.id)
          .timeout(const Duration(seconds: 10));
    } on AuthApiException catch (e) {
      // 404 : la session du navigateur appartient a un autre compte.
      if (e.statusCode == 401 || e.statusCode == 404) {
        await _clearLocalSession();
        return false;
      }
    } catch (e, st) {
      debugPrint('AuthState: server unreachable on resume: $e\n$st');
    }
    _setUser(user);
    return true;
  }

  /// Met a jour l'utilisateur courant apres un PUT /exploitants/:id.
  void updateUser(AppUser user) => _setUser(user);

  /// Ferme la session cote serveur, puis sur cet appareil.
  Future<void> logout() async {
    try {
      await _authApi.logout().timeout(const Duration(seconds: 5));
    } catch (e, st) {
      debugPrint('AuthState: server logout failed (ignored): $e\n$st');
    }
    await _clearLocalSession();
  }

  void _handleExpiredSession() {
    // Plusieurs appels peuvent echouer en meme temps : on ne reagit qu'au premier.
    if (_currentUser == null) return;
    _clearLocalSession();
    onSessionExpired?.call();
  }

  Future<void> _clearLocalSession() async {
    ApiSession.accessToken = null;
    _setUser(null);
    await _clearStoredToken();
  }

  Future<void> _clearStoredToken() async {
    try {
      await _storage.clear();
    } catch (e, st) {
      debugPrint('AuthState: clear storage failed (ignored): $e\n$st');
    }
  }

  AuthApi get authApi => _authApi;
}
