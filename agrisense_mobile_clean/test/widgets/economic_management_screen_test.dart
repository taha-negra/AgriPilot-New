import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/screens/economic_management_screen.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("Gestion économique n'affiche pas de sélection parcelle au hub", (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EconomicManagementScreen(
          user: AppUser(
            id: 1,
            nom: 'Demo',
            prenom: 'Utilisateur',
            email: 'demo@agrisense.test',
            telephone: '0600000000',
          ),
          exploitation: CreatedExploitation(
            id: 1,
            name: 'Ferme Demo',
            parcelCount: 2,
          ),
        ),
      ),
    );

    expect(find.text('Gestion économique'), findsOneWidget);
    expect(find.text('Coûts'), findsOneWidget);
    expect(find.text('Ventes'), findsOneWidget);
    expect(find.text('Marges'), findsOneWidget);
    expect(find.text('Gestion économique par parcelle'), findsNothing);
    expect(find.text('Ventes par parcelle'), findsNothing);
  });
}
