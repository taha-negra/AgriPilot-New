import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/profile_icon_button.dart';
import 'margin_details_screen.dart';

enum _ComparisonView { table, chart }

class ParcelComparisonScreen extends StatefulWidget {
  const ParcelComparisonScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.availableParcels,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final List<FarmParcel> availableParcels;

  @override
  State<ParcelComparisonScreen> createState() => _ParcelComparisonScreenState();
}

class _ParcelComparisonScreenState extends State<ParcelComparisonScreen> {
  final _api = EconomicMarginApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  List<EconomicParcelMargin> _rows = const [];
  int _selectedYear = DateTime.now().year;
  bool _campaignClosed = false;
  String _cultureFilter = 'all';
  String _statusFilter = 'all';
  _ComparisonView _view = _ComparisonView.chart;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadComparison();
  }

  Future<void> _loadComparison() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.parcelComparison(
        exploitationId: widget.exploitation.id,
        year: _selectedYear,
        campaignClosed: _campaignClosed,
      );
      if (!mounted) return;
      setState(() {
        _rows = rows;
        if (!_availableCultures(rows).contains(_cultureFilter)) {
          _cultureFilter = 'all';
        }
        _isLoading = false;
      });
    } on EconomicMarginApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la comparaison impossible.';
        _isLoading = false;
      });
    }
  }

  List<EconomicParcelMargin> get _filteredRows {
    return _rows.where((row) {
      final cultureOk =
          _cultureFilter == 'all' || (row.culture ?? '') == _cultureFilter;
      final status = _normalizedCampaignStatus(row.campaignStatus);
      final statusOk = _statusFilter == 'all' || status == _statusFilter;
      return cultureOk && statusOk;
    }).toList();
  }

  List<int> get _yearOptions {
    final current = DateTime.now().year;
    final years = <int>{for (var i = current - 4; i <= current + 1; i++) i};
    years.add(_selectedYear);
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  List<String> get _cultures => _availableCultures(_rows);

  void _showQuickDetails(EconomicParcelMargin margin) {
    final parcel = _parcelForMargin(margin);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _QuickDetailSheet(
          margin: margin,
          onOpenDetails: parcel == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MarginDetailsScreen(
                        user: _currentUser,
                        parcel: parcel,
                        year: _selectedYear,
                      ),
                    ),
                  );
                },
        );
      },
    );
  }

  FarmParcel? _parcelForMargin(EconomicParcelMargin margin) {
    for (final parcel in widget.availableParcels) {
      if (parcel.backendId == margin.parcelId) return parcel;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filteredRows;
    final hasEconomicData = rows.any(_hasEconomicData);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Comparaison',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _loadComparison,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _HeaderCard(
                      exploitationName: widget.exploitation.name,
                      year: _selectedYear,
                      comparedCount: rows.length,
                      globalStatus: _globalStatus(rows),
                      campaignClosed: _campaignClosed,
                    ),
                    const SizedBox(height: 12),
                    _FilterCard(
                      year: _selectedYear,
                      yearOptions: _yearOptions,
                      cultures: _cultures,
                      selectedCulture: _cultureFilter,
                      selectedStatus: _statusFilter,
                      campaignClosed: _campaignClosed,
                      onYearChanged: (year) {
                        setState(() => _selectedYear = year);
                        _loadComparison();
                      },
                      onCultureChanged: (culture) =>
                          setState(() => _cultureFilter = culture),
                      onStatusChanged: (status) =>
                          setState(() => _statusFilter = status),
                      onCampaignClosedChanged: (value) {
                        setState(() => _campaignClosed = value);
                        _loadComparison();
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_isLoading)
                      const _LoadingCard()
                    else if (_error != null)
                      EmptyState(
                        icon: Icons.error_outline,
                        title: 'Comparaison indisponible',
                        subtitle: _error,
                        actionLabel: 'Réessayer',
                        onAction: _loadComparison,
                      )
                    else if (rows.isEmpty)
                      const EmptyState(
                        icon: Icons.compare_arrows_rounded,
                        title: 'Aucune parcelle a comparer',
                        subtitle:
                            'Aucune donnée ne correspond aux filtres choisis.',
                      )
                    else if (!hasEconomicData)
                      const EmptyState(
                        icon: Icons.insights_rounded,
                        title:
                            'Aucune donnée économique disponible pour comparer les parcelles.',
                        subtitle:
                            'Enregistrez des ventes ou des coûts réels pour lancer la comparaison.',
                      )
                    else ...[
                      _EconomicMessages(rows: rows),
                      const SizedBox(height: 12),
                      _InsightsCard(rows: rows),
                      const SizedBox(height: 12),
                      _ViewSwitch(
                        selected: _view,
                        onChanged: (view) => setState(() => _view = view),
                      ),
                      const SizedBox(height: 12),
                      if (_view == _ComparisonView.chart)
                        _ComparisonChart(
                          rows: rows,
                          onSelected: _showQuickDetails,
                        )
                      else
                        _ComparisonTable(
                          rows: rows,
                          onSelected: _showQuickDetails,
                        ),
                    ],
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

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.exploitationName,
    required this.year,
    required this.comparedCount,
    required this.globalStatus,
    required this.campaignClosed,
  });

  final String exploitationName;
  final int year;
  final int comparedCount;
  final String globalStatus;
  final bool campaignClosed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.compare_arrows_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Comparaison des parcelles',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      exploitationName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricPill(
                label: 'Période',
                value: 'Annee $year',
                icon: Icons.calendar_month_outlined,
              ),
              _MetricPill(
                label: 'Parcelles',
                value: '$comparedCount',
                icon: Icons.grid_view_rounded,
              ),
              _MetricPill(
                label: 'Statut',
                value: globalStatus,
                icon: campaignClosed
                    ? Icons.verified_outlined
                    : Icons.hourglass_top_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.primaryDark, size: 18),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.year,
    required this.yearOptions,
    required this.cultures,
    required this.selectedCulture,
    required this.selectedStatus,
    required this.campaignClosed,
    required this.onYearChanged,
    required this.onCultureChanged,
    required this.onStatusChanged,
    required this.onCampaignClosedChanged,
  });

  final int year;
  final List<int> yearOptions;
  final List<String> cultures;
  final String selectedCulture;
  final String selectedStatus;
  final bool campaignClosed;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<String> onCultureChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<bool> onCampaignClosedChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filtres',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _DropdownChip<int>(
                label: 'Annee',
                value: year,
                items: yearOptions,
                textFor: (item) => '$item',
                onChanged: onYearChanged,
              ),
              _DropdownChip<String>(
                label: 'Culture',
                value: selectedCulture,
                items: ['all', ...cultures],
                textFor: (item) => item == 'all' ? 'Toutes' : item,
                onChanged: onCultureChanged,
              ),
              _DropdownChip<String>(
                label: 'Statut',
                value: selectedStatus,
                items: const ['all', 'PROVISOIRE', 'FINALE'],
                textFor: (item) => item == 'all' ? 'Tous' : _statusLabel(item),
                onChanged: onStatusChanged,
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Campagne clôturée',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w900,
              ),
            ),
            value: campaignClosed,
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.25),
            onChanged: onCampaignClosedChanged,
          ),
        ],
      ),
    );
  }
}

class _DropdownChip<T> extends StatelessWidget {
  const _DropdownChip({
    required this.label,
    required this.value,
    required this.items,
    required this.textFor,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T item) textFor;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 128, maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF6FBF8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              isDense: true,
              icon: const Icon(Icons.expand_more, size: 18),
              items: items
                  .map(
                    (item) => DropdownMenuItem<T>(
                      value: item,
                      child: Text(
                        textFor(item),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (item) {
                if (item != null) onChanged(item);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EconomicMessages extends StatelessWidget {
  const _EconomicMessages({required this.rows});

  final List<EconomicParcelMargin> rows;

  @override
  Widget build(BuildContext context) {
    final messages = <String>[];
    if (rows.every((row) => row.revenue <= 0)) {
      messages.add('Aucune vente enregistrée.');
    }
    if (rows.every((row) => row.directCosts <= 0)) {
      messages.add('Aucun coût enregistré.');
    }
    if (rows.any((row) => row.surface == null || row.surface! <= 0)) {
      messages.add(
        'La marge par hectare ne peut pas être calculée pour les parcelles sans surface.',
      );
    }
    if (rows.any(
      (row) => _normalizedCampaignStatus(row.campaignStatus) == 'PROVISOIRE',
    )) {
      messages.add('Les résultats sont provisoires et peuvent évoluer.');
    }
    if (messages.isEmpty) return const SizedBox.shrink();

    return Column(
      children: messages
          .map(
            (message) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _InfoBanner(message: message),
            ),
          )
          .toList(),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warningLight.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.warning,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.text,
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

class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.rows});

  final List<EconomicParcelMargin> rows;

  @override
  Widget build(BuildContext context) {
    final bestProfit = _bestBy(rows, _rankingMargin);
    final costliest = _bestBy(rows, _totalCharges);
    final bestPerHa = _bestBy(
      rows.where((row) => _marginPerHa(row) != null).toList(),
      (row) => _marginPerHa(row) ?? 0,
    );
    final negativeCount = rows.where((row) => _rankingMargin(row) < 0).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Synthèse automatique',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _InsightTile(
                icon: Icons.emoji_events_outlined,
                title: 'Plus rentable',
                value: bestProfit == null
                    ? '--'
                    : '${bestProfit.parcelName} - ${formatCurrencyMad(_rankingMargin(bestProfit), decimals: 0)}',
                color: AppColors.primary,
              ),
              _InsightTile(
                icon: Icons.payments_outlined,
                title: 'Plus coûteuse',
                value: costliest == null
                    ? '--'
                    : '${costliest.parcelName} - ${formatCurrencyMad(_totalCharges(costliest), decimals: 0)}',
                color: AppColors.warning,
              ),
              _InsightTile(
                icon: Icons.speed_outlined,
                title: 'Meilleure marge/ha',
                value: bestPerHa == null
                    ? '--'
                    : '${bestPerHa.parcelName} - ${formatCurrencyMad(_marginPerHa(bestPerHa), decimals: 0)}/ha',
                color: AppColors.info,
              ),
              _InsightTile(
                icon: Icons.trending_down_rounded,
                title: 'Marges negatives',
                value: '$negativeCount parcelle(s)',
                color: negativeCount > 0 ? AppColors.error : AppColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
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
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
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

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.selected, required this.onChanged});

  final _ComparisonView selected;
  final ValueChanged<_ComparisonView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SwitchButton(
              label: 'Tableau',
              icon: Icons.table_chart_outlined,
              selected: selected == _ComparisonView.table,
              onTap: () => onChanged(_ComparisonView.table),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _SwitchButton(
              label: 'Graphique',
              icon: Icons.bar_chart_rounded,
              selected: selected == _ComparisonView.chart,
              onTap: () => onChanged(_ComparisonView.chart),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchButton extends StatelessWidget {
  const _SwitchButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 42,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : AppColors.primaryDark,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.primaryDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonChart extends StatelessWidget {
  const _ComparisonChart({required this.rows, required this.onSelected});

  final List<EconomicParcelMargin> rows;
  final ValueChanged<EconomicParcelMargin> onSelected;

  @override
  Widget build(BuildContext context) {
    final maxValue = rows.fold<double>(1, (max, row) {
      return math.max(max, math.max(row.revenue, _totalCharges(row)));
    });
    final maxY = (maxValue * 1.18).clamp(1, double.infinity).toDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Graphique comparatif',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          _LegendRow(
            items: const [
              _LegendItem('Recettes', AppColors.primary),
              _LegendItem('Charges', AppColors.warning),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final chartWidth = math.max(
                constraints.maxWidth,
                rows.length * 124.0,
              );
              final labelWidth = math.min(
                118.0,
                math.max(84.0, (chartWidth / rows.length) - 12),
              );

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: chartWidth,
                  height: 320,
                  child: BarChart(
                    BarChartData(
                      minY: 0,
                      maxY: maxY,
                      alignment: BarChartAlignment.spaceAround,
                      groupsSpace: 18,
                      barGroups: [
                        for (var index = 0; index < rows.length; index++)
                          BarChartGroupData(
                            x: index,
                            barsSpace: 5,
                            barRods: [
                              BarChartRodData(
                                toY: rows[index].revenue,
                                width: 13,
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              BarChartRodData(
                                toY: _totalCharges(rows[index]),
                                width: 13,
                                color: AppColors.warning,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                      ],
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          strokeWidth: 1,
                          dashArray: const [4, 4],
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 46,
                            getTitlesWidget: (value, meta) {
                              if (value <= 0 || value >= maxY) {
                                return const SizedBox.shrink();
                              }
                              return Text(
                                '${formatNumber(value / 1000, decimals: 0)}k',
                                style: const TextStyle(
                                  color: AppColors.info,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              );
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 70,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index < 0 || index >= rows.length) {
                                return const SizedBox.shrink();
                              }
                              return SizedBox(
                                width: labelWidth,
                                child: Text(
                                  _shortLabel(rows[index].parcelName),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchCallback: (event, response) {
                          if (event is! FlTapUpEvent) return;
                          final index = response?.spot?.touchedBarGroupIndex;
                          if (index == null ||
                              index < 0 ||
                              index >= rows.length) {
                            return;
                          }
                          onSelected(rows[index]);
                        },
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => AppColors.primaryDark,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final row = rows[group.x];
                            final label = rodIndex == 0
                                ? 'Recettes'
                                : 'Charges';
                            final value = rodIndex == 0
                                ? row.revenue
                                : _totalCharges(row);
                            return BarTooltipItem(
                              '${row.parcelName}\n',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                              children: [
                                TextSpan(
                                  text: '$label: ${formatCurrencyMad(value)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          for (final row in rows) ...[
            _MiniMarginRow(margin: row, onTap: () => onSelected(row)),
            if (row != rows.last)
              const Divider(height: 16, color: Color(0xFFE8EDE9)),
          ],
        ],
      ),
    );
  }
}

class _LegendItem {
  const _LegendItem(this.label, this.color);

  final String label;
  final Color color;
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.items});

  final List<_LegendItem> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: items
          .map(
            (item) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: item.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  item.label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }
}

class _MiniMarginRow extends StatelessWidget {
  const _MiniMarginRow({required this.margin, required this.onTap});

  final EconomicParcelMargin margin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = _rankingMargin(margin);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                margin.parcelName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              formatCurrencyMad(value, decimals: 0),
              style: TextStyle(
                color: value >= 0 ? AppColors.primaryDark : AppColors.error,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({required this.rows, required this.onSelected});

  final List<EconomicParcelMargin> rows;
  final ValueChanged<EconomicParcelMargin> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: math.max(constraints.maxWidth, 1020),
              ),
              child: DataTable(
                showCheckboxColumn: false,
                columnSpacing: 18,
                headingTextStyle: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
                dataTextStyle: const TextStyle(
                  color: AppColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                columns: const [
                  DataColumn(label: Text('Parcelle')),
                  DataColumn(label: Text('Culture')),
                  DataColumn(label: Text('Surface')),
                  DataColumn(label: Text('Recettes')),
                  DataColumn(label: Text('Charges')),
                  DataColumn(label: Text('Marge brute')),
                  DataColumn(label: Text('Marge complète')),
                  DataColumn(label: Text('Marge/ha')),
                  DataColumn(label: Text('Statut')),
                ],
                rows: rows
                    .map(
                      (row) => DataRow(
                        onSelectChanged: (_) => onSelected(row),
                        cells: [
                          DataCell(_tableText(row.parcelName, width: 180)),
                          DataCell(_tableText(row.culture ?? '--', width: 130)),
                          DataCell(Text(formatHectares(row.surface))),
                          DataCell(
                            Text(formatCurrencyMad(row.revenue, decimals: 0)),
                          ),
                          DataCell(
                            Text(
                              formatCurrencyMad(
                                _totalCharges(row),
                                decimals: 0,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              formatCurrencyMad(row.grossMargin, decimals: 0),
                            ),
                          ),
                          DataCell(
                            Text(
                              row.completeMargin == null
                                  ? 'Non disponible'
                                  : formatCurrencyMad(
                                      row.completeMargin,
                                      decimals: 0,
                                    ),
                            ),
                          ),
                          DataCell(
                            Text(
                              _marginPerHa(row) == null
                                  ? '--'
                                  : '${formatCurrencyMad(_marginPerHa(row), decimals: 0)}/ha',
                            ),
                          ),
                          DataCell(Text(_statusLabel(row.campaignStatus))),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _tableText(String text, {required double width}) {
  return SizedBox(
    width: width,
    child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
  );
}

class _QuickDetailSheet extends StatelessWidget {
  const _QuickDetailSheet({required this.margin, required this.onOpenDetails});

  final EconomicParcelMargin margin;
  final VoidCallback? onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final ranking = _rankingMargin(margin);
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE9E3),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    margin.parcelName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _StatusBadge(status: margin.campaignStatus),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              margin.culture ?? 'Culture non renseignee',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _DetailGrid(
              rows: [
                _DetailMetric('Recettes', formatCurrencyMad(margin.revenue)),
                _DetailMetric(
                  'Charges',
                  formatCurrencyMad(_totalCharges(margin)),
                ),
                _DetailMetric(
                  'Marge brute',
                  formatCurrencyMad(margin.grossMargin),
                ),
                _DetailMetric(
                  'Marge complète',
                  margin.completeMargin == null
                      ? 'Non disponible'
                      : formatCurrencyMad(margin.completeMargin),
                ),
                _DetailMetric(
                  'Marge/ha',
                  _marginPerHa(margin) == null
                      ? '--'
                      : '${formatCurrencyMad(_marginPerHa(margin))}/ha',
                ),
                _DetailMetric('Marge retenue', formatCurrencyMad(ranking)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Fermer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenDetails,
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: const Text('Voir détails'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailMetric {
  const _DetailMetric(this.label, this.value);

  final String label;
  final String value;
}

class _DetailGrid extends StatelessWidget {
  const _DetailGrid({required this.rows});

  final List<_DetailMetric> rows;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth < 420
            ? constraints.maxWidth
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: rows
              .map(
                (row) => SizedBox(
                  width: itemWidth,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6FBF8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFDDE9E3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.label,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          row.value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = _normalizedCampaignStatus(status);
    final color = normalized == 'FINALE'
        ? AppColors.primary
        : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: _cardDecoration(),
      child: const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFDDE9E3)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

List<String> _availableCultures(List<EconomicParcelMargin> rows) {
  final values = rows
      .map((row) => row.culture?.trim() ?? '')
      .where((culture) => culture.isNotEmpty)
      .toSet()
      .toList();
  values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return values;
}

bool _hasEconomicData(EconomicParcelMargin row) {
  return row.revenue.abs() > 0 ||
      row.directCosts.abs() > 0 ||
      (row.fixedCosts ?? 0).abs() > 0;
}

double _totalCharges(EconomicParcelMargin row) {
  return row.directCosts + (row.fixedCosts ?? 0);
}

double _rankingMargin(EconomicParcelMargin row) {
  return row.completeMargin ?? row.grossMargin;
}

double? _marginPerHa(EconomicParcelMargin row) {
  return row.completeMarginPerHa ?? row.grossMarginPerHa;
}

EconomicParcelMargin? _bestBy(
  List<EconomicParcelMargin> rows,
  double Function(EconomicParcelMargin row) score,
) {
  if (rows.isEmpty) return null;
  EconomicParcelMargin? best;
  double bestScore = double.negativeInfinity;
  for (final row in rows) {
    final value = score(row);
    if (best == null || value > bestScore) {
      best = row;
      bestScore = value;
    }
  }
  return best;
}

String _globalStatus(List<EconomicParcelMargin> rows) {
  if (rows.isEmpty) return '--';
  final statuses = rows
      .map((row) => _normalizedCampaignStatus(row.campaignStatus))
      .toSet();
  if (statuses.length > 1) return 'Mixte';
  return _statusLabel(statuses.first);
}

String _normalizedCampaignStatus(String value) {
  final text = value.trim().toUpperCase();
  if (text == 'FINAL') return 'FINALE';
  if (text == 'FINALE') return 'FINALE';
  return 'PROVISOIRE';
}

String _statusLabel(String value) {
  final status = _normalizedCampaignStatus(value);
  if (status == 'FINALE') return 'Final';
  return 'Provisoire';
}

String _shortLabel(String value) {
  final text = value.trim();
  if (text.length <= 18) return text;
  return '${text.substring(0, 17)}...';
}
