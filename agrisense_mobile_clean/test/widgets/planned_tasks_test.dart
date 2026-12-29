import 'package:agrisense_mobile_clean/utils/format_helpers.dart';
import 'package:agrisense_mobile_clean/widgets/planning/planned_tasks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedTask _task(
  String title,
  DateTime date, {
  bool isDone = false,
  DateTime? doneOn,
  DateTime? windowStart,
  DateTime? windowEnd,
}) => PlannedTask(
  id: title,
  title: title,
  category: 'Entretien cultural',
  icon: Icons.grass_outlined,
  date: date,
  isDone: isDone,
  doneOn: doneOn,
  windowStart: windowStart,
  windowEnd: windowEnd,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 430,
}) async {
  tester.view.physicalSize = Size(width, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  test('écrit les périodes en français', () {
    expect(
      periodLabel(DateTime(2026, 5, 4), DateTime(2026, 5, 4)),
      'le 4 mai 2026',
    );
    expect(
      periodLabel(DateTime(2026, 12, 23), DateTime(2026, 12, 28)),
      'du 23 au 28 décembre 2026',
    );
    expect(
      periodLabel(DateTime(2026, 3, 30), DateTime(2026, 4, 19)),
      'du 30 mars au 19 avril 2026',
    );
    expect(
      periodLabel(DateTime(2026, 12, 28), DateTime(2027, 1, 1)),
      'du 28 décembre 2026 au 1er janvier 2027',
    );
  });

  testWidgets('sépare les tâches à faire des tâches réalisées', (tester) async {
    PlannedTask? realized;
    PlannedTask? opened;
    await _pump(
      tester,
      PlannedTaskList(
        tasks: [
          _task(
            'Récolte',
            DateTime(2090, 8, 2),
            windowStart: DateTime(2090, 8, 1),
            windowEnd: DateTime(2090, 8, 9),
          ),
          _task(
            'Semis',
            DateTime(2026, 5, 4),
            isDone: true,
            doneOn: DateTime(2026, 5, 6),
          ),
          _task('Binage', DateTime(2026, 6)),
        ],
        onOpen: (task) => opened = task,
        onRealize: (task) => realized = task,
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('À faire'), lessThan(top('Binage')));
    expect(top('Binage'), lessThan(top('Récolte')));
    expect(top('Récolte'), lessThan(top('Terminées')));
    expect(top('Terminées'), lessThan(top('Semis')));
    expect(find.text('2 tâches'), findsOneWidget);
    expect(find.text('En retard'), findsOneWidget);
    expect(find.text('Prévue du 1er au 9 août 2090'), findsOneWidget);
    expect(find.text('Terminée le 6 mai 2026'), findsOneWidget);

    // Sur téléphone, la date suffit : seul un retard ajoute une étiquette.
    expect(find.text('À venir'), findsNothing);

    await tester.tap(find.byTooltip('Marquer terminée').first);
    expect(realized?.title, 'Binage');
    await tester.tap(find.text('Semis'));
    expect(opened?.title, 'Semis');
  });

  testWidgets('écrit le statut de chaque tâche sur un grand écran', (
    tester,
  ) async {
    await _pump(
      tester,
      PlannedTaskList(
        tasks: [
          _task('Récolte', DateTime(2090, 8, 2)),
          _task('Binage', DateTime(2026, 6)),
        ],
        onOpen: (_) {},
      ),
      width: 900,
    );
    expect(find.text('À venir'), findsOneWidget);
    expect(find.text('En retard'), findsOneWidget);
  });

  testWidgets('la recherche ignore les accents', (tester) async {
    await _pump(
      tester,
      PlannedTaskList(
        tasks: [
          for (final title in ['Récolte', 'Semis', 'Binage', 'Tri', 'Labour'])
            _task(title, DateTime(2026, 8)),
          _task('Fumure', DateTime(2026, 8), isDone: true),
        ],
        onOpen: (_) {},
      ),
    );
    expect(find.byTooltip('Marquer terminée'), findsNothing);

    await tester.enterText(find.byType(TextField), 'recolte');
    await tester.pump();
    expect(find.text('Récolte'), findsOneWidget);
    expect(find.text('Semis'), findsNothing);
    expect(find.text('Terminées'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Aucune tâche ne correspond à « zzz ».'), findsOneWidget);
  });

  testWidgets('le calendrier ouvre les tâches du jour choisi', (tester) async {
    DateTime? added;
    DateTime? month;
    await _pump(
      tester,
      PlannedTaskCalendar(
        month: DateTime(2026, 5),
        tasks: [
          _task(
            'Semis',
            DateTime(2026, 4, 30),
            isDone: true,
            doneOn: DateTime(2026, 5, 4),
          ),
          _task('Binage', DateTime(2026, 5, 20)),
          _task('Récolte', DateTime(2026, 8, 2)),
        ],
        onMonthChanged: (value) => month = value,
        onOpen: (_) {},
        onAdd: (value) => added = value,
      ),
    );
    expect(find.text('Lundi 4 mai'), findsOneWidget);
    expect(find.text('Semis'), findsOneWidget);
    expect(find.text('Terminée'), findsOneWidget);
    expect(find.text('À venir'), findsNothing);

    await tester.tap(find.text('20'));
    await tester.pump();
    expect(find.text('Binage'), findsOneWidget);
    expect(find.text('Semis'), findsNothing);

    await tester.tap(find.text('Planifier une tâche ce jour'));
    expect(added, DateTime(2026, 5, 20));
    await tester.tap(find.byTooltip('Mois suivant'));
    expect(month, DateTime(2026, 6));
  });

  testWidgets('le mois en cours s’ouvre sur aujourd’hui', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final otherDay = DateTime(
      today.year,
      today.month,
      today.day == 1 ? 2 : today.day - 1,
    );
    await _pump(
      tester,
      PlannedTaskCalendar(
        month: DateTime(today.year, today.month),
        tasks: [_task('Irrigation', today), _task('Binage', otherDay)],
        onMonthChanged: (_) {},
        onOpen: (_) {},
      ),
    );
    expect(find.text('Irrigation'), findsOneWidget);
    expect(find.text('Binage'), findsNothing);
  });

  testWidgets('signale le stade en cours', (tester) async {
    int? opened;
    await _pump(
      tester,
      CropStageList(
        today: DateTime(2026, 5, 20),
        stages: [
          CropStageItem(
            name: 'Reprise',
            start: DateTime(2026, 5, 4),
            end: DateTime(2026, 5, 14),
          ),
          CropStageItem(
            name: 'Floraison',
            start: DateTime(2026, 5, 15),
            end: DateTime(2026, 6, 10),
          ),
        ],
        onOpen: (index) => opened = index,
      ),
    );
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Du 15 mai au 10 juin 2026'), findsOneWidget);
    await tester.tap(find.text('Floraison'));
    expect(opened, 1);
  });
}
