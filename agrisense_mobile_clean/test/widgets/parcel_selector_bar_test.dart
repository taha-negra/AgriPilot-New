import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_selector_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  testWidgets(
    'ParcelSelectorBar permet de rechercher et choisir une parcelle',
    (tester) async {
      final parcels = [
        _parcel(id: 1, name: 'Parcelle Nord', culture: 'Oignon'),
        _parcel(id: 2, name: 'Parcelle Sud', culture: 'Tomate'),
        // La recherche n'apparaît que dans une longue liste.
        for (var id = 3; id < 9; id += 1)
          _parcel(id: id, name: 'Terrain $id', culture: 'Tomate'),
      ];
      FarmParcel? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ParcelSelectorBar(
              parcels: parcels,
              selectedParcel: parcels.first,
              onSelected: (parcel) => selected = parcel,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Parcelle Nord'));
      await tester.pumpAndSettle();

      expect(find.text('Choisir une parcelle'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'sud');
      await tester.pumpAndSettle();

      expect(find.text('Parcelle Sud'), findsOneWidget);
      await tester.tap(find.text('Parcelle Sud'));
      await tester.pumpAndSettle();

      expect(selected?.name, 'Parcelle Sud');
    },
  );

  testWidgets('ParcelSelectorBar affiche un etat vide de recherche', (
    tester,
  ) async {
    final parcels = [
      _parcel(id: 1, name: 'Parcelle Nord', culture: 'Oignon'),
      _parcel(id: 2, name: 'Parcelle Sud', culture: 'Tomate'),
      // La recherche n'apparaît que dans une longue liste.
      for (var id = 3; id < 9; id += 1)
        _parcel(id: id, name: 'Terrain $id', culture: 'Tomate'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ParcelSelectorBar(
            parcels: parcels,
            selectedParcel: parcels.first,
            onSelected: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('Parcelle Nord'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'inconnue');
    await tester.pumpAndSettle();

    expect(
      find.text('Aucune parcelle ne correspond à cette recherche.'),
      findsOneWidget,
    );
  });
}

FarmParcel _parcel({
  required int id,
  required String name,
  required String culture,
}) {
  return FarmParcel(
    id: '$id',
    backendId: id,
    name: name,
    points: const [LatLng(33.0, -7.0), LatLng(33.0, -7.1), LatLng(33.1, -7.1)],
    areaHa: 1.2,
    isSaved: true,
    details: ParcelDetails(culture: culture, variety: 'Standard'),
  );
}
