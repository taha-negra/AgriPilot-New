import 'package:agrisense_mobile_clean/widgets/weather/empty_weather_text.dart';
import 'package:agrisense_mobile_clean/widgets/weather/weather_error.dart';
import 'package:agrisense_mobile_clean/widgets/weather/weather_format.dart';
import 'package:agrisense_mobile_clean/widgets/weather/weather_group_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_mobile_clean/widgets/weather/agri_weather_icon.dart';

void main() {
  testWidgets('WeatherError affiche le message et un bouton Reessayer', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeatherError(
            message: 'Pas de connexion',
            onRetry: () => retried++,
          ),
        ),
      ),
    );

    expect(find.text('Pas de connexion'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    expect(retried, 1);
  });

  testWidgets('EmptyWeatherText affiche le texte fourni', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmptyWeatherText(text: 'Aucune prévision')),
      ),
    );
    expect(find.text('Aucune prévision'), findsOneWidget);
  });

  testWidgets(
    'WeatherGroupTitle affiche le jour de la semaine et la date courte',
    (tester) async {
      final lundi = DateTime.utc(2026, 5, 18); // lundi
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WeatherGroupTitle(date: lundi)),
        ),
      );
      expect(find.textContaining('Lundi'), findsOneWidget);
      expect(find.textContaining('18/05'), findsOneWidget);
    },
  );

  group('weather_format helpers', () {
    test('formatShortDate met le zero de tete', () {
      expect(formatShortDate(DateTime.utc(2026, 5, 3)), '03/05');
    });
    test('formatDayName retourne Lundi pour weekday=1', () {
      expect(formatDayName(DateTime.utc(2026, 5, 18)), 'Lundi');
    });
    test('formatTemperatureRange remplace null par --°', () {
      expect(formatTemperatureRange(25, null), contains('25°'));
      expect(formatTemperatureRange(null, null), contains('--°'));
    });
  });

  testWidgets('le nuage montre la lune la nuit et rien par ciel couvert', (
    tester,
  ) async {
    Future<void> show(int code, {required bool isDay}) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: AgriWeatherIcon(code: code, isDay: isDay),
        ),
      ),
    );
    final sun = find.byIcon(Icons.wb_sunny_rounded);
    final moon = find.byIcon(Icons.nightlight_round);

    await show(2, isDay: true);
    expect(sun, findsOneWidget);
    await show(2, isDay: false);
    expect(sun, findsNothing);
    expect(moon, findsOneWidget);
    await show(3, isDay: true);
    expect(sun, findsNothing);
    expect(moon, findsNothing);
  });
}
