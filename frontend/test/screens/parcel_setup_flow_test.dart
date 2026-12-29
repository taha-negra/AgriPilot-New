import 'dart:convert';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/models/location_choice.dart';
import 'package:agrisense_mobile_clean/screens/add_parcels_screen.dart';
import 'package:agrisense_mobile_clean/screens/exploitation_form_screen.dart';
import 'package:agrisense_mobile_clean/screens/parcel_details_screen.dart';
import 'package:agrisense_mobile_clean/screens/setup_done_screen.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:agrisense_mobile_clean/services/parcelle_api.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/setup_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;

final _user = AppUser.fromJson(const {
  'id_exploitant': 7,
  'nom': 'Essai',
  'prenom': 'Compte',
});
const _farm = CreatedExploitation(
  id: 3,
  name: 'Ferme d’essai',
  parcelCount: 0,
  latitude: 33.8,
  longitude: -5.36,
);

/// Serveur en mémoire : ce que l'application envoie, et ce qu'il a gardé.
class _Server {
  final requests = <(String, String, Map<String, dynamic>)>[];
  final parcels = <Map<String, dynamic>>[];
  final campaigns = <Map<String, dynamic>>[];

  /// Chemins qui répondent par une erreur.
  final broken = <String>{};

  Iterable<Map<String, dynamic>> sent(String method, String path) => [
    for (final (m, p, body) in requests)
      if (m == method && p.startsWith(path)) body,
  ];

  late final client = MockClient((request) async {
    final path = request.url.path;
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    requests.add((request.method, path, body));
    http.Response json(Object data, [int status = 200]) => http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    if (broken.any(path.startsWith)) return json({'message': 'En panne'}, 500);
    if (path.startsWith('/parcelles/exploitation')) return json(parcels);
    if (path == '/parcelles') {
      final row = {...body, 'id_parcelle': 100 + parcels.length};
      parcels.add(row);
      return json(row, 201);
    }
    if (path.startsWith('/parcelles/')) {
      final id = int.parse(path.split('/').last);
      if (request.method == 'DELETE') {
        parcels.removeWhere((row) => row['id_parcelle'] == id);
      }
      return json({...body, 'id_parcelle': id});
    }
    if (path == '/cultures') return json({'id_culture': 55}, 201);
    if (path.startsWith('/parcelle-cultures/parcelle/')) return json(campaigns);
    if (path.endsWith('/reouvrir')) {
      parcels.single['statut_campagne'] = 'EN_COURS';
      return json(body);
    }
    if (path == '/parcelle-cultures') {
      if (parcels.isNotEmpty && parcels.last['statut_campagne'] != null) {
        parcels.last.addAll({
          'id_parcelle_culture': 10,
          'nom_culture': 'Tomate',
          'variete': 'Marmande',
          'statut_campagne': 'EN_COURS',
        });
      }
      return json(body, 201);
    }
    if (path.endsWith('/diagnostic-cloture')) return json({});
    if (path.endsWith('/cloturer')) {
      return json({
        'parcelleCulture': {'date_cloture': '2026-12-29'},
      }, 201);
    }
    if (path.startsWith('/exploitations')) {
      return json({...body, 'id_exploitation': 3});
    }
    return json({'message': 'Inconnu : $path'}, 404);
  });
}

LatLng _at(double east, double north) =>
    LatLng(33.8 + north / 111320, -5.36 + east / 92500);

FarmParcel _known({String? irrigation = 'Pivot'}) => FarmParcel(
  id: '40',
  backendId: 40,
  name: 'Parcelle 1',
  points: [_at(0, 0), _at(100, 0), _at(100, 100), _at(0, 100)],
  areaHa: 1.02,
  isSaved: true,
  details: ParcelDetails(
    culture: 'Ble tendre',
    variety: 'Amal',
    soilType: 'Tirs',
    irrigationMethod: irrigation,
  ),
);

Map<String, dynamic> _row(FarmParcel parcel) => {
  'id_parcelle': parcel.backendId,
  'nom_parcelle': parcel.name,
  'superficie_parcelle': parcel.areaHa,
  'coordonnees_polygone': parcel.toGeoJson(),
  'nom_culture': parcel.details.culture,
  'variete': parcel.details.variety,
  'type_sol': parcel.details.soilType,
  'methode_irrigation': parcel.details.irrigationMethod,
};

void _useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: page));
  await tester.pump();
  await tester.pump();
}

extension on _Server {
  /// La parcelle de [_known], une fois sa campagne de blé clôturée.
  void addClosedParcel() {
    parcels.add({
      ..._row(_known()),
      'id_parcelle_culture': 9,
      'statut_campagne': 'CLOTUREE',
    });
    campaigns.add({
      'id_parcelle_culture': 9,
      'nom_culture': 'Ble tendre',
      'variete': 'Amal',
      'date_debut': '2025-11-03',
      'date_fin': '2026-06-20',
      'statut_campagne': 'CLOTUREE',
    });
  }
}

/// Ouvre la fiche de la parcelle clôturée par-dessus une liste.
Future<void> _openClosed(WidgetTester tester, _Server server) async {
  await _open(tester, const Scaffold(body: Text('Liste des parcelles')));
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(
        MaterialPageRoute<bool>(
          builder: (_) => ParcelDetailsScreen(
            user: _user,
            exploitation: _farm,
            parcel: FarmParcel.fromBackend(
              jsonDecode(jsonEncode(server.parcels.single))
                  as Map<String, dynamic>,
            )!,
            api: ParcelleApi(client: server.client),
            tileLayers: const [],
          ),
        ),
      );
  await tester.pumpAndSettle();
}

/// Trace un carré autour du centre de la carte et ferme le contour.
Future<void> _trace(WidgetTester tester) async {
  final center = tester.getCenter(find.byType(FlutterMap));
  const corners = [
    Offset(-70, -50),
    Offset(70, -50),
    Offset(70, 50),
    Offset(-70, 50),
  ];
  for (final corner in corners) {
    await tester.tapAt(center + corner);
    await _settleTap(tester);
  }
  await tester.tap(find.text('Fermer le contour'));
  await tester.pump();
}

Future<void> _tapVisible(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// La carte traite un clic juste après l'avoir reçu.
Future<void> _settleTap(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump();
}

void main() {
  const phone = Size(390, 844);
  const desktop = Size(1366, 820);

  for (final size in [phone, desktop]) {
    testWidgets(
      'place la ferme puis passe aux parcelles, largeur ${size.width}',
      (tester) async {
        _useSize(tester, size);
        final server = _Server();
        CreatedExploitation? next;
        await _open(
          tester,
          ExploitationFormScreen(
            user: _user,
            api: ExploitationApi(client: server.client),
            tileLayers: const [],
            parcelsBuilder: (farm) {
              next = farm;
              return const Scaffold(body: Text('Parcelles ensuite'));
            },
          ),
        );
        await tester.tap(find.text('Continuer vers les parcelles'));
        await tester.pump();
        expect(find.text('Donnez un nom à votre exploitation'), findsOneWidget);
        expect(server.requests, isEmpty);

        await tester.enterText(
          find.widgetWithText(TextField, 'Domaine Aït Baha'),
          'Domaine du Nord',
        );
        await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
        await _settleTap(tester);
        expect(find.textContaining('Ferme placée'), findsOneWidget);
        await tester.tap(find.text('Continuer vers les parcelles'));
        await tester.pumpAndSettle();
        final sent = server.sent('POST', '/exploitations').single;
        expect(sent['nom_exploitation'], 'Domaine du Nord');
        expect(sent['latitude'], closeTo(SetupMap.country.latitude, 0.5));
        expect(next?.id, 3);

        // Revenir en arrière corrige la ferme au lieu d'en créer une seconde.
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continuer vers les parcelles'));
        await tester.pumpAndSettle();
        expect(server.sent('POST', '/exploitations'), hasLength(1));
        expect(server.sent('PUT', '/exploitations/3'), hasLength(1));
      },
    );

    testWidgets('trace, renseigne et termine, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server();
      await _open(
        tester,
        AddParcelsScreen(
          user: _user,
          exploitation: _farm,
          isSignUp: true,
          parcelleApi: ParcelleApi(client: server.client),
          exploitationApi: ExploitationApi(client: server.client),
          tileLayers: const [],
        ),
      );
      expect(find.text('Tracez votre première parcelle'), findsOneWidget);
      await _trace(tester);
      expect(find.textContaining('ha'), findsWidgets);
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enregistrer'));
      await tester.pump();
      expect(find.text('Choisissez la culture'), findsOneWidget);
      expect(find.text('Choisissez l’irrigation'), findsOneWidget);
      expect(server.sent('POST', '/parcelles'), isEmpty);

      await _tapVisible(tester, 'Choisir la culture');
      await tester.enterText(find.byType(TextField).last, 'tomate');
      await tester.pump();
      await tester.tap(find.text('Tomate').last);
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Marmande');
      await _tapVisible(tester, 'Goutte-à-goutte');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      final parcel = server.sent('POST', '/parcelles').single;
      expect(parcel['nom_parcelle'], 'Parcelle 1');
      expect(parcel['methode_irrigation'], 'Goutte-à-goutte');
      expect(parcel['type_sol'], isNull);
      final ring = (parcel['coordonnees_polygone'] as Map)['coordinates'][0];
      expect(ring, hasLength(5));
      expect(server.sent('POST', '/cultures').single, {
        'nom_culture': 'Tomate',
        'variete': 'Marmande',
      });

      // Deuxième parcelle : l'irrigation est reprise, la culture proposée.
      expect(find.text('Vos parcelles'), findsOneWidget);
      await _tapVisible(tester, 'Tracer une autre parcelle');
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(find.text('Vos parcelles'), findsOneWidget);

      await tester.tap(find.text('Terminer l’inscription'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(SetupDoneScreen), findsOneWidget);
      expect(find.text('Votre exploitation est\u00a0prête'), findsOneWidget);
      final totals = server.sent('PUT', '/exploitations/3').single;
      expect(totals['nombre_parcelle'], 1);
      expect(totals['superficie_exp'], greaterThan(0));
    });
  }

  testWidgets('un échec sur la culture ne crée pas de parcelle en double', (
    tester,
  ) async {
    _useSize(tester, desktop);
    final server = _Server()
      ..parcels.add(_row(_known()))
      ..broken.add('/cultures');
    await _open(
      tester,
      AddParcelsScreen(
        user: _user,
        exploitation: _farm,
        isSignUp: true,
        parcelleApi: ParcelleApi(client: server.client),
        exploitationApi: ExploitationApi(client: server.client),
        tileLayers: const [],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vos parcelles'), findsOneWidget);
    await _tapVisible(tester, 'Tracer une autre parcelle');
    await _trace(tester);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('repris de Parcelle 1'), findsOneWidget);
    await _tapVisible(tester, 'Blé tendre, Amal');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Création de la culture impossible'), findsOneWidget);

    server.broken.clear();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(server.sent('POST', '/parcelles'), hasLength(1));
    expect(server.sent('PUT', '/parcelles/'), hasLength(1));
    expect(server.sent('POST', '/parcelles').single, {
      'id_exploitation': 3,
      'nom_parcelle': 'Parcelle 2',
      'superficie_parcelle': isNotNull,
      'type_sol': 'Tirs',
      'methode_irrigation': 'Pivot',
      'coordonnees_polygone': isNotNull,
    });
    expect(find.text('Parcelle 2'), findsOneWidget);
  });

  testWidgets('une parcelle incomplète se complète avant de terminer', (
    tester,
  ) async {
    _useSize(tester, desktop);
    final server = _Server()..parcels.add(_row(_known(irrigation: null)));
    await _open(
      tester,
      AddParcelsScreen(
        user: _user,
        exploitation: _farm,
        isSignUp: true,
        parcelleApi: ParcelleApi(client: server.client),
        exploitationApi: ExploitationApi(client: server.client),
        tileLayers: const [],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('À compléter'), findsOneWidget);
    await tester.tap(find.text('Compléter Parcelle 1'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, 'Bour, sans irrigation');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final sent = server.sent('PUT', '/parcelles/40').single;
    expect(sent['methode_irrigation'], 'Bour');
    expect(sent['superficie_parcelle'], 1.02);
    expect(find.text('Terminer l’inscription'), findsOneWidget);
  });

  testWidgets('demande avant de perdre un contour tracé', (tester) async {
    _useSize(tester, phone);
    final server = _Server();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Accueil')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => AddParcelsScreen(
          user: _user,
          exploitation: _farm,
          parcelleApi: ParcelleApi(client: server.client),
          locate: () async => const LocationChoice(allowed: false),
          tileLayers: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _trace(tester);
    await navigator.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsNothing);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
    expect(server.sent('POST', '/parcelles'), isEmpty);
  });

  for (final size in [phone, desktop]) {
    testWidgets('modifie une parcelle existante, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server();
      await _open(
        tester,
        ParcelDetailsScreen(
          user: _user,
          exploitation: _farm,
          parcel: _known(),
          api: ParcelleApi(client: server.client),
          tileLayers: const [],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modifier le contour'));
      await tester.pumpAndSettle();
      expect(find.text('Contour de la parcelle'), findsOneWidget);
      await tester.tap(find.text('Valider le contour'));
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Aspersion');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      final sent = server.sent('PUT', '/parcelles/40').single;
      expect(sent['methode_irrigation'], 'Aspersion');
      expect(sent['superficie_parcelle'], 1.02);
      expect(sent['type_sol'], 'Tirs');
    });

    testWidgets('la fiche mène au suivi, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server()..addClosedParcel();
      await _openClosed(tester, server);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Voir le bilan de campagne'), lessThan(top('Suivi')));
      for (final entry in ['Travaux', 'Coûts', 'Marge']) {
        expect(find.text(entry), findsOneWidget);
        expect(top(entry), lessThan(top('Nom de la parcelle')));
      }

      // Rien n'a changé : ni question, ni envoi, on revient à la liste.
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Modifier une campagne clôturée ?'), findsNothing);
      expect(server.sent('PUT', '/parcelles/40'), isEmpty);
      expect(find.text('Liste des parcelles'), findsOneWidget);
    });

    testWidgets('clôturer ouvre le bilan, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server();
      await _open(
        tester,
        ParcelDetailsScreen(
          user: _user,
          exploitation: _farm,
          parcel: _known().copyWith(parcelleCultureId: 9),
          api: ParcelleApi(client: server.client),
          tileLayers: const [],
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Clôturer la campagne');
      await tester.tap(find.text('Clôturer'));
      await tester.pumpAndSettle();
      expect(
        server.sent('POST', '/parcelle-cultures/9/cloturer'),
        hasLength(1),
      );
      expect(find.text('Bilan de campagne'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour').last);
      await tester.pumpAndSettle();
      // De retour sur la fiche, le bilan est en haut, sans rien faire défiler.
      expect(find.text('Clôturer la campagne'), findsNothing);
      expect(
        find.text('Voir le bilan de campagne').hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('commence la campagne suivante, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server()..addClosedParcel();
      await _openClosed(tester, server);
      await _tapVisible(
        tester,
        size.width < 600
            ? 'Nouvelle campagne'
            : 'Commencer une nouvelle campagne',
      );
      expect(find.text('Nouvelle campagne'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Commencer'));
      await tester.pumpAndSettle();
      expect(find.text('Choisissez la culture'), findsOneWidget);
      expect(server.sent('POST', '/parcelle-cultures'), isEmpty);

      await _tapVisible(tester, 'Choisir la culture');
      await tester.enterText(find.byType(TextField).last, 'tomate');
      await tester.pump();
      await tester.tap(find.text('Tomate').last);
      await tester.pumpAndSettle();
      await _tapVisible(tester, 'Marmande');
      await tester.tap(find.text('Commencer'));
      await tester.pumpAndSettle();

      final sent = server.sent('POST', '/parcelle-cultures').single;
      expect(sent['id_parcelle'], 40);
      expect(sent['id_culture'], 55);
      expect(sent['date_debut'], isNotNull);
      expect(sent['precedent_cultural'], 'Ble tendre');
      // La fiche montre la nouvelle culture, et garde l'ancienne campagne.
      expect(find.text('Nouvelle campagne commencée.'), findsOneWidget);
      expect(find.text('Clôturer la campagne'), findsOneWidget);
      expect(find.text('Campagnes précédentes'), findsOneWidget);
      expect(find.text('Blé tendre, Amal'), findsOneWidget);
    });

    testWidgets('rouvre une campagne, largeur ${size.width}', (tester) async {
      _useSize(tester, size);
      final server = _Server()..addClosedParcel();
      await _openClosed(tester, server);
      await _tapVisible(tester, 'Rouvrir cette campagne');
      await tester.tap(find.text('Rouvrir'));
      await tester.pumpAndSettle();
      expect(find.text('Campagne rouverte.'), findsOneWidget);
      expect(find.text('Clôturer la campagne'), findsOneWidget);
      expect(find.text('Voir le bilan de campagne'), findsNothing);
    });

    testWidgets('supprime après avoir écrit le nom, largeur ${size.width}', (
      tester,
    ) async {
      _useSize(tester, size);
      final server = _Server()..addClosedParcel();
      await _openClosed(tester, server);
      await tester.tap(find.byTooltip('Autres actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer la parcelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(server.sent('DELETE', '/parcelles/40'), isEmpty);

      await tester.enterText(find.byType(TextField).last, 'parcelle 1');
      await tester.pump();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(server.sent('DELETE', '/parcelles/40'), hasLength(1));
      expect(find.text('Liste des parcelles'), findsOneWidget);
    });
  }
}
