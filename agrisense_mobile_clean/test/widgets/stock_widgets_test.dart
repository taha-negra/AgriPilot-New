import 'package:agrisense_mobile_clean/widgets/stock/empty_movements_state.dart';
import 'package:agrisense_mobile_clean/widgets/stock/stock_error.dart';
import 'package:agrisense_mobile_clean/widgets/stock/stock_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('StockLoader affiche un CircularProgressIndicator', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StockLoader())),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('StockError affiche message et bouton Reessayer', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockError(
            message: 'Echec chargement',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );
    expect(find.text('Echec chargement'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    expect(retried, isTrue);
  });

  testWidgets('EmptyMovementsState affiche le texte standard', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EmptyMovementsState())),
    );
    expect(
      find.text('Aucun mouvement enregistré pour cet article.'),
      findsOneWidget,
    );
  });
}
