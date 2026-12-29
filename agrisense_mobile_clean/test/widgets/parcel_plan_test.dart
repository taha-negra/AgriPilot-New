import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/state/parcel_shape_book.dart';
import 'package:agrisense_mobile_clean/theme/crop_colors.dart';
import 'package:agrisense_mobile_clean/widgets/home/farm_satellite_map.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_plan/farm_plan_parcel.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_plan/parcel_geometry.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_plan/parcel_thumbnail.dart';
import 'package:agrisense_mobile_clean/widgets/task_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// Rectangle de [width] x [height] mètres, dont le coin sud-ouest est décalé.
List<LatLng> _field(
  double width,
  double height, {
  double east = 0,
  double north = 0,
}) {
  const perLatitude = 111320.0;
  const latitude =
      0.0; // À l'équateur, un degré vaut autant dans les deux sens.
  LatLng at(double x, double y) =>
      LatLng(latitude + (north + y) / perLatitude, (east + x) / perLatitude);
  return [at(0, 0), at(width, 0), at(width, height), at(0, height)];
}

FarmPlanParcel _parcel(String name, String crop, List<LatLng> points) {
  return FarmPlanParcel(name: name, points: points, crop: crop, areaHa: 1);
}

Future<void> _pumpMap(
  WidgetTester tester,
  Widget map, {
  double width = 430,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListView(children: [SizedBox(height: 380, child: map)]),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Géométrie du plan', () {
    test('garde les proportions réelles du terrain', () {
      const size = Size(400, 400);
      final outline = ParcelGeometry.fit(_field(200, 100), size);
      final bounds = ParcelGeometry.boundsOf(outline);
      expect(bounds.width / bounds.height, closeTo(2, 0.01));
      expect(bounds.width, closeTo(400, 0.01));
      expect(bounds.center.dy, closeTo(200, 0.01));
    });

    test('place le nord en haut', () {
      final origin = _field(100, 100).first;
      final south = ParcelGeometry.toMeters(_field(100, 100), origin);
      final north = ParcelGeometry.toMeters(
        _field(100, 100, north: 120),
        origin,
      );
      expect(
        ParcelGeometry.centroidOf(north).dy,
        lessThan(ParcelGeometry.centroidOf(south).dy),
      );
    });

    test('ignore les contours absents ou incomplets', () {
      const size = Size(300, 300);
      expect(ParcelGeometry.fit(const [], size), isEmpty);
      expect(
        ParcelGeometry.fit(_field(100, 100).take(2).toList(), size),
        isEmpty,
      );
    });
  });

  group('Couleurs des cultures', () {
    test('ne dépendent ni des accents, ni de la casse, ni de la variété', () {
      final tomato = CropColors.of('tomate').color;
      expect(CropColors.of('TOMATE').color, tomato);
      expect(CropColors.of('Tomates cerises').color, tomato);
      expect(CropColors.of('Blé dur').color, CropColors.of('ble').color);
    });

    test('restent stables pour une culture non répertoriée', () {
      expect(CropColors.of('Safran').color, CropColors.of('safran').color);
      expect(CropColors.of(null).color, CropColors.fallow.color);
    });
  });

  test('Le carnet des contours oublie l’exploitation précédente', () {
    FarmParcel parcel(int id, String name) => FarmParcel(
      id: '$id',
      backendId: id,
      name: name,
      points: _field(100, 100),
      areaHa: 1,
      isSaved: true,
    );
    final book = ParcelShapeBook();
    book.replaceWith([parcel(1, 'Le Puits')]);
    expect(book.find(id: 1), isNotNull);
    expect(book.find(name: ' le puits '), isNotNull);
    book.replaceWith([parcel(2, 'La Source')]);
    expect(book.find(id: 1), isNull);
    expect(book.find(name: 'Le Puits'), isNull);
  });

  group('Carte de l’accueil', () {
    final parcels = [
      _parcel('Le Puits', 'Tomate', _field(100, 100)),
      _parcel('La Source', 'Oignon', _field(100, 100, east: 100)),
    ];

    testWidgets('sélectionne puis ouvre la parcelle touchée', (tester) async {
      final selected = <int>[];
      final opened = <int>[];
      final controller = MapController();
      await _pumpMap(
        tester,
        FarmSatelliteMap(
          controller: controller,
          parcels: parcels,
          selectedIndex: 0,
          onSelect: selected.add,
          onOpen: opened.add,
          tileLayers: const [],
        ),
      );
      expect(find.text('Puits'), findsNothing);
      expect(find.text('Le Puits'), findsNWidgets(2));

      final map = tester.getRect(find.byType(FlutterMap));
      Future<void> tapOn(int index) async {
        final center = parcels[index].points[0];
        final camera = controller.camera;
        final at = camera.latLngToScreenOffset(
          LatLng(center.latitude + 0.00015, center.longitude + 0.00045),
        );
        await tester.tapAt(map.topLeft + at);
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tapOn(1);
      expect(selected, [1]);
      await tapOn(0);
      expect(opened, [0]);
    });

    for (final width in [390.0, 1000.0]) {
      testWidgets(
        'écrit sur les parcelles ce que l’on choisit, en ${width.round()} px',
        (tester) async {
          await _pumpMap(
            tester,
            FarmSatelliteMap(
              controller: MapController(),
              parcels: [
                FarmPlanParcel(
                  name: 'Le Puits',
                  points: _field(100, 100),
                  crop: 'Tomate',
                  areaHa: 1.25,
                  task: 'Irrigation',
                  taskStatus: TaskStatus.late,
                  margin: 1200,
                ),
                FarmPlanParcel(
                  name: 'La Source',
                  points: _field(100, 100, east: 400),
                  areaHa: 2.5,
                  margin: -300,
                ),
              ],
              selectedIndex: 0,
              onSelect: (_) {},
              onOpen: (_) {},
              tileLayers: const [],
            ),
            width: width,
          );

          Future<void> choose(String topic) async {
            if (width < 600) {
              await tester.tap(
                find.byTooltip('Choisir ce que la carte montre'),
              );
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text(topic).last);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          Finder onMap(String text) => find.descendant(
            of: find.byType(MarkerLayer),
            matching: find.textContaining(text),
          );
          expect(onMap('Le Puits'), findsOneWidget);
          await choose('Surfaces');
          expect(onMap('2,50'), findsOneWidget);
          await choose('Cultures');
          expect(onMap('Tomate'), findsOneWidget);
          expect(onMap('Sans culture'), findsOneWidget);
          await choose('Travaux');
          expect(onMap('Irrigation, en retard'), findsOneWidget);
          expect(onMap('Rien à faire'), findsOneWidget);
          await choose('Marges');
          expect(onMap('300'), findsOneWidget);
          await choose('Noms');
          expect(onMap('La Source'), findsOneWidget);
        },
      );
    }

    testWidgets('ne propose que les informations connues', (tester) async {
      await _pumpMap(
        tester,
        FarmSatelliteMap(
          controller: MapController(),
          parcels: parcels,
          selectedIndex: 0,
          onSelect: (_) {},
          onOpen: (_) {},
          tileLayers: const [],
        ),
      );
      await tester.tap(find.byTooltip('Choisir ce que la carte montre'));
      await tester.pumpAndSettle();
      expect(find.text('Cultures'), findsOneWidget);
      expect(find.text('Travaux'), findsNothing);
      expect(find.text('Marges'), findsNothing);
    });

    testWidgets('cache les noms qui se chevauchent', (tester) async {
      await _pumpMap(
        tester,
        FarmSatelliteMap(
          controller: MapController(),
          parcels: [
            _parcel('Le Puits', 'Tomate', _field(40, 40)),
            _parcel('La Source', 'Oignon', _field(40, 40, east: 40)),
            _parcel('Le Verger', 'Olive', _field(40, 40, east: 1500)),
          ],
          selectedIndex: 1,
          onSelect: (_) {},
          onOpen: (_) {},
          tileLayers: const [],
        ),
      );
      // La parcelle choisie est aussi nommée dans le bandeau du bas.
      expect(find.text('La Source'), findsNWidgets(2));
      expect(find.text('Le Puits'), findsNothing);
      expect(find.text('Le Verger'), findsOneWidget);
    });

    testWidgets('ne charge la carte que lorsque l’accueil s’affiche', (
      tester,
    ) async {
      final controller = MapController();
      final tab = ValueNotifier(1);
      addTearDown(tab.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: tab,
            builder: (_, index, _) => IndexedStack(
              index: index,
              children: [
                Material(
                  child: FarmSatelliteMap(
                    controller: controller,
                    parcels: parcels,
                    selectedIndex: 0,
                    onSelect: (_) {},
                    onOpen: (_) {},
                    tileLayers: const [],
                  ),
                ),
                const Text('Économie'),
              ],
            ),
          ),
        ),
      );
      final map = find.byType(FlutterMap, skipOffstage: false);
      expect(map, findsNothing);

      tab.value = 0;
      await tester.pump();
      expect(map, findsOneWidget);
      final bounds = controller.camera.visibleBounds;
      for (final parcel in parcels) {
        expect(parcel.points.every(bounds.contains), isTrue);
      }
      expect(controller.camera.zoom, greaterThan(15));

      // Revenir sur un autre onglet ne la recrée pas.
      final zoom = controller.camera.zoom;
      tab.value = 1;
      await tester.pump();
      tab.value = 0;
      await tester.pumpAndSettle();
      expect(map, findsOneWidget);
      expect(controller.camera.zoom, zoom);
    });
  });

  testWidgets('une parcelle sans contour garde une vignette', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            const ParcelThumbnail(parcelName: 'Inconnue'),
            ParcelThumbnail(points: _field(150, 90)),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.map_outlined), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
