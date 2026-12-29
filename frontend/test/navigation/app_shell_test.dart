import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/navigation/app_modules.dart';
import 'package:agrisense_mobile_clean/navigation/app_shell.dart';
import 'package:agrisense_mobile_clean/screens/section_hub_screen.dart';
import 'package:agrisense_mobile_clean/theme/app_fonts.dart';
import 'package:agrisense_mobile_clean/widgets/app_bottom_nav.dart';
import 'package:agrisense_mobile_clean/widgets/app_side_menu.dart';
import 'package:agrisense_mobile_clean/widgets/task_status.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _user = AppUser(
  id: 1,
  nom: 'Demo',
  prenom: 'Utilisateur',
  email: 'demo@agrisense.test',
  telephone: '0600000000',
);

void main() {
  setUpAll(() async {
    final loader = FontLoader(AppFonts.family);
    for (final name in ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(rootBundle.load('assets/fonts/Montserrat-$name.ttf'));
    }
    await loader.load();
  });

  testWidgets('l’onglet Économie liste ses pages et les ouvre', (tester) async {
    AppModule? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AppShell(
          wide: false,
          user: _user,
          openSection: (_) {},
          openModule: (module) => opened = module,
          openProfile: () {},
          returns: ValueNotifier(0),
          child: const SectionHubScreen(section: AppSection.economy),
        ),
      ),
    );
    for (final module in AppSection.economy.modules) {
      expect(find.text(module.label), findsOneWidget);
    }
    await tester.tap(find.text('Ventes'));
    expect(opened, AppModule.sales);
  });

  testWidgets('le menu latéral donne accès à toutes les pages', (tester) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppModule? module;
    AppSection? section;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Row(
          children: [
            AppSideMenu(
              section: AppSection.home,
              module: null,
              userName: 'Utilisateur Demo',
              farmName: 'Ferme Demo',
              onSection: (value) => section = value,
              onModule: (value) => module = value,
              onAccount: () {},
            ),
          ],
        ),
      ),
    );
    for (final value in AppModule.values) {
      expect(find.text(value.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Planification'));
    expect(module, AppModule.planning);
    await tester.tap(find.text('Météo'));
    expect(section, AppSection.weather);
  });

  testWidgets('la barre du bas tient sur un petit téléphone', (tester) async {
    tester.view.physicalSize = const Size(340, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppSection? section;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            active: AppSection.home,
            onTap: (value) => section = value,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Bilan'));
    expect(section, AppSection.report);
  });

  test('le statut d’une tâche ne dépend que de sa date', () {
    final now = DateTime(2026, 12, 28, 15);
    TaskStatus on(int day, {bool isDone = false}) =>
        TaskStatus.of(DateTime(2026, 12, day), isDone: isDone, now: now);
    expect(on(27), TaskStatus.late);
    expect(on(28), TaskStatus.today);
    expect(on(29), TaskStatus.upcoming);
    expect(on(27, isDone: true), TaskStatus.done);
    expect(TaskStatus.of(null, now: now), TaskStatus.upcoming);
  });
}
