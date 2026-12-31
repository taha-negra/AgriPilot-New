import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../navigation/main_navigation_screen.dart';
import '../services/app_session_storage.dart';
import '../state/auth_state.dart';
import '../state/main_navigation_state.dart';
import '../theme/app_colors.dart';
import '../widgets/filahapilot_mark.dart';
import '../widgets/welcome/welcome_page.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import '../widgets/agri_fade.dart';

/// Ouverture de l'application : reprend la session gardée sur l'appareil, sinon
/// affiche la page d'accueil publique. Une personne déjà connectée ne voit que
/// le logo, le temps que le serveur réponde.
class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  final _sessionStorage = AppSessionStorage();
  bool _signedOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final session = await _sessionStorage.readValidSession();
    if (!mounted) return;
    if (session == null) {
      setState(() => _signedOut = true);
      return;
    }

    final auth = context.read<AuthState>();
    final resumed = await auth.resumeSession(session.user);
    if (!resumed) await _sessionStorage.clear();
    if (!mounted) return;
    if (!resumed) {
      setState(() => _signedOut = true);
      return;
    }

    context.read<MainNavigationState>().setIndex(
      session.activeIndex,
      remember: false,
    );
    _replaceWith(
      MainNavigationScreen(
        user: auth.currentUser ?? session.user,
        exploitation: session.exploitation,
      ),
    );
  }

  void _replaceWith(Widget screen) {
    Navigator.of(context).pushReplacement(AgriFadeRoute(screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: _signedOut
          ? WelcomePage(
              onLogin: () => _replaceWith(const LoginScreen()),
              onRegister: () => _replaceWith(const RegisterScreen()),
            )
          : const Center(child: FilahaPilotBrand(color: AppColors.white)),
    );
  }
}
