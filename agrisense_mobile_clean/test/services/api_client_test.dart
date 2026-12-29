import 'package:agrisense_mobile_clean/services/api_client.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<http.Request> sent;
  late int expired;

  ApiClient clientAnswering(
    int status, {
    Map<String, String> headers = const {},
  }) {
    return ApiClient(
      inner: MockClient((request) async {
        sent.add(request);
        return http.Response('{}', status, headers: headers);
      }),
    );
  }

  final apiUrl = Uri.parse('${AuthApi.baseUrl}/parcelles');
  const sessionRefused = {'www-authenticate': 'Bearer'};

  setUp(() {
    sent = [];
    expired = 0;
    ApiSession.accessToken = null;
    ApiSession.onExpired = () => expired++;
  });

  tearDown(() {
    ApiSession.accessToken = null;
    ApiSession.onExpired = null;
  });

  test('ajoute le jeton aux appels de l\'API', () async {
    ApiSession.accessToken = 'jeton';
    await clientAnswering(200).get(apiUrl);
    expect(sent.single.headers['Authorization'], 'Bearer jeton');
  });

  test('n\'ajoute rien quand personne n\'est connecte', () async {
    await clientAnswering(200).get(apiUrl);
    expect(sent.single.headers.containsKey('Authorization'), isFalse);
  });

  test('n\'envoie jamais le jeton a un autre site', () async {
    ApiSession.accessToken = 'jeton';
    final client = clientAnswering(200);
    await client.get(Uri.parse('https://exemple.test/parcelles'));
    // Commence comme l'adresse de l'API, mais vise un autre port.
    await client.get(Uri.parse('${AuthApi.baseUrl}9/parcelles'));
    for (final request in sent) {
      expect(request.headers.containsKey('Authorization'), isFalse);
    }
  });

  test('signale une session refusee', () async {
    ApiSession.accessToken = 'jeton';
    await clientAnswering(401, headers: sessionRefused).get(apiUrl);
    expect(expired, 1);
  });

  test('un autre 401 ne deconnecte pas (mot de passe, capteurs)', () async {
    ApiSession.accessToken = 'jeton';
    await clientAnswering(401).get(apiUrl);
    expect(expired, 0);
  });

  test('ignore un refus arrive apres une reconnexion', () async {
    ApiSession.accessToken = 'ancien';
    final client = ApiClient(
      inner: MockClient((request) async {
        ApiSession.accessToken = 'nouveau';
        return http.Response('{}', 401, headers: sessionRefused);
      }),
    );
    await client.get(apiUrl);
    expect(expired, 0);
  });
}
