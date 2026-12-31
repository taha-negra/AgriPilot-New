import 'package:agrisense_mobile_clean/config/legal_texts.dart';
import 'package:agrisense_mobile_clean/screens/login_screen.dart';
import 'package:agrisense_mobile_clean/screens/register_screen.dart';
import 'package:agrisense_mobile_clean/theme/app_fonts.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/widgets/satellite_photo.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/parcel_record.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/terrain_view.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/welcome_about.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/welcome_hero.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/welcome_page.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/welcome_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  required Size size,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: page),
    ),
  );
  await tester.pump(const Duration(seconds: 3));
}

WelcomePage _page({VoidCallback? onLogin, VoidCallback? onRegister}) =>
    WelcomePage(onLogin: onLogin ?? () {}, onRegister: onRegister ?? () {});

/// Les hauteurs dépendent de la vraie police : celle des tests, bien plus
/// large, ferait passer les textes sur deux fois trop de lignes.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFonts.family);
  for (final name in ['Regular', 'Medium', 'SemiBold']) {
    loader.addFont(rootBundle.load('assets/fonts/Montserrat-$name.ttf'));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const sizes = [
    Size(320, 568),
    Size(375, 760),
    Size(740, 360),
    Size(820, 1180),
    Size(900, 600),
    Size(1280, 800),
    Size(1920, 1080),
  ];

  group('Page d’accueil publique', () {
    for (final size in sizes) {
      final name = '${size.width.round()} × ${size.height.round()}';
      testWidgets('tient en $name', (tester) async {
        var logins = 0;
        var registrations = 0;
        await _pump(
          tester,
          _page(
            onLogin: () => logins += 1,
            onRegister: () => registrations += 1,
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);

        final register = find.text('Créer un compte');
        for (final button in [
          find.text('Se connecter').first,
          register.first,
          register.last,
        ]) {
          await tester.ensureVisible(button);
          await tester.pump();
          await tester.tap(button);
        }
        expect((logins, registrations), (1, 2));
      });
    }

    testWidgets('annonce la suite de la page sur ordinateur', (tester) async {
      await _pump(tester, _page(), size: const Size(1280, 800));
      expect(tester.getRect(find.byType(WelcomeFeatures)).top, lessThan(800));
    });

    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      testWidgets('présente le projet en ${size.width.round()} px', (
        tester,
      ) async {
        await _pump(tester, _page(), size: size);
        final about = find.byType(WelcomeAbout);
        for (final text in [
          'ENA Meknès',
          'travail collectif',
          'Département',
          'Abdelghani AIT SAID',
          'Khaoula BOUKAICI',
          'Nassima EL HILALI',
          'Dina LAHLALI',
          'Mohamed Reda FARD',
          'Pr. Hajib EL KASMI',
          'Taha Negra',
          'Génération Green',
          'Google Play',
          'aucune mesure de capteur réelle',
        ]) {
          expect(
            find.descendant(of: about, matching: find.textContaining(text)),
            findsWidgets,
            reason: text,
          );
        }
        if (size.width > 900) {
          await tester.tap(find.text('À propos'));
          await tester.pumpAndSettle();
          expect(tester.getRect(about).top, closeTo(0, 1));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('défile, même en partant de la photo', (tester) async {
      await _pump(tester, _page(), size: const Size(375, 760));
      final before = tester.getTopLeft(find.byType(WelcomeFeatures)).dy;
      await tester.dragFrom(const Offset(180, 420), const Offset(0, -200));
      await tester.pump();
      expect(
        tester.getTopLeft(find.byType(WelcomeFeatures)).dy,
        lessThan(before - 100),
      );
    });

    testWidgets('reste utilisable avec un texte très agrandi', (tester) async {
      for (final size in const [
        Size(375, 667),
        Size(900, 600),
        Size(1280, 800),
      ]) {
        await _pump(tester, _page(), size: size, textScale: 2);
        expect(tester.takeException(), isNull);
      }
    });

    for (final width in [375.0, 900.0, 1280.0, 1920.0]) {
      testWidgets(
        'garde « parcelle par parcelle » entier en ${width.round()} px',
        (tester) async {
          await _pump(tester, _page(), size: Size(width, 800));
          final headline = find.textContaining('Gérez votre exploitation');
          final style = tester.widget<Text>(headline).style!;
          final lines =
              tester.getSize(headline).height /
              (style.fontSize! * style.height!);
          expect(lines, lessThan(3.1));
        },
      );
    }

    for (final size in const [Size(375, 760), Size(1280, 800)]) {
      testWidgets('laisse mesurer un champ en ${size.width.round()} px', (
        tester,
      ) async {
        var registrations = 0;
        await _pump(
          tester,
          _page(onRegister: () => registrations += 1),
          size: size,
        );
        await tester.tap(find.text('Tracer'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Quitter'), findsOneWidget);

        final corner = size.width < 900
            ? const Offset(80, 380)
            : const Offset(700, 250);
        for (final step in const [
          Offset.zero,
          Offset(120, 0),
          Offset(120, 100),
          Offset(0, 100),
        ]) {
          await tester.tapAt(corner + step);
          await tester.pump();
        }
        expect(find.textContaining('ha'), findsWidgets);
        expect(find.text('Effacer'), findsOneWidget);

        // Revenir sur le premier coin ferme le contour.
        await tester.tapAt(corner + const Offset(4, 4));
        await tester.pump(const Duration(milliseconds: 500));
        // Sur téléphone, une icône suffit à côté de « Créer un compte ».
        expect(
          size.width < 600
              ? find.byTooltip('Recommencer')
              : find.text('Recommencer'),
          findsOneWidget,
        );
        final tool = find.descendant(
          of: find.byType(WelcomeHero),
          matching: find.text('Créer un compte'),
        );
        await tester.tap(tool.last);
        expect(registrations, 1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('le dossier d’une parcelle change selon le choix', (
      tester,
    ) async {
      await _pump(tester, _page(), size: const Size(1280, 800));
      final tomato = find.descendant(
        of: find.byType(ParcelRecord),
        matching: find.text('Tomate'),
      );
      expect(tomato, findsNothing);
      await tester.ensureVisible(find.text('Sa culture'));
      await tester.pump();
      await tester.tap(find.text('Sa culture'));
      await tester.pumpAndSettle();
      expect(tomato, findsOneWidget);

      // Un choix arrête le défilement.
      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();
      expect(tomato, findsOneWidget);
    });

    for (final size in const [
      Size(320, 568),
      Size(375, 760),
      Size(1280, 800),
    ]) {
      testWidgets(
        'les champs disent leur surface, leur culture, leurs travaux puis '
        'leur marge en ${size.width.round()} px',
        (tester) async {
          await _pump(tester, _page(), size: size);
          Finder onFields(String text) => find.descendant(
            of: find.byType(WelcomeHero),
            matching: find.textContaining(text),
          );
          // Le premier passage a lieu 3,8 s après l'ouverture, les suivants
          // toutes les 3,4 s.
          var wait = const Duration(seconds: 1);
          for (final seen in ['Tomate', 'Récolte faite', 'Perte', '1,81']) {
            expect(onFields(seen), findsNothing);
            await tester.pump(wait);
            await tester.pumpAndSettle();
            expect(onFields(seen), findsOneWidget);
            expect(tester.takeException(), isNull);
            wait = const Duration(milliseconds: 2500);
          }

          await tester.tap(onFields('Marges'));
          await tester.pumpAndSettle();
          expect(onFields('Perte'), findsOneWidget);
          await tester.pump(const Duration(seconds: 10));
          await tester.pumpAndSettle();
          expect(onFields('Perte'), findsOneWidget);
        },
      );
    }

    testWidgets('rien ne bouge seul quand les animations sont coupées', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, _page(), size: const Size(1280, 800));
      await tester.pump(const Duration(seconds: 12));
      expect(find.text('Tomate'), findsNothing);
      expect(find.textContaining('1,81'), findsWidgets);
    });

    testWidgets('ne montre les données d’aucune ferme', (tester) async {
      await _pump(tester, _page(), size: const Size(1280, 800));
      expect(find.textContaining('MAD'), findsNothing);
      expect(find.textContaining('ferme de démonstration'), findsNothing);
      expect(find.text('Images Esri'), findsWidgets);
    });
  });

  group('Connexion et inscription', () {
    for (final size in sizes) {
      final name = '${size.width.round()} × ${size.height.round()}';
      testWidgets('les deux formulaires tiennent en $name', (tester) async {
        for (final screen in const [LoginScreen(), RegisterScreen()]) {
          await _pump(tester, screen, size: size);
          expect(tester.takeException(), isNull);
          expect(find.byType(TerrainView), findsOneWidget);
        }
      });
    }

    testWidgets('l’inscription dit quoi corriger, champ par champ', (
      tester,
    ) async {
      await _pump(tester, const RegisterScreen(), size: const Size(1280, 900));
      expect(find.byType(TextField), findsNWidgets(4));
      // Un seul pays est ouvert : il n'y a rien à choisir.
      expect(find.textContaining('Pays'), findsNothing);
      expect(find.textContaining('France'), findsNothing);
      expect(find.textContaining('+212'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'court');
      await tester.ensureVisible(find.text('Créer mon compte'));
      await tester.tap(find.text('Créer mon compte'));
      await tester.pump();
      expect(find.text('Indiquez votre nom et votre prénom'), findsOneWidget);
      expect(find.text('Il manque 3 caractères'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'assez long');
      await tester.pump();
      expect(find.textContaining('Il manque'), findsNothing);
    });

    for (final size in const [Size(375, 812), Size(1280, 900)]) {
      testWidgets('les textes légaux se lisent sans perdre la saisie, '
          '${size.width.round()}', (tester) async {
        await _pump(tester, const RegisterScreen(), size: size);
        await tester.enterText(find.byType(TextField).first, 'Compte Essai');
        for (final text in LegalText.values) {
          final link = find.textContaining('J’accepte les');
          await tester.ensureVisible(link);
          await tester.tapOnText(
            find.textRange.ofSubstring(text.title.toLowerCase()),
          );
          await tester.pumpAndSettle();
          expect(find.text(text.title), findsOneWidget);
          expect(find.text(text.sections.first.title), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip('Fermer'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Compte Essai'), findsOneWidget);
        // Lire un texte ne coche pas la case à la place de la personne.
        expect(
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
          isFalse,
        );
      });
    }

    testWidgets('le mot de passe s’affiche à la demande', (tester) async {
      await _pump(tester, const LoginScreen(), size: const Size(1280, 800));
      bool hidden() =>
          tester.widget<TextField>(find.byType(TextField).last).obscureText;
      expect(hidden(), isTrue);
      await tester.tap(find.text('Afficher'));
      await tester.pump();
      expect(hidden(), isFalse);
    });
  });

  test('la photo garde la position d’un point', () {
    final frame = SatelliteFrame.fit(
      sampleFields.first,
      size: const Size(600, 400),
      zone: const Rect.fromLTWH(100, 50, 400, 300),
    );
    const point = LatLng(33.8072, -5.3646);
    final back = frame.toLatLng(frame.toScreen(point));
    expect(back.latitude, closeTo(point.latitude, 1e-7));
    expect(back.longitude, closeTo(point.longitude, 1e-7));
    expect(contourAreaHa(sampleFields.first), closeTo(1.79, 0.03));
  });
}
