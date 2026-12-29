import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_cache.dart';

/// Page qui se met à jour seule quand le serveur renvoie des données plus
/// récentes que celles affichées.
mixin LiveServerData<T extends StatefulWidget> on State<T> {
  StreamSubscription<String>? _freshData;

  /// Débuts d'adresse des données affichées par la page.
  List<String> get serverData;

  /// Relit les données sans vider l'écran.
  Future<void> reloadQuietly();

  @override
  void initState() {
    super.initState();
    _freshData = ApiCache.instance.updates.listen((path) {
      if (mounted && serverData.any(path.startsWith)) reloadQuietly();
    });
  }

  @override
  void dispose() {
    _freshData?.cancel();
    super.dispose();
  }
}

/// « Tirer pour actualiser » : va toujours chercher les données au serveur.
class AgriRefresh extends StatelessWidget {
  const AgriRefresh({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () {
      ApiCache.instance.expire();
      return onRefresh();
    },
    child: child,
  );
}
