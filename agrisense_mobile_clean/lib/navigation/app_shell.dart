import 'package:flutter/material.dart';

import '../models/app_user.dart';
import 'app_modules.dart';

/// Cadre commun de l'application, accessible depuis toutes ses pages.
class AppShell extends InheritedWidget {
  const AppShell({
    super.key,
    required this.wide,
    required this.user,
    required this.openSection,
    required this.openModule,
    required this.openProfile,
    required this.returns,
    required super.child,
  });

  /// Vrai quand le menu latéral est affiché.
  final bool wide;

  final AppUser user;
  final ValueChanged<AppSection> openSection;
  final ValueChanged<AppModule> openModule;
  final VoidCallback openProfile;

  /// Prévient quand on revient d'une autre page vers les onglets principaux.
  final Listenable returns;

  static AppShell? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShell>();

  @override
  bool updateShouldNotify(AppShell oldWidget) =>
      wide != oldWidget.wide || user != oldWidget.user;
}
