import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../screens/chatbot_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/home_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/section_hub_screen.dart';
import '../screens/weather_screen.dart';
import '../services/app_session_storage.dart';
import '../services/browser_back_guard.dart';
import '../services/exploitation_api.dart';
import '../state/main_navigation_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_fade.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_side_menu.dart';
import 'app_modules.dart';
import 'app_shell.dart';
import 'module_page.dart';

/// Cadre de l'application : le menu reste affiché, les pages changent à côté.
///
/// Les pages s'ouvrent dans un navigateur placé à l'intérieur du cadre. Les
/// onglets principaux gardent leur état (défilement, saisies) grâce à un
/// [AgriFadeStack], qui passe de l'un à l'autre en fondu.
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
  final _pagesKey = GlobalKey<NavigatorState>();
  final _pages = _PagesObserver();
  MainNavigationState? _navState;
  DateTime? _lastBackHandledAt;
  late AppUser _user = widget.user;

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
        user: _user,
        exploitation: widget.exploitation,
        activeIndex: index,
      ),
    );
  }

  void _setUser(AppUser user) {
    setState(() => _user = user);
    _persistCurrentSession();
  }

  /// Une page peut refuser d'être quittée (saisie non enregistrée) : elle pose
  /// alors sa propre question et le menu ne change rien.
  bool _canLeavePage() {
    final top = _pages.top;
    if (top is ModalRoute &&
        !top.isFirst &&
        top.popDisposition == RoutePopDisposition.doNotPop) {
      _pagesKey.currentState?.maybePop();
      return false;
    }
    return true;
  }

  void _openSection(AppSection section) {
    if (!_canLeavePage()) return;
    _pagesKey.currentState?.popUntil((route) => route.isFirst);
    _navState?.setIndex(section.index);
  }

  void _openModule(AppModule module) {
    if (!_canLeavePage()) return;
    _pagesKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: module.routeName),
        builder: (_) => ModulePage(
          key: UniqueKey(),
          module: module,
          user: _user,
          exploitation: widget.exploitation,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  Future<void> _openProfile() async {
    if (!_canLeavePage()) return;
    final updated = await _pagesKey.currentState?.push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _user)),
    );
    if (updated != null && mounted) _setUser(updated);
  }

  Future<void> _handleSystemBack(MainNavigationState navState) async {
    final now = DateTime.now();
    final lastBackHandledAt = _lastBackHandledAt;
    if (lastBackHandledAt != null &&
        now.difference(lastBackHandledAt) < const Duration(milliseconds: 250)) {
      return;
    }
    _lastBackHandledAt = now;

    // Une fenêtre est ouverte par-dessus le cadre : c'est elle qu'on ferme.
    if (ModalRoute.of(context)?.isCurrent == false) {
      await Navigator.of(context).maybePop();
      return;
    }

    final pages = _pagesKey.currentState;
    if (pages != null && pages.canPop()) {
      await pages.maybePop();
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

  Route<void> _sectionsRoute(RouteSettings settings) {
    return MaterialPageRoute(
      settings: settings,
      builder: (_) =>
          _Sections(user: widget.user, exploitation: widget.exploitation),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppSpacing.wideLayout;
    final navState = context.watch<MainNavigationState>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unawaited(_handleSystemBack(navState));
      },
      child: AppShell(
        wide: wide,
        user: _user,
        openSection: _openSection,
        openModule: _openModule,
        openProfile: _openProfile,
        returns: _pages.returns,
        child: ValueListenableBuilder<AppModule?>(
          valueListenable: _pages.module,
          builder: (context, module, pages) {
            final section =
                module?.section ?? AppSection.values[navState.currentIndex];
            return Scaffold(
              body: Row(
                children: [
                  if (wide)
                    AppSideMenu(
                      section: module == null ? section : null,
                      module: module,
                      userName: _user.fullName,
                      farmName: widget.exploitation.name,
                      onSection: _openSection,
                      onModule: _openModule,
                      onAccount: _openProfile,
                    ),
                  // La clé garde les pages ouvertes quand le menu passe du
                  // côté au bas de l'écran.
                  Expanded(key: const ValueKey('pages'), child: pages!),
                ],
              ),
              bottomNavigationBar: wide
                  ? null
                  : AppBottomNav(active: section, onTap: _openSection),
            );
          },
          child: Navigator(
            key: _pagesKey,
            observers: [_pages],
            onGenerateRoute: _sectionsRoute,
          ),
        ),
      ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({required this.user, required this.exploitation});

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  Widget build(BuildContext context) {
    return AgriFadeStack(
      index: context.watch<MainNavigationState>().currentIndex,
      children: [
        HomeScreen(user: user, exploitation: exploitation),
        DashboardScreen(user: user, exploitation: exploitation),
        const SectionHubScreen(section: AppSection.crops),
        WeatherScreen(user: user, exploitation: exploitation),
        const SectionHubScreen(section: AppSection.economy),
        ChatbotScreen(user: user, exploitation: exploitation),
      ],
    );
  }
}

/// Suit les pages ouvertes pour savoir quelle entrée du menu allumer.
class _PagesObserver extends NavigatorObserver {
  final module = ValueNotifier<AppModule?>(null);
  final returns = ValueNotifier<int>(0);
  final _routes = <Route<dynamic>>[];

  Route<dynamic>? get top => _routes.isEmpty ? null : _routes.last;

  void _update() {
    AppModule? current;
    for (final route in _routes) {
      current = AppModule.fromRoute(route.settings.name) ?? current;
    }
    module.value = current;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _update();
    if (route is PageRoute && _routes.length == 1) returns.value += 1;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _routes.remove(oldRoute);
    if (newRoute != null) _routes.add(newRoute);
    _update();
  }
}
