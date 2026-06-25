import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../screens/chatbot_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/economic_management_screen.dart';
import '../screens/home_screen.dart';
import '../screens/technical_management_screen.dart';
import '../screens/weather_screen.dart';
import '../services/app_session_storage.dart';
import '../services/browser_back_guard.dart';
import '../services/exploitation_api.dart';
import '../state/main_navigation_state.dart';
import '../widgets/app_bottom_nav.dart';

/// Écran racine qui enveloppe les 5 sections principales dans un [IndexedStack].
///
/// Le [IndexedStack] préserve l'état de chaque onglet (scroll, saisies, etc.)
/// et le bouton retour système fonctionne normalement pour les sous-écrans poussés.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  final _sessionStorage = AppSessionStorage();
  final _browserBackGuard = createBrowserBackGuard();
  MainNavigationState? _navState;
  DateTime? _lastBackHandledAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _browserBackGuard.attach(() async {
      final navState = _navState;
      if (!mounted || navState == null) return;
      await _handleSystemBack(navState);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextNavState = context.read<MainNavigationState>();
    if (_navState == nextNavState) return;
    _navState?.removeListener(_persistCurrentSession);
    _navState = nextNavState..addListener(_persistCurrentSession);
    _persistCurrentSession();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.resumed) {
      _persistCurrentSession();
    }
  }

  @override
  void dispose() {
    _navState?.removeListener(_persistCurrentSession);
    _browserBackGuard.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _persistCurrentSession() {
    final index = _navState?.currentIndex ?? 0;
    unawaited(
      _sessionStorage.saveMainSession(
        user: widget.user,
        exploitation: widget.exploitation,
        activeIndex: index,
      ),
    );
  }

  Future<void> _handleSystemBack(MainNavigationState navState) async {
    final now = DateTime.now();
    final lastBackHandledAt = _lastBackHandledAt;
    if (lastBackHandledAt != null &&
        now.difference(lastBackHandledAt) < const Duration(milliseconds: 250)) {
      return;
    }
    _lastBackHandledAt = now;

    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    if (navState.goBack()) return;

    if (navState.currentIndex != 0) {
      navState.setIndex(0, remember: false);
      return;
    }

    if (!mounted) return;

    _browserBackGuard.exitApp();
    _browserBackGuard.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MainNavigationState>(
      builder: (context, navState, _) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            unawaited(_handleSystemBack(navState));
          },
          child: Scaffold(
            body: IndexedStack(
              index: navState.currentIndex,
              children: [
                HomeScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
                DashboardScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
                TechnicalManagementScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
                WeatherScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
                EconomicManagementScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
                ChatbotScreen(
                  user: widget.user,
                  exploitation: widget.exploitation,
                ),
              ],
            ),
            bottomNavigationBar: AppBottomNav(
              activeIndex: navState.currentIndex,
              onTap: (index) => navState.setIndex(index),
            ),
          ),
        );
      },
    );
  }
}
