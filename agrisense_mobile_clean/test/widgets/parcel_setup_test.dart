import 'package:agrisense_mobile_clean/models/crop_catalog.dart';
import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_plan/parcel_geometry.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/crop_picker.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/outline_draft.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/outline_editor.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/outline_panel.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/parcel_form.dart';
import 'package:agrisense_mobile_clean/widgets/parcel_setup/setup_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;

const _origin = LatLng(33.8, -5.36);

/// Point à [east] et [north] mètres de l'origine, à peu près.
LatLng _at(double east, double north) =>
    LatLng(_origin.latitude + north / 111320, _origin.longitude + east / 92500);

List<LatLng> _square(double side, {double east = 0}) => [
  _at(east, 0),
  _at(east + side, 0),
  _at(east + side, side),
  _at(east, side),
];

FarmParcel _parcel(String name, List<LatLng> points) =>
    FarmParcel(id: name, name: name, points: points, areaHa: 1, isSaved: true);

/// La carte traite un clic juste après l'avoir reçu.
Future<void> _settleTap(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump();
}

void main() {
  group('Contour', () {
    test('se ferme à partir de trois coins et mesure la surface', () {
      final draft = OutlineDraft();
      _square(100).take(2).forEach(draft.add);
      expect(draft.canClose, isFalse);
      _square(100).skip(2).forEach(draft.add);
      expect(draft.canClose, isTrue);
      draft.close();
      expect(draft.isValid, isTrue);
      expect(draft.areaHa, closeTo(1, 0.02));
      expect(draft.perimeter, closeTo(400, 4));
      draft.add(_at(500, 500));
      expect(draft.length, 4, reason: 'un contour fermé ne prend plus de coin');
    });

    test('annule chaque action, un déplacement comptant pour une seule', () {
      final draft = OutlineDraft(_square(100));
      final before = draft.points;
      expect(draft.canUndo, isFalse);
      draft.startMove();
      draft
        ..move(0, _at(-10, -10))
        ..move(0, _at(-20, -20));
      draft.insertOn(0, _at(50, -30));
      expect(draft.length, 5);
      draft.undo();
      draft.undo();
      expect(draft.points, before);
      expect(draft.canUndo, isFalse);
      draft.clear();
      expect(draft.isEmpty, isTrue);
      draft.undo();
      expect(draft.isClosed, isTrue);
    });

    test('refuse les côtés croisés et les surfaces ratées', () {
      final corners = _square(100);
      final crossed = OutlineDraft([
        corners[0],
        corners[2],
        corners[1],
        corners[3],
      ]);
      expect(crossed.crossingSides, {0, 2});
      expect(crossed.isValid, isFalse);
      expect(OutlineDraft(_square(100)).crossingSides, isEmpty);
      expect(OutlineDraft(_square(4)).isTooSmall, isTrue);
    });

    test('garde au moins trois coins', () {
      final draft = OutlineDraft(_square(100))..select(1);
      draft.removeSelected();
      expect(draft.length, 3);
      draft.select(0);
      expect(draft.canRemoveSelected, isFalse);
      draft.removeSelected();
      expect(draft.length, 3);
    });

    test('signale un vrai recouvrement, pas une limite commune', () {
      final draft = OutlineDraft(_square(100));
      final beside = _parcel('Nord', _square(100, east: 100));
      final over = _parcel('Sud', _square(100, east: 50));
      expect(OutlinePanel.coveredBy(draft, [beside]), isNull);
      expect(OutlinePanel.coveredBy(draft, [beside, over])?.name, 'Sud');
      final origin = _origin;
      expect(
        ParcelGeometry.overlapShare(
          ParcelGeometry.toMeters(draft.points, origin),
          ParcelGeometry.toMeters(over.points, origin),
        ),
        closeTo(0.5, 0.06),
      );
    });
  });

  group('Carte de tracé', () {
    late OutlineDraft draft;
    late MapController controller;

    Future<void> open(
      WidgetTester tester, {
      List<FarmParcel> parcels = const [],
      List<LatLng> points = const [],
    }) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      draft = OutlineDraft(points);
      controller = MapController();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: SetupMap(
              controller: controller,
              initialCenter: _at(50, 50),
              initialZoom: 17,
              parcels: parcels,
              draft: draft,
              onCloseOutline: draft.close,
              tileLayers: const [],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Offset screen(LatLng point) =>
        controller.camera.latLngToScreenOffset(point);

    testWidgets('pose un coin par clic, sans attendre, puis se ferme', (
      tester,
    ) async {
      await open(tester);
      for (final corner in _square(100)) {
        await tester.tapAt(screen(corner));
        await _settleTap(tester);
      }
      expect(draft.length, 4);
      expect(draft.isClosed, isFalse);
      await tester.tapAt(screen(draft.points.first));
      await _settleTap(tester);
      expect(draft.isClosed, isTrue);
      expect(draft.length, 4);
      expect(draft.areaHa, closeTo(1, 0.03));
    });

    testWidgets('déplace un coin sans déplacer la carte', (tester) async {
      await open(tester, points: _square(100));
      final center = controller.camera.center;
      final before = screen(draft.points[2]);
      await tester.dragFrom(before, const Offset(40, -30));
      await tester.pump();
      final moved = screen(draft.points[2]);
      expect((moved - before - const Offset(40, -30)).distance, lessThan(1));
      expect(controller.camera.center, center);
      draft.undo();
      expect((screen(draft.points[2]) - before).distance, lessThan(1));
    });

    testWidgets('ajoute un coin en tirant le milieu d’un côté', (tester) async {
      await open(tester, points: _square(100));
      final middle = (screen(draft.points[0]) + screen(draft.points[1])) / 2;
      await tester.dragFrom(middle, const Offset(0, 40));
      await tester.pump();
      expect(draft.length, 5);
      expect(
        (screen(draft.points[1]) - middle - const Offset(0, 40)).distance,
        lessThan(1),
      );
    });

    testWidgets('colle un coin à celui de la parcelle voisine', (tester) async {
      final neighbour = _parcel('Nord', _square(100, east: 100));
      await open(tester, parcels: [neighbour]);
      final corner = neighbour.points.first;
      await tester.tapAt(screen(corner) + const Offset(6, -5));
      await _settleTap(tester);
      expect(draft.points.single, corner);
      await tester.tapAt(screen(corner) + const Offset(-90, 0));
      await _settleTap(tester);
      expect(draft.points.last, isNot(corner));
    });

    testWidgets('ne corrige rien quand le contour est fini', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FlutterMap(
            options: MapOptions(initialCenter: _at(50, 50), initialZoom: 17),
            children: [
              OutlineEditor(
                draft: draft = OutlineDraft(_square(100)),
                cursor: ValueNotifier(null),
                onClose: () {},
                locked: true,
                spotlight: true,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(OutlineEditor), const Offset(30, 30));
      expect(draft.points, _square(100));
    });
  });

  group('Réponses d’une parcelle', () {
    test('ne choisit rien à la place de l’agriculteur', () {
      final form = ParcelFormController(name: 'Parcelle 1');
      expect(form.submit(), isNull);
      expect(form.cropProblem, isNotNull);
      expect(form.irrigationProblem, isNotNull);
      expect(form.varietyProblem, isNull, reason: 'la culture vient d’abord');
      form.chooseCrop('Ble tendre');
      expect(form.varietyProblem, isNotNull);
      form
        ..chooseVariety('Amal')
        ..chooseIrrigation('Bour');
      final answers = form.submit()!;
      expect(answers.details.culture, 'Ble tendre');
      expect(answers.details.soilType, isNull);
      expect(answers.details.isComplete, isTrue);
    });

    test('garde ce qui était enregistré, même hors des listes', () {
      const details = ParcelDetails(
        culture: 'Safran',
        variety: 'Taliouine',
        irrigationMethod: 'goutte-a-goutte',
        soilType: 'Calcaire',
        sameCultureTreatment: 'parcelles_distinctes',
        sameCultureGroupCode: 'exp-1',
      );
      final form = ParcelFormController(name: 'Haut', details: details);
      expect(form.isOtherVariety, isTrue);
      expect(form.isChanged, isFalse);
      final saved = form.submit()!.details;
      expect(saved.variety, 'Taliouine');
      expect(saved.soilType, 'Calcaire');
      expect(saved.sameCultureTreatment, 'parcelles_distinctes');
      expect(saved.sameCultureGroupCode, 'exp-1');
      form.chooseCrop('Tomate');
      expect(form.variety, isNull, reason: 'la variété suit la culture');
      expect(form.isChanged, isTrue);
    });

    test('refuse un nom vide ou déjà pris', () {
      final form = ParcelFormController(
        name: 'PARCELLE 1',
        takenNames: ['Parcelle 1'],
      );
      form.submit();
      expect(form.nameProblem, contains('déjà'));
      form.name.text = ' ';
      expect(form.nameProblem, isNotNull);
      form.name.text = 'Parcelle 2';
      expect(form.nameProblem, isNull);
    });
  });

  group('Choix de la culture', () {
    test('retrouve un nom sans tenir compte des accents', () {
      expect(CropCatalog.storedNameOf('blé  DUR'), 'Ble dur');
      expect(CropCatalog.storedNameOf('safran'), 'Safran');
      expect(CropCatalog.labelOf('Ble dur'), 'Blé dur');
      expect(CropCatalog.labelOf('Mais'), 'Maïs');
    });

    for (final width in [390.0, 1200.0]) {
      testWidgets('cherche ou accepte un nom libre, largeur $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        String? chosen;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => chosen = await pickCrop(context),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Ouvrir'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'fève');
        await tester.pump();
        expect(find.text('Fève'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'safran');
        await tester.pump();
        await tester.tap(find.text('Utiliser « Safran »'));
        await tester.pumpAndSettle();
        expect(chosen, 'Safran');
      });
    }
  });
}
