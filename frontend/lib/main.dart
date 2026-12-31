import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/login_screen.dart';
import 'screens/startup_screen.dart';
import 'services/app_session_storage.dart';
import 'state/auth_state.dart';
import 'state/main_navigation_state.dart';
import 'theme/app_theme.dart';
import 'widgets/agri_fade.dart';

void main() {
  runApp(const FilahaPilotApp());
}

class FilahaPilotApp extends StatelessWidget {
  const FilahaPilotApp({super.key});

  static final _navigatorKey = GlobalKey<NavigatorState>();

  static void _returnToLogin() {
    AppSessionStorage().clear();
    _navigatorKey.currentState?.pushAndRemoveUntil(
      AgriFadeRoute(
        const LoginScreen(notice: 'Votre session a expiré. Reconnectez-vous.'),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthState(onSessionExpired: _returnToLogin),
        ),
        ChangeNotifierProvider(create: (_) => MainNavigationState()),
      ],
      child: MaterialApp(
        title: 'FilahaPilot',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const StartupScreen(),
      ),
    );
  }
}
