import 'package:agrisense_mobile_clean/widgets/greeting_hero_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'HeroSearchField ignore le fond blanc du theme pour rester lisible',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          home: Scaffold(
            backgroundColor: Colors.green,
            body: HeroSearchField(
              controller: controller,
              hintText: 'Rechercher une parcelle',
            ),
          ),
        ),
      );

      final decoration = tester
          .widget<InputDecorator>(find.byType(InputDecorator))
          .decoration;
      expect(decoration.filled, isFalse);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(find.text('Rechercher une parcelle'), findsOneWidget);
    },
  );
}
