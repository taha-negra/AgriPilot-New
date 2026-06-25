import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_decorations.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/parcel_selector_bar.dart';
import '../widgets/profile_icon_button.dart';
import 'cost_details_screen.dart';
import 'labor_economy_screen.dart';
import 'margins_screen.dart';
import 'parcel_comparison_screen.dart';
import 'sales_screen.dart';

class EconomicManagementScreen extends StatefulWidget {
  const EconomicManagementScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.parcel,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel? parcel;

  @override
  State<EconomicManagementScreen> createState() =>
      _EconomicManagementScreenState();
}

class _EconomicManagementScreenState extends State<EconomicManagementScreen> {
  final _parcelleApi = ParcelleApi();

  late AppUser _currentUser;
  bool _isLoadingParcels = true;
  String? _parcelError;
  List<FarmParcel> _parcels = const [];
  FarmParcel? _selectedParcel;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _selectedParcel = widget.parcel;
    _loadParcels();
  }

  Future<void> _loadParcels() async {
    setState(() {
      _isLoadingParcels = true;
      _parcelError = null;
    });

    try {
      final rows = await _parcelleApi.findByExploitation(
        widget.exploitation.id,
      );
      final parsed = rows
          .map(FarmParcel.fromBackend)
          .whereType<FarmParcel>()
          .toList();
      final initial = widget.parcel;
      final parcels = [...parsed];
      if (initial != null &&
          !parcels.any((parcel) => _sameParcel(parcel, initial))) {
        parcels.insert(0, initial);
      }

      if (!mounted) return;
      setState(() {
        _parcels = parcels;
        _selectedParcel =
            _resolveSelectedParcel(parcels, _selectedParcel) ??
            (parcels.isNotEmpty ? parcels.first : null);
        _isLoadingParcels = false;
      });
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _parcelError = error.message;
        _isLoadingParcels = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _parcelError = 'Chargement des parcelles impossible.';
        _isLoadingParcels = false;
      });
    }
  }

  void _openCosts(BuildContext context) {
    final selected = _selectedParcel;
    if (selected == null) {
      _showMissingParcelMessage();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CostDetailsScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          parcel: selected,
          availableParcels: _parcels,
        ),
      ),
    );
  }

  // Les fonctions _openHarvests et _openHarvestStock ont ete retirees :
  // les ecrans Recoltes / Stock de recolte sont desormais accessibles
  // via Cultures > Stock > Stock production (StockHubScreen).

  void _openSales(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SalesScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          parcel: _selectedParcel,
          availableParcels: _parcels,
        ),
      ),
    );
  }

  void _openLaborEconomy(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LaborEconomyScreen(
          user: widget.user,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openMargins(BuildContext context) {
    final selected = _selectedParcel;
    if (selected == null) {
      _showMissingParcelMessage();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MarginsScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          parcel: selected,
          availableParcels: _parcels,
        ),
      ),
    );
  }

  void _openComparison(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ParcelComparisonScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          availableParcels: _parcels,
        ),
      ),
    );
  }

  void _showMissingParcelMessage() {
    AgriSnackBar.show(
      context,
      _parcelError ??
          'Ajoutez une parcelle avant de consulter les ventes, coûts ou marges.',
      type: AgriSnackType.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Gestion économique',
              showBack: Navigator.of(context).canPop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadParcels,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _FarmEconomyIntroCard(
                        exploitationName: widget.exploitation.name,
                        parcelsCount: _parcels.length,
                        isLoading: _isLoadingParcels,
                      ),
                      if (_parcelError != null) ...[
                        const SizedBox(height: 12),
                        _EconomyMessageCard(
                          icon: Icons.warning_amber_rounded,
                          title: 'Parcelles non chargées',
                          message:
                              'Les volets économiques restent accessibles, mais le choix de parcelle dépend du chargement des données.',
                        ),
                      ],
                      const SizedBox(height: 20),
                      _EconomyActionCard(
                        icon: Icons.receipt_long_outlined,
                        title: 'Coûts',
                        subtitle: 'Consulter les charges par parcelle',
                        color: AppColors.leaf,
                        onTap: () => _openCosts(context),
                      ),
                      const SizedBox(height: 12),
                      _EconomyActionCard(
                        icon: Icons.groups_2_outlined,
                        title: 'Main-d’œuvre',
                        subtitle: 'Répartition des salaires permanents',
                        color: AppColors.primaryMedium,
                        onTap: () => _openLaborEconomy(context),
                      ),
                      // Les cartes "Recoltes" et "Stock de recolte" ont ete
                      // deplacees vers le hub Stock (Gestion technique > Stock),
                      // pour eviter la duplication avec "Intrants & stocks".
                      // Le stock de production se consulte desormais via :
                      //   Cultures > Stock > Stock production
                      const SizedBox(height: 12),
                      _EconomyActionCard(
                        icon: Icons.point_of_sale_outlined,
                        title: 'Ventes',
                        subtitle: 'Vendre les lots issus du stock de récolte',
                        color: AppColors.primary,
                        onTap: () => _openSales(context),
                      ),
                      const SizedBox(height: 12),
                      _EconomyActionCard(
                        icon: Icons.trending_up_outlined,
                        title: 'Marges',
                        subtitle: 'Comparer les ventes et les coûts',
                        color: AppColors.earth,
                        onTap: () => _openMargins(context),
                      ),
                      const SizedBox(height: 12),
                      _EconomyActionCard(
                        icon: Icons.compare_arrows_rounded,
                        title: 'Comparaison',
                        subtitle:
                            'Comparer les recettes, charges et marges des parcelles',
                        color: AppColors.sky,
                        onTap: () => _openComparison(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EconomicComingSoonScreen extends StatefulWidget {
  const EconomicComingSoonScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.title,
    required this.icon,
    required this.selectedParcel,
    required this.parcels,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final String title;
  final IconData icon;
  final FarmParcel selectedParcel;
  final List<FarmParcel> parcels;

  @override
  State<EconomicComingSoonScreen> createState() =>
      _EconomicComingSoonScreenState();
}

class _EconomicComingSoonScreenState extends State<EconomicComingSoonScreen> {
  late FarmParcel _selectedParcel = widget.selectedParcel;
  late AppUser _currentUser = widget.user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.scaffoldBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: Navigator.of(context).maybePop,
          icon: const Icon(Icons.arrow_back, color: AppColors.primaryDark),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          ProfileIconButton(
            user: _currentUser,
            onUserChanged: (user) => setState(() => _currentUser = user),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
          children: [
            ParcelSelectorBar(
              parcels: widget.parcels,
              selectedParcel: _selectedParcel,
              label: '${widget.title} par parcelle',
              onSelected: (parcel) => setState(() => _selectedParcel = parcel),
            ),
            const SizedBox(height: 18),
            _EconomyMessageCard(
              icon: widget.icon,
              title: '${widget.title} - ${_selectedParcel.name}',
              message:
                  'Cette partie sera reliée au module économique de la parcelle.',
            ),
          ],
        ),
      ),
    );
  }
}

class _FarmEconomyIntroCard extends StatelessWidget {
  const _FarmEconomyIntroCard({
    required this.exploitationName,
    required this.parcelsCount,
    required this.isLoading,
  });

  final String exploitationName;
  final int parcelsCount;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.elevatedCard(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: AppColors.primary,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exploitationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleLarge.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isLoading
                      ? 'Chargement des parcelles...'
                      : parcelsCount > 0
                      ? '$parcelsCount parcelle(s) disponibles. Analysez coûts, ventes, marges ou comparaison.'
                      : 'Aucune parcelle disponible pour le moment.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EconomyActionCard extends StatelessWidget {
  const _EconomyActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.headlineSmall.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.primaryDark),
            ],
          ),
        ),
      ),
    );
  }
}

class _EconomyMessageCard extends StatelessWidget {
  const _EconomyMessageCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppDecorations.elevatedCard(),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 42),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

FarmParcel? _resolveSelectedParcel(
  List<FarmParcel> parcels,
  FarmParcel? selected,
) {
  if (selected == null) return null;
  for (final parcel in parcels) {
    if (_sameParcel(parcel, selected)) return parcel;
  }
  return null;
}

bool _sameParcel(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.id == b.id;
}
