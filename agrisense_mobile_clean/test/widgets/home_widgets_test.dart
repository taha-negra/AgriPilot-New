import 'package:agrisense_mobile_clean/widgets/home/empty_parcels_card.dart';
import 'package:agrisense_mobile_clean/widgets/home/home_error.dart';
import 'package:agrisense_mobile_clean/widgets/home/map_info_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('EmptyParcelsCard affiche le CTA et declenche onAddParcels', (
    tester,
  ) async {
    var added = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyParcelsCard(onAddParcels: () => added = true),
        ),
      ),
    );
    expect(find.text('Ajouter des parcelles'), findsOneWidget);
    await tester.tap(find.text('Ajouter des parcelles'));
    expect(added, isTrue);
  });

  testWidgets('HomeError affiche message et bouton Reessayer', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeError(
            message: 'Probleme reseau',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );
    expect(find.text('Probleme reseau'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    expect(retried, isTrue);
  });

  testWidgets('MapInfoLine affiche "Label : valeur"', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MapInfoLine(label: 'Superficie', value: '2.12 ha'),
        ),
      ),
    );
    expect(find.textContaining('Superficie'), findsOneWidget);
    expect(find.textContaining('2.12 ha'), findsOneWidget);
  });
}
