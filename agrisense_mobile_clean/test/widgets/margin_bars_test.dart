import 'package:agrisense_mobile_clean/screens/margin_year_history_screen.dart';
import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:agrisense_mobile_clean/widgets/margin/margin_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

EconomicParcelMargin _margin({
  double revenue = 246700,
  double direct = 78103,
  double sales = 9800,
  double? fixed = 35361,
}) {
  final gross = revenue - direct;
  return EconomicParcelMargin.fromJson({
    'idParcelle': 1,
    'nomParcelle': 'Parcelle Nord',
    'culture': 'Tomate',
    'recettes': revenue,
    'coutsDirects': direct,
    'chargesVente': sales,
    'coutsFixesImputes': fixed,
    'margeBrute': gross,
    'margeComplete': fixed == null ? null : gross - sales - fixed,
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('la cascade va des recettes à la marge nette', (tester) async {
    await _pump(tester, MarginCascade(margin: _margin()));

    expect(find.text('246 700 MAD'), findsOneWidget);
    expect(find.text('−78 103 MAD'), findsOneWidget);
    expect(find.text('−9 800 MAD'), findsOneWidget);
    expect(find.text('−35 361 MAD'), findsOneWidget);
    expect(find.text('Marge nette'), findsOneWidget);
    expect(find.text('123 436 MAD'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la cascade s’arrête à la marge brute sans coût fixe', (
    tester,
  ) async {
    await _pump(
      tester,
      MarginCascade(margin: _margin(revenue: 0, direct: 5000, fixed: null)),
    );

    expect(find.text('Marge brute'), findsOneWidget);
    expect(find.text('Charges fixes'), findsNothing);
    // La charge, puis la perte qui en résulte.
    expect(find.text('−5 000 MAD'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('l’historique montre chaque année, la plus récente d’abord', (
    tester,
  ) async {
    EconomicMarginYearHistory year(int year, double revenue, double charges) =>
        EconomicMarginYearHistory.fromJson({
          'annee': year,
          'recettes': revenue,
          'charges': charges,
          'marge': revenue - charges,
          'statut': year == 2026 ? 'PROVISOIRE' : 'FINAL',
        });
    await _pump(
      tester,
      YearMargins(rows: [year(2025, 40000, 52000), year(2026, 90000, 30000)]),
    );

    expect(
      tester.getTopLeft(find.text('2026')).dy,
      lessThan(tester.getTopLeft(find.text('2025')).dy),
    );
    expect(find.text('60 000 MAD'), findsOneWidget);
    expect(find.text('12 000 MAD'), findsOneWidget);
    expect(find.text('de perte'), findsOneWidget);
    expect(find.text('Résultat final'), findsOneWidget);
    expect(find.text('Résultat provisoire'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
