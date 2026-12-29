import 'dart:async';

import 'package:http/http.dart' as http;

import 'api_cache.dart';
import 'auth_api.dart';

/// Session partagee par tous les services. `AuthState` est seul a la modifier.
class ApiSession {
  ApiSession._();

  static String? _accessToken;
  static String? get accessToken => _accessToken;

  /// Un autre compte ne doit jamais voir les donnees gardees pour celui-ci.
  static set accessToken(String? token) {
    if (token == _accessToken) return;
    _accessToken = token;
    ApiCache.instance.clear();
  }

  /// Appele quand le serveur ne reconnait plus la session.
  static void Function()? onExpired;
}

/// Client HTTP des services AgriPilot : ajoute le jeton de connexion aux appels
/// de l'API, et seulement a ceux-la, puis signale les sessions expirees.
///
/// Les lectures passent par [ApiCache] : une page deja ouverte s'affiche sans
/// attendre le serveur.
class ApiClient extends http.BaseClient {
  ApiClient({http.Client? inner}) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final url = request.url.toString();
    if (!url.startsWith('${AuthApi.baseUrl}/')) return _inner.send(request);

    final token = ApiSession.accessToken;
    if (token == null) return _sendToApi(request);

    final path = url.substring(AuthApi.baseUrl.length);
    final cache = ApiCache.instance;
    if (request.method == 'GET' && ApiCache.keeps(path)) {
      final answer = await cache.get(path, _read);
      return answer.toResponse(request);
    }

    try {
      return await _sendToApi(request);
    } finally {
      // Meme sans reponse, le serveur a pu enregistrer. La session, elle, n'est
      // plus la meme apres une deconnexion.
      final isLiveReading =
          request.method == 'GET' && !path.startsWith('/meteo/');
      final isSignOut = path == '/exploitants/logout';
      if (!isLiveReading && !isSignOut && token == ApiSession.accessToken) {
        unawaited(cache.changed(path, _read));
      }
    }
  }

  Future<ApiAnswer> _read(String path) async => ApiAnswer.read(
    await _sendToApi(http.Request('GET', Uri.parse(AuthApi.baseUrl + path))),
  );

  Future<http.StreamedResponse> _sendToApi(http.BaseRequest request) async {
    final token = ApiSession.accessToken;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    final response = await _inner.send(request);

    // Un 401 peut aussi venir d'un mauvais mot de passe ou d'un fournisseur de
    // capteurs. Seule une session refusee porte l'en-tete `WWW-Authenticate`.
    final sessionRefused =
        response.statusCode == 401 &&
        response.headers.containsKey('www-authenticate');
    // Ignore la reponse tardive d'un appel lance avant une reconnexion.
    if (sessionRefused && token == ApiSession.accessToken) {
      ApiSession.onExpired?.call();
    }
    return response;
  }

  @override
  void close() => _inner.close();
}
