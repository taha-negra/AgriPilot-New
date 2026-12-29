import 'dart:async';

import 'package:agrisense_mobile_clean/services/api_cache.dart';
import 'package:agrisense_mobile_clean/services/api_client.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:agrisense_mobile_clean/widgets/live_server_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<String> asked;
  late String stock;

  final client = ApiClient(
    inner: MockClient((request) async {
      asked.add('${request.method} ${request.url.path}');
      return http.Response(
        request.url.path == '/stocks' ? stock : '{}',
        request.url.path == '/panne' ? 500 : 200,
      );
    }),
  );
  Uri at(String path) => Uri.parse('${AuthApi.baseUrl}$path');
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    asked = [];
    stock = '10';
    ApiSession.accessToken = null;
    ApiSession.accessToken = 'jeton';
  });
  tearDown(() => ApiSession.accessToken = null);

  test('une page déjà lue ne redemande rien', () async {
    expect((await client.get(at('/stocks'))).body, '10');
    expect((await client.get(at('/stocks'))).body, '10');
    expect(asked, ['GET /stocks']);
  });

  test('deux lectures en même temps font un seul appel', () async {
    await Future.wait([client.get(at('/stocks')), client.get(at('/stocks'))]);
    expect(asked, hasLength(1));
  });

  test('un enregistrement efface les copies et prévient la page', () async {
    await client.get(at('/stocks'));
    final changed = ApiCache.instance.updates.first;
    stock = '7';
    await client.post(at('/operations'), body: '{}');
    expect((await client.get(at('/stocks'))).body, '7');
    expect(await changed, '/stocks');
  });

  test('une lecture partie avant un enregistrement n’est pas gardée', () async {
    final answers = [Completer<String>(), Completer<String>()];
    var read = 0;
    final cache = ApiCache();
    Future<ApiAnswer> slow(String path) async {
      final body = await answers[read++].future;
      return ApiAnswer.read(
        http.StreamedResponse(Stream.value(body.codeUnits), 200),
      );
    }

    final before = cache.get('/stocks', slow);
    unawaited(cache.changed('/operations', slow));
    answers[0].complete('ancien');
    await before;
    final after = cache.get('/stocks', slow);
    answers[1].complete('nouveau');
    expect(String.fromCharCodes((await after).body), 'nouveau');
  });

  test('après 30 secondes, la copie s’affiche et se relit derrière', () async {
    var now = DateTime(2026, 12, 29, 8);
    final cache = ApiCache(now: () => now);
    var body = 'avant';
    Future<ApiAnswer> read(String path) => ApiAnswer.read(
      http.StreamedResponse(Stream.value(body.codeUnits), 200),
    );
    await cache.get('/stocks', read);
    final changed = cache.updates.first;
    body = 'après';
    now = now.add(const Duration(seconds: 31));
    final shown = await cache.get('/stocks', read);
    expect(String.fromCharCodes(shown.body), 'avant');
    expect(await changed, '/stocks');
    final next = await cache.get('/stocks', read);
    expect(String.fromCharCodes(next.body), 'après');
  });

  test('un autre compte ne voit jamais les copies du premier', () async {
    await client.get(at('/stocks'));
    ApiSession.accessToken = 'autre';
    stock = '99';
    expect((await client.get(at('/stocks'))).body, '99');
    expect(asked, hasLength(2));
  });

  test('ni erreur, ni mesure en direct, ni visiteur ne sont gardés', () async {
    await client.get(at('/panne'));
    await client.get(at('/panne'));
    expect(asked, hasLength(2));
    await client.get(at('/pdg-sensors/latest'));
    await client.get(at('/pdg-sensors/latest'));
    expect(asked, hasLength(4));
    ApiSession.accessToken = null;
    await client.get(at('/stocks'));
    await client.get(at('/stocks'));
    expect(asked, hasLength(6));
  });

  test('« tirer pour actualiser » va jusqu’au serveur', () async {
    await client.get(at('/stocks'));
    stock = '3';
    ApiCache.instance.expire();
    expect((await client.get(at('/stocks'))).body, '3');
    await settle();
  });

  testWidgets('une page ouverte se met à jour seule', (tester) async {
    await tester.pumpWidget(MaterialApp(home: _Stock(client, at('/stocks'))));
    await tester.pumpAndSettle();
    expect(find.text('Stock : 10'), findsOneWidget);
    stock = '4';
    await client.post(at('/operations'), body: '{}');
    await tester.pumpAndSettle();
    expect(find.text('Stock : 4'), findsOneWidget);
  });
}

class _Stock extends StatefulWidget {
  const _Stock(this.client, this.address);

  final http.Client client;
  final Uri address;

  @override
  State<_Stock> createState() => _StockState();
}

class _StockState extends State<_Stock> with LiveServerData {
  String _stock = '';

  @override
  List<String> get serverData => const ['/stocks'];

  @override
  void initState() {
    super.initState();
    reloadQuietly();
  }

  @override
  Future<void> reloadQuietly() async {
    final answer = await widget.client.get(widget.address);
    if (mounted) setState(() => _stock = answer.body);
  }

  @override
  Widget build(BuildContext context) => Text('Stock : $_stock');
}
