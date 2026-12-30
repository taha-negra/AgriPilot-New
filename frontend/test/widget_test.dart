import 'package:agrisense_mobile_clean/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('la page d’ouverture mène à la connexion', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AgriPilotApp());
    // Le temps de lire l'appareil : aucune session, donc la page publique.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('ENA-AgriPilot'), findsOneWidget);
    expect(find.textContaining('Gérez votre exploitation'), findsOneWidget);
    expect(find.text('Créer un compte'), findsWidgets);

    await tester.ensureVisible(find.text('Se connecter'));
    await tester.pump();
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Mot de passe'), findsOneWidget);
    expect(find.text('Mot de passe oublié ?'), findsNothing);
  });
}
