import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:agrisense_mobile_clean/utils/format_helpers.dart';
import 'package:agrisense_mobile_clean/widgets/agri_data_table.dart';
import 'package:agrisense_mobile_clean/widgets/agri_figures.dart';
import 'package:agrisense_mobile_clean/widgets/agri_panel.dart';
import 'package:agrisense_mobile_clean/widgets/agri_task_row.dart';
import 'package:agrisense_mobile_clean/widgets/agri_filter_chips.dart';
import 'package:agrisense_mobile_clean/widgets/agri_row_menu.dart';
import 'package:agrisense_mobile_clean/widgets/agri_sheet.dart';
import 'package:agrisense_mobile_clean/widgets/agri_tabs.dart';
import 'package:agrisense_mobile_clean/widgets/margin/margin_columns.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _phone = 360.0;
const _computer = 1100.0;

Future<void> _pump(WidgetTester tester, double width, Widget child) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

EconomicParcelMargin _row(int id, String name, double gross) =>
    EconomicParcelMargin.fromJson({
      'idParcelle': id,
      'nomParcelle': name,
      'recettes': 50000,
      'coutsDirects': 50000 - gross,
      'margeBrute': gross,
    });

Widget _table({
  required ValueChanged<String> onOpen,
  required VoidCallback onDisable,
}) {
  final menu = AgriRowMenu([
    AgriRowAction('Désactiver', onDisable, danger: true),
  ]);
  return AgriDataTable<String>(
    rows: const ['Tracteur de la grande parcelle du nord', 'Pulvérisateur'],
    onOpen: onOpen,
    columns: [
      AgriTableColumn(
        label: 'Matériel',
        flex: 4,
        cell: (row) => AgriNameCell(row, detail: 'Bon état'),
      ),
      AgriTableColumn(
        label: 'Coût horaire',
        numeric: true,
        cell: (_) => const AgriTextCell('120 MAD/h', strong: true),
      ),
    ],
    trailing: (_) => menu,
    compact: (row) => AgriListRow(
      title: row,
      subtitle: 'Bon état',
      value: '120 MAD/h',
      menu: menu,
      onTap: () => onOpen(row),
    ),
  );
}

void main() {
  testWidgets('les valeurs d’un panneau restent alignées à droite', (
    tester,
  ) async {
    await _pump(
      tester,
      _phone,
      const Column(
        children: [
          AgriValueRow('Intrants', '40 597,74 MAD'),
          AgriValueRow('Main-d’œuvre permanente', '37 587,48 MAD'),
          AgriValueRow(
            'Adresse',
            'Plaine du Saïss, route de Meknès, près du grand canal',
          ),
        ],
      ),
    );
    double right(String text) => tester.getTopRight(find.text(text)).dx;
    expect(right('37 587,48 MAD'), right('40 597,74 MAD'));
    expect(right('37 587,48 MAD'), _phone - 16);
    expect(tester.getTopLeft(find.text('Main-d’œuvre permanente')).dx, 16);
    // Une valeur longue ne réduit pas l'intitulé à une lettre par ligne.
    expect(tester.getSize(find.text('Adresse')).height, lessThan(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('une tâche se termine avec le bouton « Fait »', (tester) async {
    var done = 0;
    await _pump(
      tester,
      _phone,
      AgriTaskRow(
        leading: const SizedBox.square(dimension: 40),
        title: 'Irrigation à la tubérisation',
        place: 'Parcelle de la Source',
        when: '29 décembre',
        onComplete: () => done++,
        onModify: () {},
        onCancel: () {},
      ),
    );
    await tester.tap(find.text('Fait'));
    expect(done, 1);
    expect(find.byTooltip('Marquer terminée'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, width) in [
    ('téléphone', _phone),
    ('ordinateur', _computer),
  ]) {
    testWidgets('une ligne s’ouvre et son menu agit sur $name', (tester) async {
      final opened = <String>[];
      var disabled = 0;
      await _pump(
        tester,
        width,
        _table(onOpen: opened.add, onDisable: () => disabled++),
      );

      // Les titres de colonnes n'existent que dans le tableau.
      expect(
        find.text('Coût horaire'),
        width == _computer ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Pulvérisateur'));
      expect(opened, ['Pulvérisateur']);

      await tester.tap(find.byType(AgriRowMenu).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Désactiver'));
      await tester.pumpAndSettle();
      expect(disabled, 1);
      expect(opened, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('trois chiffres tiennent sur $name', (tester) async {
      await _pump(
        tester,
        width,
        const AgriFigures([
          AgriFigure(
            label: 'Produits',
            value: '1 246 700 MAD',
            note: '12 ventes',
          ),
          AgriFigure(
            label: 'Charges variables',
            value: '978 103 MAD',
            note: 'intrants, main-d’œuvre, carburant, équipement',
          ),
          AgriFigure(label: 'Marge brute', value: '−268 597 MAD'),
        ]),
      );
      expect(find.text('Charges variables'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('la perte descend sous la ligne, le gain monte au-dessus', (
    tester,
  ) async {
    EconomicParcelMargin? opened;
    await _pump(
      tester,
      _computer,
      MarginColumns(
        rows: [_row(1, 'Nord', 20000), _row(2, 'Sud', -8000)],
        onOpen: (row) => opened = row,
      ),
    );

    final gain = tester.getCenter(find.text(formatNumber(20000, decimals: 0)));
    final loss = tester.getCenter(find.text(formatNumber(-8000, decimals: 0)));
    expect(gain.dy, lessThan(loss.dy));
    await tester.tap(find.text('Sud'));
    expect(opened?.parcelId, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('douze parcelles défilent sur téléphone sans déborder', (
    tester,
  ) async {
    await _pump(
      tester,
      _phone,
      MarginColumns(
        rows: [
          for (var i = 1; i <= 12; i++)
            _row(i, 'Parcelle numéro $i', 30000 - i * 4000),
        ],
        onOpen: (_) {},
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('un filtre et un onglet disent ce qui est choisi', (
    tester,
  ) async {
    String? filter;
    int? tab;
    await _pump(
      tester,
      _phone,
      Column(
        children: [
          AgriFilterChips<String>(
            values: const ['Tous', 'Traction', 'Récolte'],
            selected: 'Tous',
            labelOf: (value) => value,
            onSelect: (value) => filter = value,
          ),
          AgriTabs(
            tabs: const [AgriTab('Intrants'), AgriTab('Récoltes')],
            selected: 0,
            onSelect: (value) => tab = value,
          ),
        ],
      ),
    );
    await tester.tap(find.text('Récolte'));
    await tester.tap(find.text('Récoltes'));
    expect(filter, 'Récolte');
    expect(tab, 1);
  });

  testWidgets('la fiche se ferme avec son bouton', (tester) async {
    await _pump(
      tester,
      _phone,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAgriSheet<void>(
            context,
            builder: (_) => const AgriSheet(
              title: 'Vente',
              children: [Text('Vente de tomates')],
            ),
          ),
          child: const Text('Ouvrir'),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Vente de tomates'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Vente de tomates'), findsNothing);
  });
}
