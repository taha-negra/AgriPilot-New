import 'dart:async';
import 'dart:convert';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/screens/chatbot_screen.dart';
import 'package:agrisense_mobile_clean/services/chatbot_api.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:agrisense_mobile_clean/services/parcelle_api.dart';
import 'package:agrisense_mobile_clean/widgets/assistant/assistant_answer.dart';
import 'package:agrisense_mobile_clean/widgets/assistant/assistant_questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _parcelName = 'Parcelle du Puits';

/// Faux serveur : deux conversations, une parcelle, réponses au choix.
class _FakeServer {
  final List<Map<String, dynamic>> asked = [];
  final List<String> deleted = [];
  Future<http.Response> Function()? onAsk;

  static http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  static Map<String, dynamic> answer(String question, String text) => {
    'id_interaction': 9,
    'conversation_id': 'conv-new',
    'conversation_title': question,
    'question_utilisateur': question,
    'reponse_chatbot': text,
  };

  late final client = MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'DELETE') {
      deleted.add(path.split('/').last);
      return json({'questions_supprimees': 1});
    }
    if (request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      asked.add(body);
      return onAsk?.call() ??
          json(
            answer('${body['question_utilisateur']}', '- Total : 27 500 MAD'),
          );
    }
    if (path.contains('/parcelles/')) {
      return json([
        {
          'id_parcelle': 4,
          'nom_parcelle': _parcelName,
          'nom_culture': 'Oignon',
          'coordonnees_polygone': {
            'type': 'Polygon',
            'coordinates': [
              [
                [-7.0, 33.0],
                [-7.1, 33.0],
                [-7.1, 33.1],
                [-7.0, 33.0],
              ],
            ],
          },
        },
      ]);
    }
    if (path.endsWith('/conversations')) {
      return json([
        for (final id in ['a', 'b'])
          if (!deleted.contains('conv-$id'))
            {
              'conversation_id': 'conv-$id',
              'conversation_title': 'Ancienne question $id',
              'message_count': 2,
              'last_interaction_at': '2026-05-04T10:00:00.000Z',
            },
      ]);
    }
    return json([answer('Ancienne question a', 'Réponse retrouvée.')]);
  });
}

Future<_FakeServer> _open(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _FakeServer();
  await tester.pumpWidget(
    MaterialApp(
      home: ChatbotScreen(
        user: const AppUser(id: 7, nom: 'D', prenom: 'K', email: 'k@d.test'),
        exploitation: const CreatedExploitation(
          id: 3,
          name: 'Ferme Démo',
          parcelCount: 1,
        ),
        chatbotApi: ChatbotApi(client: server.client),
        parcelleApi: ParcelleApi(client: server.client),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return server;
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pumpAndSettle();
}

void main() {
  const phone = Size(360, 760);
  const desktop = Size(1280, 800);

  group('mise en page de la réponse', () {
    test('reconnaît les titres sans dièse et les relevés de montants', () {
      final blocks = parseAnswer(
        'Détail par parcelle\n\nParcelle du Hangar\n'
        '- Coût des opérations : **29 639,23 MAD**\n'
        '- Marge : **-30 050,08 MAD**\n'
        '- Dernière vente : 09 octobre 2026\n'
        '- Aucune vente enregistrée à ce jour.\n\n'
        'La marge est calculée avant les charges fixes.\n'
        'Coût total : **27 500 MAD**',
      );
      expect(
        [
          for (final block in blocks)
            (block.type.name, block.label, block.text),
        ],
        [
          ('heading', '', 'Détail par parcelle'),
          ('heading', '', 'Parcelle du Hangar'),
          ('value', 'Coût des opérations', '29 639,23 MAD'),
          ('value', 'Marge', '-30 050,08 MAD'),
          ('value', 'Dernière vente', '09 octobre 2026'),
          ('bullet', '', 'Aucune vente enregistrée à ce jour.'),
          ('paragraph', '', 'La marge est calculée avant les charges fixes.'),
          ('paragraph', '', 'Coût total : **27 500 MAD**'),
        ],
      );
    });

    test('garde en liste les tâches et accepte tableaux et numéros', () {
      final blocks = parseAnswer(
        '## Tâches :\n- Parcelle A : irrigation prévue le 25 décembre 2026.\n'
        '1. Vérifier le sol\n| Parcelle | Coût |\n|---|---|\n| Puits | 10 |',
      );
      expect(
        [for (final block in blocks) block.type.name],
        ['heading', 'bullet', 'numbered', 'bullet', 'bullet'],
      );
      expect(blocks.first.text, 'Tâches');
      expect(answerPlainText('## Titre\n- **10 MAD**'), 'Titre\n- 10 MAD');
    });
  });

  test('nomme la parcelle dans la question, une seule fois', () {
    expect(
      questionAboutParcel('Quel est le coût ?', _parcelName),
      '$_parcelName : quel est le coût ?',
    );
    expect(
      questionAboutParcel('Coût de la parcelle du puits ?', _parcelName),
      'Coût de la parcelle du puits ?',
    );
    expect(questionAboutParcel('Quel coût ?', null), 'Quel coût ?');
  });

  test('ne repropose pas une question déjà posée', () {
    final all = assistantSuggestions();
    final rest = assistantSuggestions(asked: [all.first.text]);
    expect(rest.length, all.length - 1);
    expect(rest.map((item) => item.text), isNot(contains(all.first.text)));
  });

  test('écrit le jour d’une conversation', () {
    final now = DateTime(2026, 5, 5, 9);
    String day(DateTime date) =>
        conversationDay(date.toIso8601String(), now: now);
    expect(day(DateTime(2026, 5, 5, 8)), 'Aujourd’hui');
    expect(day(DateTime(2026, 5, 4, 23)), 'Hier');
    expect(day(DateTime(2026, 5, 1)), '1er mai 2026');
    expect(conversationDay(null), '');
  });

  for (final size in [phone, desktop]) {
    testWidgets('propose, répond et relance en ${size.width.round()} px', (
      tester,
    ) async {
      final server = await _open(tester, size);
      expect(find.text('Que voulez-vous savoir ?'), findsOneWidget);
      expect(find.text('Ancienne question a'), findsOneWidget);

      await tester.tap(find.text(assistantSuggestions().first.text));
      await tester.pumpAndSettle();
      expect(server.asked.single['conversation_id'], isNull);
      expect(find.text('Total : 27 500 MAD', findRichText: true), findsOne);
      expect(find.text('Demander aussi'), findsOneWidget);

      await _type(tester, 'Et ensuite ?');
      expect(server.asked.last['question_utilisateur'], 'Et ensuite ?');
      expect(server.asked.last['conversation_id'], 'conv-new');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pose la question sur la parcelle choisie', (tester) async {
    final server = await _open(tester, phone);
    await tester.tap(find.text('Toute la ferme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_parcelName));
    await tester.pumpAndSettle();
    expect(find.text('$_parcelName : est-elle rentable ?'), findsOneWidget);

    await _type(tester, 'Quel est le coût ?');
    expect(server.asked.single['id_parcelle'], 4);
    expect(
      server.asked.single['question_utilisateur'],
      '$_parcelName : quel est le coût ?',
    );
  });

  testWidgets('relance une question échouée sans la retaper', (tester) async {
    final server = await _open(tester, phone);
    server.onAsk = () async =>
        _FakeServer.json({'message': 'invalid input syntax'}, 500);
    await _type(tester, 'Quel coût ?');
    expect(find.textContaining('invalid input'), findsNothing);
    expect(find.text('L’assistant n’a pas réussi à répondre.'), findsOneWidget);

    server.onAsk = null;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(server.asked.length, 2);
    expect(find.text('Quel coût ?'), findsOneWidget);
    expect(find.text('Réessayer'), findsNothing);
  });

  testWidgets('une réponse tardive reste dans sa conversation', (tester) async {
    final server = await _open(tester, phone);
    final late = Completer<http.Response>();
    server.onAsk = () => late.future;
    await tester.enterText(find.byType(TextField), 'Question lente');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.textContaining('Recherche dans les données'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('encore quelques secondes'), findsOneWidget);

    await tester.tap(find.text('Nouvelle'));
    await tester.pumpAndSettle();
    late.complete(
      _FakeServer.json(_FakeServer.answer('Question lente', 'Trop tard.')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Que voulez-vous savoir ?'), findsOneWidget);
    expect(find.textContaining('Trop tard'), findsNothing);
  });

  testWidgets('aligne les montants à droite', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AssistantAnswer(text: '- Coût : 7 920 MAD\n- Marge : 0 MAD'),
        ),
      ),
    );
    expect(
      tester.getTopRight(find.text('7 920 MAD')).dx,
      tester.getTopRight(find.text('0 MAD')).dx,
    );
  });

  testWidgets('la réponse se lit depuis la question', (tester) async {
    final server = await _open(tester, phone);
    server.onAsk = () async => _FakeServer.json(
      _FakeServer.answer(
        'Longue ?',
        [for (var i = 0; i < 60; i += 1) 'Phrase numéro $i.'].join('\n'),
      ),
    );
    await _type(tester, 'Longue ?');
    final top = tester.getTopLeft(find.text('Longue ?')).dy;
    expect(top, inInclusiveRange(50, 130));
  });

  testWidgets('retrouve puis supprime une conversation', (tester) async {
    final server = await _open(tester, phone);
    await tester.tap(find.byTooltip('Conversations passées'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ancienne question a').last);
    await tester.pumpAndSettle();
    expect(find.text('Réponse retrouvée.', findRichText: true), findsOne);

    await tester.tap(find.byTooltip('Conversations passées'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Supprimer cette conversation').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(server.deleted, isEmpty);

    await tester.tap(find.byTooltip('Supprimer cette conversation').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(server.deleted, ['conv-a']);
    expect(find.text('Ancienne question a'), findsNothing);
    expect(find.text('Ancienne question b'), findsWidgets);
  });

  testWidgets('copie la réponse sans les signes de mise en forme', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final server = await _open(tester, phone);
    server.onAsk = () async =>
        _FakeServer.json(_FakeServer.answer('Coût ?', '- Total : **10 MAD**'));
    await _type(tester, 'Coût ?');
    await tester.tap(find.text('Copier'));
    await tester.pumpAndSettle();
    expect(copied, '- Total : 10 MAD');
  });
}
