import 'package:agrisense_mobile_clean/widgets/agri_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget stack(int index) => MaterialApp(
    home: AgriFadeStack(
      index: index,
      children: const [
        Scaffold(body: TextField()),
        Scaffold(body: Text('Deuxième page')),
      ],
    ),
  );

  testWidgets('les deux pages se croisent, puis une seule reste', (
    tester,
  ) async {
    await tester.pumpWidget(stack(0));
    await tester.enterText(find.byType(TextField), 'en cours');

    await tester.pumpWidget(stack(1));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Deuxième page'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Deuxième page'), findsOneWidget);

    // Revenir en arrière retrouve la saisie.
    await tester.pumpWidget(stack(0));
    await tester.pumpAndSettle();
    expect(find.text('en cours'), findsOneWidget);
    expect(find.text('Deuxième page'), findsNothing);
  });

  testWidgets('le contenu arrive du côté de l’onglet choisi', (tester) async {
    Widget page(int tab) => MaterialApp(
      home: AgriFade(step: tab, slides: true, child: Text('Onglet $tab')),
    );
    await tester.pumpWidget(page(0));
    final rest = tester.getTopLeft(find.byType(Text)).dx;

    await tester.pumpWidget(page(1));
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.getTopLeft(find.byType(Text)).dx, greaterThan(rest));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Text)).dx, rest);

    await tester.pumpWidget(page(0));
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.getTopLeft(find.byType(Text)).dx, lessThan(rest));
    await tester.pumpAndSettle();
  });

  testWidgets('des données relues sans changement ne clignotent pas', (
    tester,
  ) async {
    Widget page(String text) =>
        MaterialApp(home: AgriFade(step: false, child: Text(text)));
    await tester.pumpWidget(page('120 kg'));
    await tester.pumpWidget(page('130 kg'));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('130 kg'), findsOneWidget);
  });
}
