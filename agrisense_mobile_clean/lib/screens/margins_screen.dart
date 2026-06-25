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
import 'margin_year_history_screen.dart';

enum _MarginView { table, chart }

class MarginsScreen extends StatefulWidget {
  const MarginsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcel,
    required this.availableParcels,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel parcel;
  final List<FarmParcel> availableParcels;

  @override
  State<MarginsScreen> createState() => _MarginsScreenState();
}

class _MarginsScreenState extends State<MarginsScreen> {
  final _api = EconomicMarginApi();

  late AppUser _currentUser;
  late FarmParcel _selectedParcel;
  bool _isLoading = true;
  String? _error;
  EconomicParcelMargin? _margin;
  List<EconomicParcelMargin> _margins = const [];
  int _selectedYear = DateTime.now().year;
  _MarginView _view = _MarginView.table;
  bool _allParcels = false;

  List<FarmParcel> get _availableParcels {
    final parcels = [...widget.availableParcels];
    if (!parcels.any((parcel) => _sameParcel(parcel, widget.parcel))) {
      parcels.insert(0, widget.parcel);
    }
    return parcels;
  }

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _selectedParcel = widget.parcel;
    _loadMargin();
  }

  Future<void> _loadMargin() async {
    final parcelId = _allParcels ? null : _selectedParcel.backendId;
    if (!_allParcels && parcelId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Cette parcelle doit etre enregistree pour calculer sa marge.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.marginsByParcel(
        exploitationId: widget.exploitation.id,
        parcelId: parcelId,
        year: _selectedYear,
      );
      if (!mounted) return;
      setState(() {
        _margins = rows;
        _margin = _allParcels
            ? _aggregateMargins(rows)
            : (rows.isEmpty ? null : rows.first);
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
        _error = 'Chargement des marges impossible.';
        _isLoading = false;
      });
    }
  }

  FarmParcel? _parcelForMargin(EconomicParcelMargin margin) {
    if (margin.parcelId <= 0) return null;
    for (final parcel in _availableParcels) {
      if (parcel.backendId == margin.parcelId) return parcel;
    }
    if (_selectedParcel.backendId == margin.parcelId) return _selectedParcel;
    return null;
  }

  void _openDetails(EconomicParcelMargin margin) {
    final parcel = _parcelForMargin(margin);
    if (parcel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parcelle introuvable pour ce detail.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MarginDetailsScreen(
          user: _currentUser,
          parcel: parcel,
          year: _selectedYear,
        ),
      ),
    );
  }

  void _openYearHistory(EconomicParcelMargin margin) {
    final parcel = _parcelForMargin(margin);
    if (parcel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Parcelle introuvable pour cet historique.'),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            MarginYearHistoryScreen(user: _currentUser, parcel: parcel),
      ),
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
              title: 'Marge',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadMargin,
                color: AppColors.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _MarginParcelSelector(
                      parcels: _availableParcels,
                      selectedParcel: _selectedParcel,
                      allParcels: _allParcels,
                      onParcelSelected: (parcel) {
                        setState(() {
                          _selectedParcel = parcel;
                          _allParcels = false;
                        });
                        _loadMargin();
                      },
                      onAllParcelsSelected: () {
                        setState(() => _allParcels = true);
                        _loadMargin();
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _YearSelector(
                            selectedYear: _selectedYear,
                            onChanged: (year) {
                              setState(() => _selectedYear = year);
                              _loadMargin();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _MessageCard(
                        icon: Icons.warning_amber_rounded,
                        title: 'Marges indisponibles',
                        message: _error!,
                      )
                    else if (_margin == null)
                      const EmptyState(
                        icon: Icons.trending_up_outlined,
                        title: 'Aucune donnee de marge',
                        subtitle:
                            'Enregistrez des coûts ou des ventes pour afficher une marge provisoire.',
                      )
                    else ...[
                      _ParcelTitle(margin: _margin!),
                      const SizedBox(height: 12),
                      _ViewSwitch(
                        selected: _view,
                        onChanged: (view) => setState(() => _view = view),
                      ),
                      const SizedBox(height: 14),
                      _StatusCard(margin: _margin!),
                      const SizedBox(height: 12),
                      if (!_allParcels) ...[
                        _MarginActionButtons(
                          onDetails: () => _openDetails(_margin!),
                          onHistory: () => _openYearHistory(_margin!),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_view == _MarginView.table)
                        _MarginTable(margin: _margin!)
                      else
                        _MarginChart(margin: _margin!),
                      if (_allParcels && _margins.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _AllParcelsComparison(
                          margins: _margins,
                          onDetails: _openDetails,
                          onHistory: _openYearHistory,
                        ),
                      ],
                      const SizedBox(height: 12),
                      _MarginRatiosCard(margin: _margin!),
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

class _ParcelTitle extends StatelessWidget {
  const _ParcelTitle({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Text(
            margin.parcelName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (margin.culture != null) margin.culture,
              if (margin.variety != null) margin.variety,
            ].join(' - '),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _YearSelector extends StatelessWidget {
  const _YearSelector({required this.selectedYear, required this.onChanged});

  final int selectedYear;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final years = List<int>.generate(
      5,
      (index) => DateTime.now().year - 2 + index,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: _cardDecoration(radius: 14),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: selectedYear,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.primary),
          items: [
            for (final year in years)
              DropdownMenuItem(value: year, child: Text('Campagne $year')),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ),
    );
  }
}

class _MarginParcelSelector extends StatelessWidget {
  const _MarginParcelSelector({
    required this.parcels,
    required this.selectedParcel,
    required this.allParcels,
    required this.onParcelSelected,
    required this.onAllParcelsSelected,
  });

  final List<FarmParcel> parcels;
  final FarmParcel selectedParcel;
  final bool allParcels;
  final ValueChanged<FarmParcel> onParcelSelected;
  final VoidCallback onAllParcelsSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Selection de l\'analyse',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final parcel in parcels) ...[
                  _SelectionChip(
                    icon: Icons.terrain_rounded,
                    label: parcel.name,
                    selected:
                        !allParcels && _sameParcel(parcel, selectedParcel),
                    onTap: () => onParcelSelected(parcel),
                  ),
                  const SizedBox(width: 8),
                ],
                _SelectionChip(
                  icon: Icons.grid_view_rounded,
                  label: 'Toutes les parcelles',
                  selected: allParcels,
                  onTap: onAllParcelsSelected,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionChip extends StatelessWidget {
  const _SelectionChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = selected ? AppColors.primary : AppColors.primaryLight;
    final foreground = selected ? Colors.white : AppColors.primaryDark;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.selected, required this.onChanged});

  final _MarginView selected;
  final ValueChanged<_MarginView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SwitchButton(
              label: 'Tableau',
              selected: selected == _MarginView.table,
              onTap: () => onChanged(_MarginView.table),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _SwitchButton(
              label: 'Graphique',
              selected: selected == _MarginView.chart,
              onTap: () => onChanged(_MarginView.chart),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarginActionButtons extends StatelessWidget {
  const _MarginActionButtons({
    required this.onDetails,
    required this.onHistory,
  });

  final VoidCallback onDetails;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onDetails,
            icon: const Icon(Icons.receipt_long_rounded, size: 18),
            label: const Text(
              'Détails',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryDark,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
              textStyle: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onHistory,
            icon: const Icon(Icons.timeline_rounded, size: 18),
            label: const Text(
              'Historique',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryDark,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
              textStyle: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwitchButton extends StatelessWidget {
  const _SwitchButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFE2F2EA),
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(margin.status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusLabel(margin.status),
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  margin.message,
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
        ],
      ),
    );
  }
}

class _MarginTable extends StatelessWidget {
  const _MarginTable({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    final breakdown = margin.costBreakdown;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          _StatementGroup(
            marker: '+',
            title: 'Produit',
            total: margin.revenue,
            rows: [
              _StatementLine('Ventes (${margin.salesCount})', margin.revenue),
            ],
          ),
          _StatementGroup(
            marker: '-',
            title: 'Charges variables',
            total: margin.directCosts,
            rows: [
              _StatementLine('Intrants', breakdown.intrants),
              _StatementLine('M.O. temporaires', breakdown.occasionalLabor),
              _StatementLine('Carburant', breakdown.fuel),
              _StatementLine('Equipements', breakdown.equipment),
              _StatementLine('Autres', breakdown.others),
            ],
          ),
          _StatementTotal(
            marker: '=',
            title: 'Marge brute',
            value: margin.grossMargin,
          ),
          _StatementGroup(
            marker: '-',
            title: 'Charges de vente',
            total: margin.chargesVente,
            rows: [
              _StatementLine(
                'Transport, emballage, commission...',
                margin.chargesVente,
              ),
            ],
          ),
          _StatementGroup(
            marker: '-',
            title: 'Charges fixes',
            total: margin.fixedCosts,
            unavailableLabel: 'Non disponible',
            rows: [_StatementLine('M.O. fixes imputees', margin.fixedCosts)],
          ),
          _StatementTotal(
            marker: '=',
            title: 'Marge nette',
            value: margin.completeMargin,
            unavailableLabel: 'Non disponible',
          ),
        ],
      ),
    );
  }
}

class _StatementLine {
  const _StatementLine(this.label, this.value);

  final String label;
  final double? value;
}

class _StatementGroup extends StatelessWidget {
  const _StatementGroup({
    required this.marker,
    required this.title,
    required this.total,
    required this.rows,
    this.unavailableLabel,
  });

  final String marker;
  final String title;
  final double? total;
  final List<_StatementLine> rows;
  final String? unavailableLabel;

  @override
  Widget build(BuildContext context) {
    final value = total == null
        ? unavailableLabel ?? '--'
        : formatCurrencyMad(total);
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          _StatementHeader(marker: marker, title: title, value: value),
          const SizedBox(height: 8),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(left: 22, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row.label,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    row.value == null
                        ? '--'
                        : formatCurrencyMad(row.value, decimals: 0),
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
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

class _StatementTotal extends StatelessWidget {
  const _StatementTotal({
    required this.marker,
    required this.title,
    required this.value,
    this.unavailableLabel,
  });

  final String marker;
  final String title;
  final double? value;
  final String? unavailableLabel;

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? unavailableLabel ?? '--'
        : formatCurrencyMad(value);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: _StatementHeader(
        marker: marker,
        title: title,
        value: text,
        strong: true,
        color: value == null
            ? AppColors.muted
            : (value! >= 0 ? AppColors.primaryDark : AppColors.error),
      ),
    );
  }
}

class _StatementHeader extends StatelessWidget {
  const _StatementHeader({
    required this.marker,
    required this.title,
    required this.value,
    this.strong = false,
    this.color = AppColors.text,
  });

  final String marker;
  final String title;
  final String value;
  final bool strong;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$marker $title',
          style: TextStyle(
            color: AppColors.text,
            fontSize: strong ? 15 : 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: color,
              fontSize: strong ? 15 : 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

class _MarginChart extends StatelessWidget {
  const _MarginChart({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    final fixed = margin.fixedCosts ?? 0;
    final charges = margin.directCosts + fixed;
    final maxY = math.max(1.0, math.max(margin.revenue, charges) * 1.2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 230,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [
                      BarChartRodData(
                        toY: margin.revenue,
                        width: 28,
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [
                      BarChartRodData(
                        toY: charges,
                        width: 28,
                        color: AppColors.info,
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
                      reservedSize: 44,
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
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() == 0) {
                          return const Text(
                            'Recettes',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          );
                        }
                        if (value.toInt() == 1) {
                          return const Text(
                            'Charges',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primaryDark,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final isRevenue = group.x == 0;
                      return BarTooltipItem(
                        '${isRevenue ? 'Recettes' : 'Charges'}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                        children: [
                          TextSpan(
                            text: formatCurrencyMad(
                              isRevenue ? margin.revenue : charges,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ChartMetric(
                  icon: Icons.call_received_rounded,
                  label: 'Recettes',
                  value: formatCurrencyMad(margin.revenue),
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChartMetric(
                  icon: Icons.call_made_rounded,
                  label: 'Charges',
                  value: formatCurrencyMad(charges),
                  color: AppColors.info,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartMetric extends StatelessWidget {
  const _ChartMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _AllParcelsComparison extends StatelessWidget {
  const _AllParcelsComparison({
    required this.margins,
    required this.onDetails,
    required this.onHistory,
  });

  final List<EconomicParcelMargin> margins;
  final ValueChanged<EconomicParcelMargin> onDetails;
  final ValueChanged<EconomicParcelMargin> onHistory;

  @override
  Widget build(BuildContext context) {
    final sorted = [...margins]
      ..sort(
        (a, b) => (b.completeMargin ?? b.grossMargin).compareTo(
          a.completeMargin ?? a.grossMargin,
        ),
      );
    final maxValue = sorted.fold<double>(1, (max, margin) {
      final charges = margin.directCosts + (margin.fixedCosts ?? 0);
      return math.max(max, math.max(margin.revenue, charges));
    });

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Comparaison des parcelles',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Recettes, charges et marge visibles ensemble pour toute la ferme.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          for (final margin in sorted) ...[
            _ParcelComparisonRow(
              margin: margin,
              maxValue: maxValue,
              onDetails: onDetails,
              onHistory: onHistory,
            ),
            if (margin != sorted.last)
              const Divider(height: 20, color: AppColors.surface),
          ],
        ],
      ),
    );
  }
}

class _ParcelComparisonRow extends StatelessWidget {
  const _ParcelComparisonRow({
    required this.margin,
    required this.maxValue,
    required this.onDetails,
    required this.onHistory,
  });

  final EconomicParcelMargin margin;
  final double maxValue;
  final ValueChanged<EconomicParcelMargin> onDetails;
  final ValueChanged<EconomicParcelMargin> onHistory;

  @override
  Widget build(BuildContext context) {
    final charges = margin.directCosts + (margin.fixedCosts ?? 0);
    final net = margin.completeMargin;
    final netValue = net ?? margin.grossMargin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    margin.parcelName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    margin.culture ?? 'Culture non renseignee',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              net == null ? 'Marge brute' : 'Marge nette',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _ComparisonBar(
          label: 'Recettes',
          value: margin.revenue,
          maxValue: maxValue,
          color: AppColors.primary,
        ),
        _ComparisonBar(
          label: 'Charges',
          value: charges,
          maxValue: maxValue,
          color: AppColors.info,
        ),
        _ComparisonBar(
          label: net == null ? 'Marge brute' : 'Marge nette',
          value: netValue,
          maxValue: maxValue,
          color: netValue >= 0 ? AppColors.primaryDark : AppColors.error,
        ),
        const SizedBox(height: 6),
        _MarginActionButtons(
          onDetails: () => onDetails(margin),
          onHistory: () => onHistory(margin),
        ),
      ],
    );
  }
}

class _ComparisonBar extends StatelessWidget {
  const _ComparisonBar({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
  });

  final String label;
  final double value;
  final double maxValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = maxValue <= 0
        ? 0.0
        : (value.abs() / maxValue).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: AppColors.surface,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(
              formatCurrencyMad(value, decimals: 0),
              textAlign: TextAlign.end,
              style: TextStyle(
                color: value < 0 ? AppColors.error : AppColors.text,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarginRatiosCard extends StatelessWidget {
  const _MarginRatiosCard({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Indicateurs',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          _MetricRow(
            label: 'Marge brute / ha',
            value: margin.grossMarginPerHa == null
                ? '--'
                : formatCurrencyMad(margin.grossMarginPerHa),
          ),
          _MetricRow(
            label: 'Marge nette / ha',
            value: margin.completeMarginPerHa == null
                ? '--'
                : formatCurrencyMad(margin.completeMarginPerHa),
          ),
          _MetricRow(
            label: 'Taux marge brute',
            value: margin.grossMarginRate == null
                ? '--'
                : '${formatNumber(margin.grossMarginRate, decimals: 1)} %',
          ),
          _MetricRow(
            label: 'Taux marge nette',
            value: margin.completeMarginRate == null
                ? '--'
                : '${formatNumber(margin.completeMarginRate, decimals: 1)} %',
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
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
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Icon(icon, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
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

BoxDecoration _cardDecoration({double radius = 16}) {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: AppColors.overlayDark,
        blurRadius: 12,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

Color _statusColor(String status) {
  switch (status) {
    case 'FINALE':
    case 'PROVISOIRE':
      return AppColors.primary;
    case 'SANS_RECETTE':
    case 'COUT_FIXE_NON_DISPONIBLE':
    case 'SURFACE_NON_DISPONIBLE':
      return AppColors.warning;
    case 'SANS_COUT':
      return AppColors.info;
    default:
      return AppColors.muted;
  }
}

String _statusLabel(String status) {
  switch (status) {
    case 'FINALE':
      return 'Marge finale';
    case 'PROVISOIRE':
      return 'Marge provisoire';
    case 'SANS_RECETTE':
      return 'Aucune vente enregistree';
    case 'SANS_COUT':
      return 'Aucun coût enregistre';
    case 'COUT_FIXE_NON_DISPONIBLE':
      return 'Coût fixe non disponible';
    case 'SURFACE_NON_DISPONIBLE':
      return 'Surface non disponible';
    default:
      return status;
  }
}

EconomicParcelMargin? _aggregateMargins(List<EconomicParcelMargin> rows) {
  if (rows.isEmpty) return null;
  final revenue = rows.fold<double>(0, (sum, row) => sum + row.revenue);
  final direct = rows.fold<double>(0, (sum, row) => sum + row.directCosts);
  final surface = rows.fold<double>(0, (sum, row) => sum + (row.surface ?? 0));
  final allFixedAvailable = rows.every((row) => row.fixedCosts != null);
  final fixed = allFixedAvailable
      ? rows.fold<double>(0, (sum, row) => sum + (row.fixedCosts ?? 0))
      : null;
  final gross = revenue - direct;
  final complete = fixed == null ? null : revenue - direct - fixed;
  final salesCount = rows.fold<int>(0, (sum, row) => sum + row.salesCount);
  final breakdown = EconomicMarginCostBreakdown(
    intrants: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.intrants,
    ),
    fuel: rows.fold<double>(0, (sum, row) => sum + row.costBreakdown.fuel),
    equipment: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.equipment,
    ),
    occasionalLabor: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.occasionalLabor,
    ),
    others: rows.fold<double>(0, (sum, row) => sum + row.costBreakdown.others),
  );

  return EconomicParcelMargin(
    parcelId: 0,
    parcelName: 'Toutes les parcelles',
    culture: 'Analyse globale',
    variety: '${rows.length} parcelle(s)',
    surface: surface > 0 ? surface : null,
    salesCount: salesCount,
    revenue: revenue,
    directCosts: direct,
    chargesVente: rows.fold<double>(0, (sum, row) => sum + row.chargesVente),
    fixedCosts: fixed,
    grossMargin: gross,
    completeMargin: complete,
    grossMarginPerHa: surface > 0 ? gross / surface : null,
    completeMarginPerHa: surface > 0 && complete != null
        ? complete / surface
        : null,
    grossMarginRate: revenue > 0 ? (gross / revenue) * 100 : null,
    completeMarginRate: revenue > 0 && complete != null
        ? (complete / revenue) * 100
        : null,
    status: fixed == null ? 'COUT_FIXE_NON_DISPONIBLE' : 'PROVISOIRE',
    campaignStatus: 'PROVISOIRE',
    message: fixed == null
        ? 'Analyse globale calculee, mais une partie des coûts fixes imputes reste indisponible.'
        : "Analyse globale de l'exploitation pour la campagne selectionnee.",
    costBreakdown: breakdown,
  );
}

bool _sameParcel(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.name == b.name;
}
