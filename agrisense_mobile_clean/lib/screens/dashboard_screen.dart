import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/dashboard_summary.dart';
import '../services/dashboard_service.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/home/home_error.dart';
import '../widgets/profile_icon_button.dart';
import 'add_parcels_screen.dart';
import 'economic_management_screen.dart';
import 'equipment_screen.dart';
import 'parcel_comparison_screen.dart';
import 'planning_screen.dart';
import 'sales_screen.dart';
import 'stock_hub_screen.dart';
import 'technical_management_screen.dart';
import 'weather_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.showOnboardingCompleteMessage = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool showOnboardingCompleteMessage;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _dashboardService = DashboardService();

  late AppUser _currentUser = widget.user;
  bool _isLoading = true;
  String? _error;
  DashboardSummary? _summary;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    if (widget.showOnboardingCompleteMessage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AgriSnackBar.show(
          context,
          'Votre inscription est complète. Bienvenue dans AgriPilot.',
          type: AgriSnackType.success,
        );
      });
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final summary = await _dashboardService.summary(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } on DashboardServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement du tableau de bord impossible.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openAddParcels() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddParcelsScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
    if (mounted) await _loadDashboard();
  }

  void _openPlanning() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanningScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openOperations() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgriculturalOperationsScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openStocks() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StockHubScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openSales() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SalesScreen(user: _currentUser, exploitation: widget.exploitation),
      ),
    );
  }

  void _openEconomy() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EconomicManagementScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openComparison() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ParcelComparisonScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          availableParcels: const [],
        ),
      ),
    );
  }

  void _openWeather() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WeatherScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _openEquipment() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EquipmentScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: RefreshIndicator(
              onRefresh: _loadDashboard,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                children: [
                  _DashboardTopBar(
                    user: _currentUser,
                    onUserChanged: (user) =>
                        setState(() => _currentUser = user),
                  ),
                  const SizedBox(height: 12),
                  if (_isLoading)
                    const _DashboardLoading()
                  else if (_error != null)
                    HomeError(message: _error!, onRetry: _loadDashboard)
                  else if (summary == null)
                    const _EmptyPanel(
                      icon: Icons.dashboard_outlined,
                      title: 'Aucune donnée disponible pour le moment.',
                      message: 'Commencez par ajouter une parcelle.',
                    )
                  else ...[
                    _HeaderCard(user: _currentUser, summary: summary),
                    const SizedBox(height: 14),
                    _KpiGrid(summary: summary),
                    const SizedBox(height: 18),
                    _QuickActionsSection(
                      onAddParcel: _openAddParcels,
                      onPlanOperation: _openPlanning,
                      onRecordOperation: _openOperations,
                      onAddSale: _openSales,
                      onAddStock: _openStocks,
                      onMargins: _openEconomy,
                      onComparison: _openComparison,
                    ),
                    const SizedBox(height: 18),
                    _DashboardSection(
                      title: "Aujourd'hui / À faire",
                      actionLabel: 'Voir planification',
                      onAction: _openPlanning,
                      child: _OperationsOverview(
                        operations: summary.operations,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ResponsivePair(
                      first: _DashboardSection(
                        title: 'Suivi économique',
                        actionLabel: 'Voir marges',
                        onAction: _openEconomy,
                        child: _EconomyOverview(
                          economy: summary.economy,
                          onCosts: _openEconomy,
                          onSales: _openSales,
                          onMargins: _openEconomy,
                          onComparison: _openComparison,
                        ),
                      ),
                      second: _DashboardSection(
                        title: 'Alertes',
                        child: _AlertsOverview(alerts: summary.alerts),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DashboardSection(
                      title: 'Parcelles',
                      actionLabel: 'Voir toutes les parcelles',
                      onAction: _openAddParcels,
                      child: _ParcelsOverview(
                        parcels: summary.parcels,
                        onAddParcel: _openAddParcels,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ResponsivePair(
                      first: _DashboardSection(
                        title: 'Stocks et intrants',
                        actionLabel: 'Voir stocks',
                        onAction: _openStocks,
                        child: _StocksOverview(stocks: summary.stocks),
                      ),
                      second: _DashboardSection(
                        title: 'Ventes récentes',
                        actionLabel: 'Voir ventes',
                        onAction: _openSales,
                        child: _SalesOverview(sales: summary.sales),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DashboardSection(
                      title: 'Météo',
                      actionLabel: 'Voir météo',
                      onAction: _openWeather,
                      child: _WeatherOverview(weather: summary.weather),
                    ),
                    const SizedBox(height: 16),
                    _ResponsivePair(
                      first: _DashboardSection(
                        title: 'Ressources',
                        child: _ResourcesOverview(
                          equipment: summary.equipment,
                          workforce: summary.workforce,
                          onEquipment: _openEquipment,
                          onWorkforce: _openOperations,
                        ),
                      ),
                      second: _DashboardSection(
                        title: 'Résultats provisoires',
                        child: _ProvisionalNotice(economy: summary.economy),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({required this.user, required this.onUserChanged});

  final AppUser user;
  final ValueChanged<AppUser> onUserChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Tableau de bord',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        ProfileIconButton(user: user, onUserChanged: onUserChanged),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.user, required this.summary});

  final AppUser user;
  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final name = user.prenom.trim().isNotEmpty
        ? user.prenom.trim()
        : user.fullName.trim().isNotEmpty
        ? user.fullName.trim()
        : 'Bienvenue';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bonjour $name',
            style: AppTextStyles.headlineMedium.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          _HeaderLine(
            icon: Icons.agriculture_outlined,
            text: 'Exploitation : ${summary.exploitationName}',
          ),
          const SizedBox(height: 5),
          _HeaderLine(icon: Icons.calendar_today_outlined, text: _todayLabel()),
          const SizedBox(height: 5),
          _HeaderLine(
            icon: Icons.flag_outlined,
            text: summary.activeCampaign == null
                ? 'Campagne active : non définie'
                : 'Campagne active : ${summary.activeCampaign}',
          ),
        ],
      ),
    );
  }
}

class _HeaderLine extends StatelessWidget {
  const _HeaderLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.white.withValues(alpha: 0.86), size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.white.withValues(alpha: 0.92),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final kpis = summary.kpis;
    final cards = [
      _KpiData(
        'Parcelles',
        '${kpis.parcelsTotal}',
        '${kpis.activeParcels} actives',
        Icons.map_outlined,
        AppColors.primary,
      ),
      _KpiData(
        'Cultures',
        '${kpis.activeCultures}',
        'en cours',
        Icons.spa_outlined,
        AppColors.leaf,
      ),
      _KpiData(
        'À faire',
        '${kpis.operationsThisWeek}',
        '${kpis.operationsToday} aujourd’hui',
        Icons.event_note_outlined,
        AppColors.info,
      ),
      _KpiData(
        'Réalisées',
        '${kpis.realizedOperationsThisMonth}',
        'ce mois',
        Icons.task_alt_outlined,
        AppColors.success,
      ),
      _KpiData(
        'Coûts',
        formatCurrencyMad(kpis.monthCosts, decimals: 0),
        'ce mois',
        Icons.receipt_long_outlined,
        AppColors.earth,
      ),
      _KpiData(
        'Recettes',
        formatCurrencyMad(kpis.monthRevenue, decimals: 0),
        'ce mois',
        Icons.point_of_sale_outlined,
        AppColors.primary,
      ),
      _KpiData(
        'Marge',
        formatCurrencyMad(kpis.provisionalMargin, decimals: 0),
        'provisoire',
        Icons.trending_up_outlined,
        kpis.provisionalMargin < 0 ? AppColors.error : AppColors.success,
      ),
      _KpiData(
        'Alertes',
        '${kpis.activeAlerts}',
        '${kpis.overdueOperations} retard',
        Icons.warning_amber_rounded,
        kpis.activeAlerts > 0 ? AppColors.warning : AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 760
            ? 4
            : constraints.maxWidth >= 520
            ? 3
            : 2;
        return GridView.builder(
          itemCount: cards.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: constraints.maxWidth >= 760 ? 2.15 : 1.62,
          ),
          itemBuilder: (context, index) => _KpiCard(data: cards[index]),
        );
      },
    );
  }
}

class _KpiData {
  const _KpiData(this.title, this.value, this.subtitle, this.icon, this.color);

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});

  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(data.icon, color: data.color, size: 19),
              ),
              const Spacer(),
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.headlineSmall.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            data.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardSection extends StatelessWidget {
  const _DashboardSection({
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ResponsivePair extends StatelessWidget {
  const _ResponsivePair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 14),
              Expanded(child: second),
            ],
          );
        }
        return Column(children: [first, const SizedBox(height: 16), second]);
      },
    );
  }
}

class _OperationsOverview extends StatelessWidget {
  const _OperationsOverview({required this.operations});

  final List<DashboardOperation> operations;

  @override
  Widget build(BuildContext context) {
    if (operations.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.event_available_outlined,
        title: 'Aucune opération prévue pour aujourd’hui.',
        message: 'Les prochaines tâches apparaîtront ici après planification.',
      );
    }
    return Column(
      children: [
        for (final operation in operations.take(5))
          _OperationTile(operation: operation),
      ],
    );
  }
}

class _OperationTile extends StatelessWidget {
  const _OperationTile({required this.operation});

  final DashboardOperation operation;

  @override
  Widget build(BuildContext context) {
    final color = _operationStatusColor(operation.status);
    return _ListTileFrame(
      icon: Icons.agriculture_outlined,
      iconColor: color,
      title: operation.name,
      subtitle:
          '${operation.parcel} • ${operation.culture} • ${formatDateTimeFr(operation.plannedDate)}',
      trailing: _StatusPill(
        label: _operationStatusLabel(operation.status),
        color: color,
      ),
    );
  }
}

class _EconomyOverview extends StatelessWidget {
  const _EconomyOverview({
    required this.economy,
    required this.onCosts,
    required this.onSales,
    required this.onMargins,
    required this.onComparison,
  });

  final DashboardEconomy economy;
  final VoidCallback onCosts;
  final VoidCallback onSales;
  final VoidCallback onMargins;
  final VoidCallback onComparison;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StatusPill(
          label: 'Résultats provisoires',
          color: AppColors.info,
        ),
        const SizedBox(height: 12),
        _MetricLine(
          label: 'Coûts totaux',
          value: formatCurrencyMad(economy.monthCosts),
        ),
        _MetricLine(
          label: 'Recettes totales',
          value: formatCurrencyMad(economy.monthRevenue),
        ),
        _MetricLine(
          label: 'Marge brute provisoire',
          value: formatCurrencyMad(economy.grossMargin),
          valueColor: economy.grossMargin < 0
              ? AppColors.error
              : AppColors.success,
        ),
        const SizedBox(height: 10),
        if (economy.bestParcel != null)
          _HighlightLine(
            icon: Icons.star_outline,
            label: 'Parcelle la plus rentable',
            value: economy.bestParcel!.label,
          ),
        if (economy.mostExpensiveParcel != null)
          _HighlightLine(
            icon: Icons.receipt_long_outlined,
            label: 'Parcelle la plus coûteuse',
            value: economy.mostExpensiveParcel!.label,
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SmallAction(
              label: 'Coûts',
              icon: Icons.receipt_long_outlined,
              onTap: onCosts,
            ),
            _SmallAction(
              label: 'Ventes',
              icon: Icons.point_of_sale_outlined,
              onTap: onSales,
            ),
            _SmallAction(
              label: 'Marges',
              icon: Icons.trending_up_outlined,
              onTap: onMargins,
            ),
            _SmallAction(
              label: 'Comparer',
              icon: Icons.compare_arrows_rounded,
              onTap: onComparison,
            ),
          ],
        ),
      ],
    );
  }
}

class _ParcelsOverview extends StatelessWidget {
  const _ParcelsOverview({required this.parcels, required this.onAddParcel});

  final DashboardParcels parcels;
  final VoidCallback onAddParcel;

  @override
  Widget build(BuildContext context) {
    if (parcels.total == 0) {
      return _EmptyPanel(
        icon: Icons.map_outlined,
        title: 'Aucune parcelle enregistrée.',
        message: 'Commencez par ajouter une parcelle.',
        actionLabel: 'Ajouter une parcelle',
        onAction: onAddParcel,
      );
    }
    return Column(
      children: [
        for (final parcel in parcels.items)
          _ListTileFrame(
            icon: parcel.status == 'Active'
                ? Icons.eco_outlined
                : Icons.warning_amber_rounded,
            iconColor: parcel.status == 'Active'
                ? AppColors.primary
                : AppColors.warning,
            title: parcel.name,
            subtitle:
                '${parcel.culture} • ${formatHectares(parcel.areaHa)}\nDernière : ${parcel.lastOperation ?? '--'} • Prochaine : ${parcel.nextOperation ?? '--'}',
            trailing: _StatusPill(
              label: parcel.status,
              color: parcel.status == 'Active'
                  ? AppColors.success
                  : AppColors.warning,
            ),
          ),
      ],
    );
  }
}

class _StocksOverview extends StatelessWidget {
  const _StocksOverview({required this.stocks});

  final DashboardStocks stocks;

  @override
  Widget build(BuildContext context) {
    if (stocks.articles == 0) {
      return const _EmptyPanel(
        icon: Icons.inventory_2_outlined,
        title: 'Aucun stock enregistré.',
        message: 'Les intrants et carburants apparaîtront ici après achat.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricLine(label: 'Articles en stock', value: '${stocks.articles}'),
        _MetricLine(label: 'Stock faible', value: '${stocks.lowStock}'),
        _MetricLine(label: 'Ruptures', value: '${stocks.outOfStock}'),
        _MetricLine(
          label: 'Carburant disponible',
          value: '${formatNumber(stocks.fuelAvailable, decimals: 1)} L',
        ),
        if (stocks.criticalItems.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final item in stocks.criticalItems.take(4))
            _AlertMiniLine(
              message:
                  '${item.name} : ${formatNumber(item.quantity)} ${item.unit}',
              color: item.status == 'RUPTURE'
                  ? AppColors.error
                  : AppColors.warning,
            ),
        ],
      ],
    );
  }
}

class _SalesOverview extends StatelessWidget {
  const _SalesOverview({required this.sales});

  final DashboardSales sales;

  @override
  Widget build(BuildContext context) {
    if (sales.recent.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.point_of_sale_outlined,
        title: 'Aucune vente enregistrée.',
        message: 'Les dernières ventes apparaîtront ici.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricLine(
          label: 'Total ventes du mois',
          value: formatCurrencyMad(sales.monthTotal),
        ),
        const SizedBox(height: 8),
        for (final sale in sales.recent.take(4))
          _ListTileFrame(
            icon: Icons.sell_outlined,
            iconColor: AppColors.primary,
            title: sale.product,
            subtitle:
                '${sale.parcel} • ${formatNumber(sale.quantity)} ${sale.unit} • ${formatDateTimeFr(sale.saleDate)}',
            trailing: Text(
              formatCurrencyMad(sale.amount, decimals: 0),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
      ],
    );
  }
}

class _AlertsOverview extends StatelessWidget {
  const _AlertsOverview({required this.alerts});

  final List<DashboardAlert> alerts;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.check_circle_outline,
        title: 'Aucune alerte importante.',
        message: 'La situation générale est stable pour le moment.',
      );
    }
    return Column(
      children: [
        for (final alert in alerts.take(6))
          _AlertMiniLine(
            message: alert.message,
            color: _alertColor(alert.severity),
          ),
      ],
    );
  }
}

class _WeatherOverview extends StatelessWidget {
  const _WeatherOverview({required this.weather});

  final DashboardWeather? weather;

  @override
  Widget build(BuildContext context) {
    final value = weather;
    if (value == null) {
      return const _EmptyPanel(
        icon: Icons.wb_cloudy_outlined,
        title: 'Météo non disponible pour le moment.',
        message:
            'Renseignez la localisation de l’exploitation pour importer la météo.',
      );
    }
    final rain = value.rain ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricLine(
          label: 'Température actuelle',
          value: value.temperature == null
              ? '--'
              : '${formatNumber(value.temperature, decimals: 1)} °C',
        ),
        _MetricLine(
          label: 'Humidité',
          value: value.humidity == null
              ? '--'
              : '${formatNumber(value.humidity, decimals: 0)} %',
        ),
        _MetricLine(
          label: 'Pluie prévue / observée',
          value: rain <= 0 ? 'Non' : '${formatNumber(rain, decimals: 1)} mm',
        ),
        _MetricLine(
          label: 'Vent',
          value: value.wind == null
              ? '--'
              : '${formatNumber(value.wind, decimals: 0)} km/h',
        ),
        const SizedBox(height: 8),
        _AlertMiniLine(
          message: rain <= 0
              ? 'Conseil : conditions favorables, vérifier le besoin d’irrigation.'
              : 'Conseil : pluie détectée, adapter irrigation et traitement.',
          color: AppColors.info,
        ),
      ],
    );
  }
}

class _ResourcesOverview extends StatelessWidget {
  const _ResourcesOverview({
    required this.equipment,
    required this.workforce,
    required this.onEquipment,
    required this.onWorkforce,
  });

  final DashboardEquipment equipment;
  final DashboardWorkforce workforce;
  final VoidCallback onEquipment;
  final VoidCallback onWorkforce;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetricLine(
          label: 'Équipements actifs',
          value: '${equipment.active}/${equipment.total}',
        ),
        _MetricLine(
          label: 'Équipements en panne',
          value: '${equipment.down}',
          valueColor: equipment.down > 0 ? AppColors.error : AppColors.success,
        ),
        _MetricLine(
          label: 'Main-d’œuvre active',
          value: '${workforce.active}/${workforce.total}',
        ),
        _MetricLine(label: 'Permanents', value: '${workforce.permanent}'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SmallAction(
              label: 'Équipements',
              icon: Icons.precision_manufacturing_outlined,
              onTap: onEquipment,
            ),
            _SmallAction(
              label: 'Main-d’œuvre',
              icon: Icons.groups_2_outlined,
              onTap: onWorkforce,
            ),
          ],
        ),
      ],
    );
  }
}

class _ProvisionalNotice extends StatelessWidget {
  const _ProvisionalNotice({required this.economy});

  final DashboardEconomy economy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Icon(Icons.info_outline, color: AppColors.info),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Les résultats économiques sont provisoires tant que la campagne n’est pas clôturée.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionsSection extends StatelessWidget {
  const _QuickActionsSection({
    required this.onAddParcel,
    required this.onPlanOperation,
    required this.onRecordOperation,
    required this.onAddSale,
    required this.onAddStock,
    required this.onMargins,
    required this.onComparison,
  });

  final VoidCallback onAddParcel;
  final VoidCallback onPlanOperation;
  final VoidCallback onRecordOperation;
  final VoidCallback onAddSale;
  final VoidCallback onAddStock;
  final VoidCallback onMargins;
  final VoidCallback onComparison;

  @override
  Widget build(BuildContext context) {
    final actions = [
      _QuickActionData(
        'Ajouter une parcelle',
        Icons.add_location_alt_outlined,
        onAddParcel,
      ),
      _QuickActionData('Planifier', Icons.event_note_outlined, onPlanOperation),
      _QuickActionData(
        'Réaliser',
        Icons.agriculture_outlined,
        onRecordOperation,
      ),
      _QuickActionData('Vente', Icons.point_of_sale_outlined, onAddSale),
      _QuickActionData('Stock', Icons.inventory_2_outlined, onAddStock),
      _QuickActionData('Marges', Icons.trending_up_outlined, onMargins),
      _QuickActionData('Comparer', Icons.compare_arrows_rounded, onComparison),
    ];

    return _DashboardSection(
      title: 'Actions rapides',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = constraints.maxWidth >= 760
              ? (constraints.maxWidth - 36) / 4
              : constraints.maxWidth >= 520
              ? (constraints.maxWidth - 24) / 3
              : (constraints.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final action in actions)
                SizedBox(
                  width: buttonWidth,
                  child: _QuickActionButton(action: action),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuickActionData {
  const _QuickActionData(this.label, this.icon, this.onTap);

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({required this.action});

  final _QuickActionData action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryLight,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(action.icon, color: AppColors.primaryDark, size: 18),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListTileFrame extends StatelessWidget {
  const _ListTileFrame({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    this.valueColor = AppColors.text,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightLine extends StatelessWidget {
  const _HighlightLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label : $value',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertMiniLine extends StatelessWidget {
  const _AlertMiniLine({required this.message, required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.circle, color: color, size: 8),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        side: const BorderSide(color: AppColors.border),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 30),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 480,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Chargement du tableau de bord...',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: AppColors.overlayDark,
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

String _operationStatusLabel(String status) {
  switch (status) {
    case 'EN_RETARD':
      return 'En retard';
    case 'AUJOURD_HUI':
      return 'Aujourd’hui';
    default:
      return 'À venir';
  }
}

Color _operationStatusColor(String status) {
  switch (status) {
    case 'EN_RETARD':
      return AppColors.error;
    case 'AUJOURD_HUI':
      return AppColors.primary;
    default:
      return AppColors.info;
  }
}

Color _alertColor(String severity) {
  switch (severity) {
    case 'danger':
      return AppColors.error;
    case 'warning':
      return AppColors.warning;
    default:
      return AppColors.info;
  }
}

String _todayLabel() {
  final now = DateTime.now();
  final weekday = const [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ][now.weekday - 1];
  return '${weekday[0].toUpperCase()}${weekday.substring(1)} ${formatDateTimeFr(now)}';
}
