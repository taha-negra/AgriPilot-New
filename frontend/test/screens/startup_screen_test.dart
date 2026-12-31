import 'dart:async';

import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/screens/startup_screen.dart';
import 'package:agrisense_mobile_clean/services/api_client.dart';
import 'package:agrisense_mobile_clean/services/app_session_storage.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:agrisense_mobile_clean/services/auth_token_storage.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:agrisense_mobile_clean/state/auth_state.dart';
import 'package:agrisense_mobile_clean/state/main_navigation_state.dart';
import 'package:agrisense_mobile_clean/theme/app_fonts.dart';
import 'package:agrisense_mobile_clean/theme/app_theme.dart';
import 'package:agrisense_mobile_clean/widgets/filahapilot_mark.dart';
import 'package:agrisense_mobile_clean/widgets/welcome/welcome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStorage extends AuthTokenStorage {
  @override
  Future<String?> read() async => 'jeton';

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  // La barre du haut se mesure avec la vraie police : celle des tests est bien
  // plus large.
  setUpAll(() async {
    final loader = FontLoader(AppFonts.family);
    for (final name in ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(rootBundle.load('assets/fonts/Montserrat-$name.ttf'));
    }
    await loader.load();
  });

  late Completer<http.Response> server;

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    ApiSession.accessToken = null;
    ApiSession.onExpired = null;
  });

  Future<void> open(WidgetTester tester) async {
    server = Completer();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => AuthState(
              storage: _MemoryStorage(),
              authApi: AuthApi(
                client: ApiClient(inner: MockClient((_) => server.future)),
              ),
            ),
          ),
          ChangeNotifierProvider(create: (_) => MainNavigationState()),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const StartupScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('sans session, ouvre la page publique', (tester) async {
    await open(tester);
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets('une session à vérifier montre le logo, pas la page publique', (
    tester,
  ) async {
    await AppSessionStorage().saveMainSession(
      user: AppUser.fromJson(const {
        'id_exploitant': 7,
        'nom': 'Alami',
        'prenom': 'Sara',
        'email': 'sara@exemple.test',
      }),
      exploitation: const CreatedExploitation(
        id: 1,
        name: 'Ferme test',
        parcelCount: 0,
      ),
      activeIndex: 0,
    );
    await open(tester);
    expect(find.byType(FilahaPilotBrand), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);

    // Session refusée par le serveur : la page publique prend la suite.
    server.complete(
      http.Response(
        '{"message":"Session invalide"}',
        401,
        headers: {'www-authenticate': 'Bearer'},
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(WelcomePage), findsOneWidget);
  });
}
