import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/dashboard_summary.dart';
import '../navigation/app_modules.dart';
import '../navigation/app_shell.dart';
import '../services/dashboard_service.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_section_header.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/home/home_error.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/agri_task_row.dart';
import '../widgets/task_status.dart';
import 'add_parcels_screen.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_figures.dart';
import '../widgets/live_server_data.dart';
import '../utils/french_text.dart';
import '../widgets/agri_fade.dart';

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

class _DashboardScreenState extends State<DashboardScreen> with LiveServerData {
  final _dashboardService = DashboardService();

  AppUser get _currentUser => widget.user;
  Listenable? _returns;
  bool _isLoading = true;
  String? _error;
  DashboardSummary? _summary;

  @override
  List<String> get serverData => const ['/dashboard/summary/'];

  @override
  Future<void> reloadQuietly() => _loadDashboard(quiet: _summary != null);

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final returns = AppShell.maybeOf(context)?.returns;
    if (returns == _returns) return;
    _returns?.removeListener(_refresh);
    _returns = returns?..addListener(_refresh);
  }

  @override
  void dispose() {
    _returns?.removeListener(_refresh);
    super.dispose();
  }

  /// Au retour d'une autre page, les données sont relues sans vider l'écran.
  void _refresh() => _loadDashboard(quiet: _summary != null);

  Future<void> _loadDashboard({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final summary = await _dashboardService.summary(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } on DashboardServiceException catch (error) {
      if (!mounted || quiet) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || quiet) return;
      setState(() {
        _error = 'Chargement du bilan impossible.';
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

  void _openPlanning() =>
      AppShell.maybeOf(context)?.openModule(AppModule.planning);

  void _openOperations() =>
      AppShell.maybeOf(context)?.openModule(AppModule.operations);

  void _openStocks() => AppShell.maybeOf(context)?.openModule(AppModule.stocks);

  void _openSales() => AppShell.maybeOf(context)?.openModule(AppModule.sales);

  void _openCosts() => AppShell.maybeOf(context)?.openModule(AppModule.costs);

  void _openEconomy() =>
      AppShell.maybeOf(context)?.openModule(AppModule.margins);

  void _openComparison() =>
      AppShell.maybeOf(context)?.openModule(AppModule.comparison);

  void _openWeather() =>
      AppShell.maybeOf(context)?.openSection(AppSection.weather);

  void _openEquipment() =>
      AppShell.maybeOf(context)?.openModule(AppModule.equipment);

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Bilan',
              subtitle: summary?.activeCampaign == null
                  ? null
                  : 'Campagne ${summary!.activeCampaign}',
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadDashboard,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  children: [
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const _DashboardLoading()
                        else if (_error != null)
                          HomeError(message: _error!, onRetry: _loadDashboard)
                        else if (summary == null)
                          AgriPanel(
                            children: [
                              _EmptyRow(
                                title: 'Aucune donnée pour le moment',
                                message: 'Commencez par ajouter une parcelle.',
                                actionLabel: 'Ajouter une parcelle',
                                onAction: _openAddParcels,
                              ),
                            ],
                          )
                        else ...[
                          _MonthResult(
                            economy: summary.economy,
                            onCosts: _openCosts,
                            onSales: _openSales,
                            onMargins: _openEconomy,
                            onComparison: _openComparison,
                          ),
                          const SizedBox(height: 14),
                          _Figures(kpis: summary.kpis),
                          const SizedBox(height: 28),
                          _ResponsivePair(
                            first: _DashboardSection(
                              title: 'À faire',
                              actionLabel: 'Ouvrir le planning',
                              onAction: _openPlanning,
                              rows: _operationRows(summary.operations),
                            ),
                            second: _DashboardSection(
                              title: 'Alertes',
                              rows: _alertRows(summary.alerts),
                            ),
                          ),
                          const SizedBox(height: 28),
                          _Shortcuts(
                            onAddParcel: _openAddParcels,
                            onPlanOperation: _openPlanning,
                            onRecordOperation: _openOperations,
                            onAddSale: _openSales,
                            onAddStock: _openStocks,
                          ),
                          const SizedBox(height: 28),
                          _DashboardSection(
                            title: 'Parcelles',
                            actionLabel: 'Ajouter',
                            onAction: _openAddParcels,
                            rows: _parcelRows(summary.parcels, _openAddParcels),
                          ),
                          const SizedBox(height: 28),
                          _ResponsivePair(
                            first: _DashboardSection(
                              title: 'Stocks et intrants',
                              actionLabel: 'Voir les stocks',
                              onAction: _openStocks,
                              rows: _stockRows(summary.stocks),
                            ),
                            second: _DashboardSection(
                              title: 'Ventes récentes',
                              actionLabel: 'Voir les ventes',
                              onAction: _openSales,
                              rows: _saleRows(summary.sales),
                            ),
                          ),
                          const SizedBox(height: 28),
                          _ResponsivePair(
                            first: _DashboardSection(
                              title: 'Météo',
                              actionLabel: 'Voir la météo',
                              onAction: _openWeather,
                              rows: _weatherRows(summary.weather),
                            ),
                            second: _DashboardSection(
                              title: 'Équipements et main-d’œuvre',
                              rows: _resourceRows(
                                summary.equipment,
                                summary.workforce,
                                onEquipment: _openEquipment,
                                onWorkforce: _openOperations,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le résultat du mois : la marge, puis les recettes et les coûts qui la font.
class _MonthResult extends StatelessWidget {
  const _MonthResult({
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
    final loss = economy.grossMargin < 0;
    final figure = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Marge brute du mois', style: AppTextStyles.titleMedium),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatMoney(economy.grossMargin, decimals: 0),
            style: AppTextStyles.figure.copyWith(
              fontSize: 28,
              color: loss ? AppColors.error : AppColors.text,
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Provisoire tant que la campagne n’est pas clôturée.',
          style: AppTextStyles.bodySmall,
        ),
      ],
    );
    final highest = math.max(economy.monthRevenue, economy.monthCosts);
    final bars = Column(
      children: [
        _AmountBar(
          label: 'Recettes',
          amount: economy.monthRevenue,
          highest: highest,
          color: AppColors.primary,
        ),
        const SizedBox(height: 16),
        _AmountBar(
          label: 'Coûts',
          amount: economy.monthCosts,
          highest: highest,
          color: AppColors.costFuel,
        ),
      ],
    );
    final facts = [
      if (economy.bestParcel != null)
        ('Parcelle la plus rentable', economy.bestParcel!.label),
      if (economy.mostExpensiveParcel != null)
        ('Parcelle la plus coûteuse', economy.mostExpensiveParcel!.label),
    ];

    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [figure, const SizedBox(height: 22), bars],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 5, child: figure),
                  const SizedBox(width: 40),
                  Expanded(flex: 6, child: bars),
                ],
              );
            },
          ),
        ),
        for (final (label, value) in facts)
          if (AppSpacing.isPhone(context))
            _FactLine(label: label, value: value)
          else
            _MetricLine(label: label, value: value),
        Padding(
          padding: const EdgeInsets.all(16),
          child: AppSpacing.isPhone(context)
              ? _ActionGrid([
                  _SmallAction(label: 'Coûts', onTap: onCosts),
                  _SmallAction(label: 'Ventes', onTap: onSales),
                  _SmallAction(label: 'Marges', onTap: onMargins),
                  _SmallAction(label: 'Comparer', onTap: onComparison),
                ])
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SmallAction(label: 'Coûts', onTap: onCosts),
                    _SmallAction(label: 'Ventes', onTap: onSales),
                    _SmallAction(label: 'Marges', onTap: onMargins),
                    _SmallAction(
                      label: 'Comparer les parcelles',
                      onTap: onComparison,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Boutons par deux, de même largeur, sur téléphone.
class _ActionGrid extends StatelessWidget {
  const _ActionGrid(this.actions);

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 8,
      children: [
        for (var i = 0; i < actions.length; i += 2)
          Row(
            spacing: 8,
            children: [
              Expanded(child: actions[i]),
              Expanded(
                child: i + 1 < actions.length
                    ? actions[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
      ],
    );
  }
}

class _AmountBar extends StatelessWidget {
  const _AmountBar({
    required this.label,
    required this.amount,
    required this.highest,
    required this.color,
  });

  final String label;
  final double amount;
  final double highest;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final share = highest <= 0 ? 0.0 : (amount / highest).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.titleSmall)),
            Text(
              formatMoney(amount, decimals: 0),
              style: AppTextStyles.figure.copyWith(fontSize: 15),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 14,
            child: ColoredBox(
              color: AppColors.background,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: share,
                child: ColoredBox(color: color),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Quatre comptes de l'exploitation.
class _Figures extends StatelessWidget {
  const _Figures({required this.kpis});

  final DashboardKpis kpis;

  @override
  Widget build(BuildContext context) {
    final isLate = kpis.overdueOperations > 0;
    return AgriFigures([
      AgriFigure(
        label: 'Parcelles',
        value: '${kpis.parcelsTotal}',
        note: 'dont ${kpis.activeParcels} en culture',
      ),
      AgriFigure(
        label: 'Cultures',
        value: '${kpis.activeCultures}',
        note: 'en cours',
      ),
      AgriFigure(
        label: 'À faire cette semaine',
        value: '${kpis.operationsThisWeek}',
        note: isLate
            ? 'et ${kpis.overdueOperations} en retard'
            : 'dont ${kpis.operationsToday} aujourd’hui',
        noteColor: isLate ? AppColors.error : null,
      ),
      AgriFigure(
        label: 'Opérations réalisées',
        value: '${kpis.realizedOperationsThisMonth}',
        note: 'ce mois-ci',
      ),
    ]);
  }
}

class _DashboardSection extends StatelessWidget {
  const _DashboardSection({
    required this.title,
    required this.rows,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final List<Widget> rows;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriSectionHeader(
          title: title,
          actionLabel: actionLabel,
          onActionTap: onAction,
        ),
        AgriPanel(children: rows),
      ],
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
              const SizedBox(width: 24),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 28), second],
        );
      },
    );
  }
}

List<Widget> _operationRows(List<DashboardOperation> operations) {
  if (operations.isEmpty) {
    return const [
      _EmptyRow(
        title: 'Rien à faire aujourd’hui',
        message: 'Les prochaines tâches apparaîtront ici après planification.',
      ),
    ];
  }
  return [for (final operation in operations.take(5)) _OperationRow(operation)];
}

List<Widget> _alertRows(List<DashboardAlert> alerts) {
  if (alerts.isEmpty) {
    return const [
      _EmptyRow(
        title: 'Aucune alerte',
        message: 'Les retards et les stocks bas seront signalés ici.',
      ),
    ];
  }
  return [
    for (final alert in alerts.take(6))
      _NoticeRow(
        message: alert.message.replaceAll(' — ', ', '),
        severity: alert.severity,
      ),
  ];
}

List<Widget> _parcelRows(DashboardParcels parcels, VoidCallback onAddParcel) {
  if (parcels.total == 0) {
    return [
      _EmptyRow(
        title: 'Aucune parcelle enregistrée',
        message: 'Dessinez votre première parcelle sur la carte.',
        actionLabel: 'Ajouter une parcelle',
        onAction: onAddParcel,
      ),
    ];
  }
  return [
    for (final parcel in parcels.items)
      _Row(
        leading: ParcelThumbnail(parcelName: parcel.name, size: 40),
        title: parcel.name,
        subtitle: [
          parcel.status == 'Active'
              ? '${parcel.culture}, ${formatHectares(parcel.areaHa)}'
              : '${formatHectares(parcel.areaHa)}, ${parcel.status.toLowerCase()}',
          if (parcel.lastOperation != null)
            'Dernière opération : ${parcel.lastOperation}',
          if (parcel.nextOperation != null)
            'Prochaine : ${parcel.nextOperation}',
        ].join('\n'),
      ),
  ];
}

List<Widget> _stockRows(DashboardStocks stocks) {
  if (stocks.articles == 0) {
    return const [
      _EmptyRow(
        title: 'Aucun stock enregistré',
        message: 'Les intrants et carburants apparaîtront ici après achat.',
      ),
    ];
  }
  return [
    _MetricLine(label: 'Articles en stock', value: '${stocks.articles}'),
    _MetricLine(label: 'Stocks bas', value: '${stocks.lowStock}'),
    _MetricLine(label: 'Ruptures', value: '${stocks.outOfStock}'),
    _MetricLine(
      label: 'Carburant disponible',
      value: '${formatNumber(stocks.fuelAvailable, decimals: 1)} L',
    ),
    for (final item in stocks.criticalItems.take(4))
      _NoticeRow(
        message: item.status == 'RUPTURE'
            ? '${withAccents(item.name)} : rupture de stock'
            : '${withAccents(item.name)} : il reste ${formatNumber(item.quantity)} ${item.unit}',
        severity: item.status == 'RUPTURE' ? 'danger' : 'warning',
      ),
  ];
}

List<Widget> _saleRows(DashboardSales sales) {
  if (sales.recent.isEmpty) {
    return const [
      _EmptyRow(
        title: 'Aucune vente enregistrée',
        message: 'Vos dernières ventes apparaîtront ici.',
      ),
    ];
  }
  return [
    _MetricLine(
      label: 'Total du mois',
      value: formatMoney(sales.monthTotal, decimals: 0),
    ),
    for (final sale in sales.recent.take(4))
      _Row(
        leading: ParcelThumbnail(parcelName: sale.parcel, size: 40),
        title: sale.product,
        subtitle:
            '${formatNumber(sale.quantity)} ${sale.unit}, ${formatDateTimeFr(sale.saleDate)}\n${sale.parcel}',
        value: formatMoney(sale.amount, decimals: 0),
      ),
  ];
}

List<Widget> _weatherRows(DashboardWeather? weather) {
  if (weather == null) {
    return const [
      _EmptyRow(
        title: 'Météo indisponible',
        message:
            'Renseignez la localisation de l’exploitation pour importer la météo.',
      ),
    ];
  }
  final rain = weather.rain ?? 0;
  String measure(num? value, String unit, {int decimals = 0}) =>
      value == null ? '--' : '${formatNumber(value, decimals: decimals)} $unit';
  return [
    _MetricLine(
      label: 'Température',
      value: measure(weather.temperature, '°C', decimals: 1),
    ),
    _MetricLine(label: 'Humidité', value: measure(weather.humidity, '%')),
    _MetricLine(
      label: 'Pluie prévue ou observée',
      value: rain <= 0 ? 'Aucune' : measure(rain, 'mm', decimals: 1),
    ),
    _MetricLine(label: 'Vent', value: measure(weather.wind, 'km/h')),
    _NoticeRow(
      message: rain <= 0
          ? 'Pas de pluie : vérifiez le besoin d’irrigation.'
          : 'Pluie détectée : adaptez l’irrigation et les traitements.',
      severity: 'info',
    ),
  ];
}

List<Widget> _resourceRows(
  DashboardEquipment equipment,
  DashboardWorkforce workforce, {
  required VoidCallback onEquipment,
  required VoidCallback onWorkforce,
}) {
  return [
    _MetricLine(
      label: 'Équipements en service',
      value: '${equipment.active} sur ${equipment.total}',
    ),
    _MetricLine(
      label: 'Équipements en panne',
      value: '${equipment.down}',
      valueColor: equipment.down > 0 ? AppColors.error : AppColors.text,
    ),
    _MetricLine(
      label: 'Personnes en activité',
      value: '${workforce.active} sur ${workforce.total}',
    ),
    _MetricLine(label: 'Permanents', value: '${workforce.permanent}'),
    Padding(
      padding: const EdgeInsets.all(16),
      child: Builder(
        builder: (context) => AppSpacing.isPhone(context)
            ? _ActionGrid([
                _SmallAction(label: 'Équipements', onTap: onEquipment),
                _SmallAction(label: 'Opérations', onTap: onWorkforce),
              ])
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SmallAction(
                    label: 'Voir les équipements',
                    onTap: onEquipment,
                  ),
                  _SmallAction(
                    label: 'Voir les opérations',
                    onTap: onWorkforce,
                  ),
                ],
              ),
      ),
    ),
  ];
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({
    required this.onAddParcel,
    required this.onPlanOperation,
    required this.onRecordOperation,
    required this.onAddSale,
    required this.onAddStock,
  });

  final VoidCallback onAddParcel;
  final VoidCallback onPlanOperation;
  final VoidCallback onRecordOperation;
  final VoidCallback onAddSale;
  final VoidCallback onAddStock;

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('Planifier une opération', onPlanOperation),
      ('Enregistrer une opération', onRecordOperation),
      ('Enregistrer une vente', onAddSale),
      ('Gérer les stocks', onAddStock),
      ('Ajouter une parcelle', onAddParcel),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AgriSectionHeader(title: 'Raccourcis'),
        if (AppSpacing.isPhone(context))
          AgriPanel(
            children: [
              for (final (label, onTap) in actions)
                AgriListRow(title: label, onTap: onTap),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, onTap) in actions)
                _SmallAction(label: label, onTap: onTap),
            ],
          ),
      ],
    );
  }
}

/// Opération prévue. Sur téléphone, la même ligne que dans la planification.
class _OperationRow extends StatelessWidget {
  const _OperationRow(this.operation);

  final DashboardOperation operation;

  @override
  Widget build(BuildContext context) {
    final date = operation.plannedDate;
    final leading = ParcelThumbnail(parcelName: operation.parcel, size: 40);
    final status = TaskStatus.of(date);
    if (AppSpacing.isPhone(context)) {
      return AgriTaskRow(
        leading: leading,
        title: operation.name,
        place: operation.parcel,
        when: date == null ? 'Sans date' : taskDate(date),
        status: status,
      );
    }
    return _Row(
      leading: leading,
      title: operation.name,
      subtitle: '${operation.parcel}, ${formatDateTimeFr(date)}',
      trailing: TaskStatusBadge(status),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.value,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String subtitle;

  /// Montant de la ligne, à droite.
  final String? value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final phone = AppSpacing.isPhone(context);
    final value = this.value;
    final trailing =
        this.trailing ??
        (value == null || phone
            ? null
            : Text(value, style: AppTextStyles.figure.copyWith(fontSize: 15)));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AgriTitleValue(title, value: phone ? value : null),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    );
  }
}

/// Fait à retenir sur téléphone : l'intitulé, puis la réponse en dessous.
class _FactLine extends StatelessWidget {
  const _FactLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.bodySmall),
          Text(value, style: AppTextStyles.titleSmall),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.bodyMedium)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.titleSmall.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.message, required this.severity});

  final String message;
  final String severity;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (severity) {
      'danger' => (Icons.error_outline, AppColors.error),
      'warning' => (Icons.warning_amber_rounded, AppColors.warning),
      _ => (Icons.info_outline, AppColors.info),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.primaryDark,
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      child: Text(label),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.titleMedium),
          const SizedBox(height: 4),
          Text(message, style: AppTextStyles.bodySmall),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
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
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriSkeleton(height: 210),
        SizedBox(height: 16),
        AgriSkeleton(height: 96),
        SizedBox(height: 28),
        AgriListSkeleton(),
      ],
    );
  }
}
