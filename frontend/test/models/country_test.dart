import 'dart:convert';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/models/country.dart';
import 'package:agrisense_mobile_clean/screens/profile_form_screen.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/utils/contact_validation.dart';
import 'package:agrisense_mobile_clean/utils/format_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() => Country.current = Country.morocco);
  tearDown(() {
    Country.current = Country.morocco;
    Country.offered = const [Country.morocco];
  });

  test('un compte sans pays est marocain', () {
    expect(Country.fromCode(null), Country.morocco);
    expect(Country.fromCode('fr'), Country.france);
    expect(AppUser.fromJson({'id_exploitant': 1}).country, Country.morocco);
  });

  test('un appareil réglé en France reste au Maroc', () {
    const french = Locale('fr', 'FR');
    expect(Country.ofDevice(french), Country.morocco);
    // Le jour où la France est ouverte, le même appareil la propose.
    Country.offered = Country.values;
    expect(Country.ofDevice(french), Country.france);
  });

  test('les montants suivent le pays du compte', () {
    expect(formatMoney(1250), endsWith('MAD'));
    Country.current = Country.france;
    expect(formatMoney(1250), endsWith('€'));
  });

  test('le téléphone prend l’indicatif du pays', () {
    String normalized(String typed, Country country) =>
        ContactValidation.normalizePhone(typed, country: country);
    expect(normalized('06 12 34 56 78', Country.france), '+33612345678');
    expect(normalized('06 12 34 56 78', Country.morocco), '+212612345678');
    expect(normalized('+33 (0)6 12 34 56 78', Country.france), '+33612345678');
    expect(normalized('0033612345678', Country.morocco), '+33612345678');
    expect(
      ContactValidation.phoneProblem('06 12', Country.france),
      contains('+33'),
    );
  });

  testWidgets('changer de pays dans le profil change la monnaie', (
    tester,
  ) async {
    Country.offered = Country.values;
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Map<String, dynamic>? sent;
    final api = AuthApi(
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.method == 'PUT') sent = body;
        return http.Response(
          jsonEncode({...body, 'id_exploitant': 4}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    AppUser? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                saved = await Navigator.of(context).push<AppUser>(
                  MaterialPageRoute(
                    builder: (_) => ProfileFormScreen(
                      user: const AppUser(
                        id: 4,
                        nom: 'Amrani',
                        prenom: 'Sami',
                        email: 'sami@essai.test',
                      ),
                      api: api,
                    ),
                  ),
                ),
            child: const Text('Ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('France'));
    await tester.pump();
    expect(find.textContaining('ne sont pas convertis'), findsOneWidget);

    // Sans mot de passe, rien n'est envoyé.
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Indiquez votre mot de passe actuel'), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField).at(3), '06 12 34 56 78');
    await tester.enterText(find.byType(TextField).last, 'essai-local');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(sent?['pays'], 'FR');
    expect(sent?['telephone'], '+33612345678');
    expect(saved?.country, Country.france);
    expect(Country.current, Country.france);
  });
}
