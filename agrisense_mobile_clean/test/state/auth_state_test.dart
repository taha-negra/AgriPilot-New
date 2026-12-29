import 'dart:convert';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/services/api_client.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:agrisense_mobile_clean/services/auth_token_storage.dart';
import 'package:agrisense_mobile_clean/state/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryStorage extends AuthTokenStorage {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

const _profile = {
  'id_exploitant': 7,
  'nom': 'Alami',
  'prenom': 'Sara',
  'email': 'sara@exemple.test',
};

void main() {
  late _MemoryStorage storage;
  late List<String> calls;
  late int expired;

  AuthState stateAnswering(http.Response Function(http.Request) answer) {
    return AuthState(
      storage: storage,
      onSessionExpired: () => expired++,
      authApi: AuthApi(
        client: ApiClient(
          inner: MockClient((request) async {
            calls.add('${request.method} ${request.url.path}');
            return answer(request);
          }),
        ),
      ),
    );
  }

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);
  http.Response refused(http.Request _) => http.Response(
    '{"message":"Session invalide"}',
    401,
    headers: {'www-authenticate': 'Bearer'},
  );

  final savedUser = AppUser.fromJson(_profile);

  setUp(() {
    storage = _MemoryStorage();
    calls = [];
    expired = 0;
    ApiSession.accessToken = null;
  });

  tearDown(() {
    ApiSession.accessToken = null;
    ApiSession.onExpired = null;
  });

  test('« Rester connecte » garde le jeton sur l\'appareil', () async {
    final auth = stateAnswering((_) => json({}));
    await auth.applyLoginResponse({..._profile, 'access_token': 'jeton'});
    expect(ApiSession.accessToken, 'jeton');
    expect(storage.token, 'jeton');
    expect(auth.isAuthenticated, isTrue);
  });

  test('sans « Rester connecte », le jeton reste en memoire', () async {
    storage.token = 'ancien';
    final auth = stateAnswering((_) => json({}));
    await auth.applyLoginResponse({
      ..._profile,
      'access_token': 'jeton',
    }, persistToken: false);
    expect(ApiSession.accessToken, 'jeton');
    expect(storage.token, isNull);
  });

  test('reprend une session valide avec le profil a jour', () async {
    storage.token = 'jeton';
    final auth = stateAnswering((request) {
      expect(request.headers['Authorization'], 'Bearer jeton');
      return json({..._profile, 'nom': 'Bennani'});
    });
    expect(await auth.resumeSession(savedUser), isTrue);
    expect(auth.currentUser?.nom, 'Bennani');
  });

  test('ne reprend pas une session refusee, et oublie le jeton', () async {
    storage.token = 'expire';
    final auth = stateAnswering(refused);
    expect(await auth.resumeSession(savedUser), isFalse);
    expect(storage.token, isNull);
    expect(ApiSession.accessToken, isNull);
    expect(auth.currentUser, isNull);
    // L'application n'est pas encore ouverte : pas de message d'expiration.
    expect(expired, 0);
  });

  test('ne reprend pas la session d\'un autre compte', () async {
    final auth = stateAnswering((_) => json({'message': 'introuvable'}, 404));
    expect(await auth.resumeSession(savedUser), isFalse);
  });

  test('reprend la session si le serveur est injoignable', () async {
    storage.token = 'jeton';
    final auth = stateAnswering(
      (_) => throw http.ClientException('hors ligne'),
    );
    expect(await auth.resumeSession(savedUser), isTrue);
    expect(auth.currentUser?.id, 7);
    expect(storage.token, 'jeton');
  });

  test('la deconnexion previent le serveur et efface le jeton', () async {
    final auth = stateAnswering((_) => json({'message': 'ok'}, 201));
    await auth.applyLoginResponse({..._profile, 'access_token': 'jeton'});
    await auth.logout();
    expect(calls, ['POST /exploitants/logout']);
    expect(storage.token, isNull);
    expect(ApiSession.accessToken, isNull);
    expect(auth.currentUser, isNull);
  });

  test('la deconnexion aboutit meme si le serveur est injoignable', () async {
    final auth = stateAnswering(
      (_) => throw http.ClientException('hors ligne'),
    );
    await auth.applyLoginResponse({..._profile, 'access_token': 'jeton'});
    await auth.logout();
    expect(storage.token, isNull);
    expect(auth.currentUser, isNull);
  });

  test('une session expiree n\'est signalee qu\'une fois', () async {
    final auth = stateAnswering(refused);
    await auth.applyLoginResponse({..._profile, 'access_token': 'jeton'});
    await Future.wait([
      for (var i = 0; i < 3; i++)
        auth.authApi.findProfile(7).then<void>((_) {}, onError: (_) {}),
    ]);
    expect(expired, 1);
    expect(auth.currentUser, isNull);
  });
}
