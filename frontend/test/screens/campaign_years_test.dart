import 'dart:convert';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/screens/cost_details_screen.dart';
import 'package:agrisense_mobile_clean/screens/sales_screen.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/widgets/campaign_years.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Coûts et Ventes montrent une campagne à la fois, comme Marges : deux années
/// ne s'additionnent jamais.
void main() {
  const user = AppUser(
    id: 1,
    nom: 'Alaoui',
    prenom: 'Karim',
    email: 'karim@essai.test',
  );
  const farm = CreatedExploitation(id: 1, name: 'Ferme', parcelCount: 1);
  const parcel = FarmParcel(
    id: '1',
    backendId: 1,
    name: 'Grand Chemin',
    points: [],
    areaHa: 2,
    isSaved: true,
  );

  Map<String, Object?> sale(int id, String date, int amount) => {
    'id_vente': id,
    'produit_vendu': 'Tomate',
    'date_vente': date,
    'quantite_vendue': 1000,
    'unite_quantite': 'kg',
    'montant_total_recu_mad': amount,
    'total_charges_vente': 100,
  };

  Map<String, Object?> operation(int id, String date, String name, int cost) =>
      {
        'id_operation': id,
        'date_operation': date,
        'type_operation': name,
        'cout_intrants': cost,
      };

  Future<void> open(
    WidgetTester tester,
    Widget page,
    List<Map<String, Object?>> rows,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(theme: buildAppTheme(), home: page),
        );
        await tester.pumpAndSettle();
      },
      () => MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(jsonEncode(rows)),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
  }

  test('les années se lisent dans les dates, la plus récente d’abord', () {
    expect(
      campaignYears(['2025-07-14', null, '', '2026-01-02', '2025-12-31']),
      [2026, 2025],
    );
  });

  testWidgets('les ventes de deux campagnes ne s’additionnent pas', (
    tester,
  ) async {
    await open(tester, const SalesScreen(user: user, exploitation: farm), [
      sale(1, '2026-08-07', 9000),
      sale(2, '2026-08-21', 3000),
      sale(3, '2025-12-13', 5000),
    ]);
    expect(find.textContaining('2 ventes'), findsOneWidget);
    expect(find.textContaining(RegExp(r'2\s000\skg')), findsOneWidget);

    await tester.tap(find.text('Campagne 2025'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 vente'), findsOneWidget);
    expect(find.textContaining(RegExp(r'1\s000\skg')), findsWidgets);
  });

  testWidgets('une seule campagne : pas de choix à faire', (tester) async {
    await open(tester, const SalesScreen(user: user, exploitation: farm), [
      sale(1, '2026-08-07', 9000),
    ]);
    expect(find.textContaining('1 vente'), findsOneWidget);
    expect(find.textContaining('Campagne'), findsNothing);
  });

  testWidgets('les coûts de deux campagnes ne s’additionnent pas', (
    tester,
  ) async {
    await open(
      tester,
      const CostDetailsScreen(user: user, exploitation: farm, parcel: parcel),
      [
        operation(1, '2026-05-02', 'Labour', 1200),
        operation(2, '2025-07-02', 'Buttage', 700),
        operation(3, '2025-08-02', 'Semis', 300),
      ],
    );
    expect(find.text('Labour'), findsOneWidget);
    expect(find.text('Buttage'), findsNothing);

    await tester.tap(find.text('Campagne 2025'));
    await tester.pumpAndSettle();
    expect(find.text('Labour'), findsNothing);
    expect(find.text('Buttage'), findsOneWidget);
    expect(find.textContaining('2 opérations'), findsOneWidget);
  });
}
