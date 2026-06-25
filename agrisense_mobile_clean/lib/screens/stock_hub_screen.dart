import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../widgets/animated_tap_scale.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/profile_icon_button.dart';
import 'intrants_stock_screen.dart';
import 'production_stock_screen.dart';

/// Ecran "Hub" du module Stock.
///
/// Affiche deux gros choix :
///   1. Stock intrants    -> IntrantsStockScreen (semences, fertilisants,
///                            phytosanitaires, carburant, autres)
///   2. Stock production  -> HarvestStockScreen (lots de recolte, quantites
///                            restantes, statuts)
///
/// Cette page remplace l'ancienne navigation eclatee qui avait :
///   - "Intrants & stocks" dans Gestion technique
///   - "Recoltes" + "Stock de recolte" dans Gestion economique
///
/// Centraliser les deux flux sous un seul point d'entree clarifie le mental
/// model utilisateur : tout ce qui est "stocke" est sous "Stock".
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
  late AppUser _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  void _openIntrantsStock() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IntrantsStockScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          showBack: true,
        ),
      ),
    );
  }

  void _openProductionStock() {
    // Vue agregee par culture (sans distinction par parcelle).
    // Le precharge des parcelles n'est plus necessaire car la liste est
    // construite directement a partir de toutes les recoltes de l'exploitation.
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductionStockScreen(
          user: widget.user,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Stock',
                  showBack: true,
                  actions: [
                    ProfileIconButton(
                      user: _currentUser,
                      onUserChanged: (user) =>
                          setState(() => _currentUser = user),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                    children: [
                      Text(
                        widget.exploitation.name.isEmpty
                            ? 'Exploitation'
                            : widget.exploitation.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Choisissez la catégorie de stock à consulter.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 26),
                      _StockHubTile(
                        title: 'Stock intrants',
                        subtitle:
                            'Semences, fertilisants, produits phytosanitaires, carburant et autres consommables.',
                        icon: Icons.inventory_2_outlined,
                        backgroundColor: const Color(0xFFEAF6EF),
                        iconColor: AppColors.primary,
                        onTap: _openIntrantsStock,
                      ),
                      const SizedBox(height: 16),
                      _StockHubTile(
                        title: 'Stock production',
                        subtitle:
                            'Totaux par culture (toutes parcelles confondues) : quantités récoltées et restant en stock.',
                        icon: Icons.agriculture_outlined,
                        backgroundColor: const Color(0xFFFDF3E2),
                        iconColor: const Color(0xFFB07016),
                        onTap: _openProductionStock,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StockHubTile extends StatelessWidget {
  const _StockHubTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: iconColor.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: iconColor, size: 28),
          ],
        ),
      ),
    );
  }
}
