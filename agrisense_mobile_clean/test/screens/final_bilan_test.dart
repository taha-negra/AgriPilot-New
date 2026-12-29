import 'dart:convert';

import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/screens/final_campaign_bilan_screen.dart';
import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Le bilan de campagne se lit sur téléphone comme sur ordinateur.
void main() {
  FarmParcel parcel(String status) => FarmParcel(
    id: '1',
    backendId: 1,
    parcelleCultureId: 4,
    name: 'Grand Chemin',
    points: const [],
    areaHa: 2,
    isSaved: true,
    campaignStatus: status,
  );

  Map<String, Object?> operation(String name, int cost) => {
    'date': '2026-05-02',
    'operation': name,
    'coutTotal': cost,
  };

  final answer = {
    'idParcelle': 1,
    'idParcelleCulture': 4,
    'nomParcelle': 'Grand Chemin',
    'culture': 'Tomate',
    'variete': 'Roma',
    'surface': 2,
    'dateDebut': '2026-03-01',
    'dateFin': '2026-09-20',
    'dateCloture': '2026-09-25',
    'synthese': {
      'recettesTotales': 100000,
      'coutsDirects': 40000,
      'chargesVente': 5000,
      'coutsFixesImputes': 15000,
      'coutTotal': 60000,
      'margeBrute': 60000,
      'margeApresChargesVente': 55000,
      'margeComplete': 40000,
      'nombreVentes': 1,
      'nombreOperations': 7,
    },
    'syntheseCharges': {
      'intrants': 25000,
      'equipements': 9000,
      'carburant': 2000,
      'mainOeuvreOccasionnelle': 4000,
      'mainOeuvrePermanenteImputee': 15000,
      'autres': 0,
      'chargesVente': 5000,
    },
    'production': {
      'nombreRecoltes': 1,
      'nombreVentes': 1,
      'unite': 'kg',
      'quantiteRecoltee': 80000,
      'quantiteVendue': 80000,
      'quantiteRestante': 0,
      'prixVenteMoyen': 1.25,
    },
    'ventes': [
      {
        'date': '2026-09-12',
        'produit': 'Tomate',
        'quantite': 80000,
        'unite': 'kg',
        'prixUnitaire': 1.25,
        'montantTotal': 100000,
        'client': 'Marché de gros',
      },
    ],
    'couts': [
      operation('Observation', 0),
      operation('Buttage', 1000),
      operation('Labour', 9000),
      operation('Irrigation', 3000),
      operation('Fertilisation', 20000),
      operation('Traitement', 5000),
      operation('Recolte', 2000),
    ],
  };

  final saved = <String>[];

  Future<void> open(WidgetTester tester, Size size, FarmParcel parcel) async {
    saved.clear();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient(
      (_) async => http.Response.bytes(
        utf8.encode(jsonEncode(answer)),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: FinalCampaignBilanScreen(
          parcel: parcel,
          api: EconomicMarginApi(client: client),
          saveFile: (bytes, {required name, required mimeType}) async {
            saved.add('$mimeType $name ${bytes.length > 10000}');
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (device, size) in [
    ('ordinateur', const Size(1366, 2600)),
    ('téléphone', const Size(375, 4200)),
  ]) {
    testWidgets('le bilan tient sur $device', (tester) async {
      await open(tester, size, parcel('CLOTUREE'));
      expect(tester.takeException(), isNull);
      expect(find.text('Marge nette'), findsWidgets);
      expect(find.textContaining('Clôturée le 25'), findsOneWidget);
      expect(find.text('Rendement'), findsOneWidget);
      // Les cinq plus chères, de la plus chère à la moins chère.
      expect(find.text('Observation'), findsNothing);
      expect(find.text('Buttage'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Fertilisation')).dy,
        lessThan(tester.getTopLeft(find.text('Labour')).dy),
      );
    });
  }

  testWidgets('le bilan se télécharge en PDF', (tester) async {
    await open(tester, const Size(375, 812), parcel('CLOTUREE'));
    // Le dessin du PDF prend un vrai temps, hors de l'horloge du test.
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Télécharger en PDF'));
      for (var i = 0; i < 100 && saved.isEmpty; i += 1) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    expect(saved, ['application/pdf Bilan Grand Chemin 2026.pdf true']);
    await tester.pumpAndSettle();
    expect(find.text('Bilan téléchargé'), findsOneWidget);
    expect(find.byTooltip('Télécharger en PDF'), findsOneWidget);
  });

  testWidgets('une campagne en cours n’a pas encore de bilan', (tester) async {
    await open(tester, const Size(375, 812), parcel('EN_COURS'));
    expect(find.byTooltip('Télécharger en PDF'), findsNothing);
    expect(find.text('La campagne est en cours'), findsOneWidget);
  });
}
