import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../widgets/agri_fade.dart';
import '../widgets/agri_tabs.dart';
import 'intrants_stock_screen.dart';
import 'production_stock_screen.dart';

/// Stocks de l'exploitation : ce qu'on achète d'un côté, ce qu'on récolte de
/// l'autre.
class StockHubScreen extends StatefulWidget {
  const StockHubScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<StockHubScreen> createState() => _StockHubScreenState();
}

class _StockHubScreenState extends State<StockHubScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = AgriTabs(
      tabs: const [AgriTab('Intrants'), AgriTab('Récoltes')],
      selected: _tab,
      onSelect: (tab) => setState(() => _tab = tab),
    );
    // Les deux pages restent ouvertes : changer d'onglet ne recharge rien.
    return AgriFadeStack(
      index: _tab,
      children: [
        IntrantsStockScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          tabs: tabs,
        ),
        ProductionStockScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          tabs: tabs,
        ),
      ],
    );
  }
}
