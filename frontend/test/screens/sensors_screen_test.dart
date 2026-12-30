import 'package:agrisense_mobile_clean/screens/sensors_screen.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    testWidgets('la page Capteurs dit être une illustration, '
        '${size.width.round()} px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const SensorsScreen()),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Page d’illustration'), findsOneWidget);
      expect(find.text('Humidité du sol'), findsOneWidget);
      // Rien à saisir ni à relier.
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });
  }
}
