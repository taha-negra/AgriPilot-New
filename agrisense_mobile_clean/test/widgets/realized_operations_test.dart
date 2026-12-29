import 'package:agrisense_mobile_clean/utils/format_helpers.dart';
import 'package:agrisense_mobile_clean/widgets/operations/realized_operations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

OperationData _operation(
  int id,
  String name,
  String date, {
  String parcel = 'Parcelle Nord',
  String crop = 'Tomate',
  Object? cost = '1250.50',
}) => {
  'id_operation': id,
  'type_operation': name,
  'nom_parcelle': parcel,
  'culture': crop,
  'date_operation': date,
  'cout_total_operation': cost,
};

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(430, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

void main() {
  test('écrit les mois et les jours en français', () {
    expect(monthLabel(DateTime(2026, 12, 25)), 'Décembre 2026');
    expect(monthLabel(DateTime(2027, 2)), 'Février 2027');
    expect(dayLabel(DateTime(2026, 12)), 'Mardi 1er décembre');
    expect(dayLabel(DateTime(2026, 8, 12)), 'Mercredi 12 août');
  });

  testWidgets('range l’historique par mois, le plus récent en premier', (
    tester,
  ) async {
    OperationData? edited;
    OperationData? deleted;
    await _pump(
      tester,
      OperationHistoryList(
        operations: [
          _operation(1, 'Semis', '2026-11-04'),
          _operation(2, 'Récolte', '2026-12-20'),
          _operation(3, 'Irrigation', '2026-12-02', cost: 0),
          _operation(4, 'Labour', '', cost: null),
        ],
        onEdit: (operation) => edited = operation,
        onDelete: (operation) => deleted = operation,
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Décembre 2026'), lessThan(top('Récolte')));
    expect(top('Récolte'), lessThan(top('Irrigation')));
    expect(top('Irrigation'), lessThan(top('Novembre 2026')));
    expect(top('Novembre 2026'), lessThan(top('Sans date')));
    expect(find.text('Parcelle Nord, 20/12/2026'), findsOneWidget);
    expect(find.text('Sans coût'), findsOneWidget);

    await tester.tap(find.text('Semis'));
    expect(edited?['id_operation'], 1);

    await tester.tap(find.byTooltip('Modifier ou supprimer').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(deleted?['id_operation'], 2);
  });

  testWidgets('le calendrier montre les opérations du jour choisi', (
    tester,
  ) async {
    Widget calendar(DateTime month) => OperationCalendar(
      month: month,
      operations: [
        _operation(1, 'Irrigation', '2026-12-02', cost: 200),
        _operation(
          2,
          'Récolte',
          '2026-12-20',
          parcel: 'Parcelle Sud',
          crop: 'Oignon',
          cost: 1300,
        ),
      ],
      onPrevious: () {},
      onNext: () {},
      onEdit: (_) {},
      onDelete: (_) {},
    );
    await _pump(tester, calendar(DateTime(2026, 12)));

    expect(find.text('1 500 MAD'), findsOneWidget);
    expect(
      find.text('2 opérations, 2 parcelles, 2 jours travaillés'),
      findsOneWidget,
    );
    expect(find.text('Tomate'), findsOneWidget);
    expect(find.text('Oignon'), findsOneWidget);
    // Premier jour travaillé ouvert d'office.
    expect(find.text('Mercredi 2 décembre'), findsOneWidget);
    expect(find.text('Irrigation'), findsOneWidget);
    expect(find.text('Récolte'), findsNothing);

    await tester.tap(find.text('20'));
    await tester.pump();
    expect(find.text('Dimanche 20 décembre'), findsOneWidget);
    expect(find.text('Récolte'), findsOneWidget);
    expect(find.text('Irrigation'), findsNothing);

    await _pump(tester, calendar(DateTime(2026, 10)));
    expect(
      find.text('Aucune opération enregistrée ce mois-ci.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
