import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/profile_icon_button.dart';

class MarginYearHistoryScreen extends StatefulWidget {
  const MarginYearHistoryScreen({
    super.key,
    required this.user,
    required this.parcel,
  });

  final AppUser user;
  final FarmParcel parcel;

  @override
  State<MarginYearHistoryScreen> createState() =>
      _MarginYearHistoryScreenState();
}

class _MarginYearHistoryScreenState extends State<MarginYearHistoryScreen> {
  final _api = EconomicMarginApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  List<EconomicMarginYearHistory> _rows = const [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final parcelId = widget.parcel.backendId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error =
            'Cette parcelle doit etre enregistree pour afficher son historique.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.parcelHistory(parcelId: parcelId);
      if (!mounted) return;
      setState(() {
        _rows = rows;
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
        _error = 'Chargement de l historique economique impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Historique marge',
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
                onRefresh: _loadHistory,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _ParcelHeader(parcel: widget.parcel),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _MessageCard(message: _error!)
                    else if (_rows.isEmpty)
                      const EmptyState(
                        icon: Icons.timeline_rounded,
                        title: 'Aucun historique',
                        subtitle:
                            'Aucune donnee economique disponible par annee pour cette parcelle.',
                      )
                    else ...[
                      _HistoryChart(rows: _rows),
                      const SizedBox(height: 12),
                      _HistoryTable(rows: _rows),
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

class _ParcelHeader extends StatelessWidget {
  const _ParcelHeader({required this.parcel});

  final FarmParcel parcel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.timeline_rounded,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Evolution economique',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  parcel.name,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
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

class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.rows});

  final List<EconomicMarginYearHistory> rows;

  @override
  Widget build(BuildContext context) {
    final maxValue = rows.fold<double>(
      1,
      (max, row) => math.max(max, math.max(row.revenue, row.charges)),
    );
    final maxY = maxValue * 1.2;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recettes et charges par annee',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 260,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                barGroups: [
                  for (var index = 0; index < rows.length; index++)
                    BarChartGroupData(
                      x: index,
                      barsSpace: 7,
                      barRods: [
                        BarChartRodData(
                          toY: rows[index].revenue,
                          width: 14,
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: rows[index].charges,
                          width: 14,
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
                            color: AppColors.muted,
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
                        final index = value.toInt();
                        if (index < 0 || index >= rows.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${rows[index].year}',
                            style: const TextStyle(
                              color: AppColors.muted,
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
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primaryDark,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final row = rows[group.x];
                      final isRevenue = rodIndex == 0;
                      return BarTooltipItem(
                        '${row.year} - ${isRevenue ? 'Recettes' : 'Charges'}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                        children: [
                          TextSpan(
                            text: formatCurrencyMad(
                              isRevenue ? row.revenue : row.charges,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text: '\nMarge : ${formatCurrencyMad(row.margin)}',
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
          const SizedBox(height: 10),
          const Row(
            children: [
              _LegendDot(color: AppColors.primary, label: 'Recettes'),
              SizedBox(width: 14),
              _LegendDot(color: AppColors.info, label: 'Charges'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _HistoryTable extends StatelessWidget {
  const _HistoryTable({required this.rows});

  final List<EconomicMarginYearHistory> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tableau annuel',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 42,
              dataRowMaxHeight: 56,
              columns: const [
                DataColumn(label: Text('Annee')),
                DataColumn(label: Text('Recettes')),
                DataColumn(label: Text('Charges')),
                DataColumn(label: Text('Marge')),
                DataColumn(label: Text('Statut')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      DataCell(Text('${row.year}')),
                      DataCell(
                        Text(formatCurrencyMad(row.revenue, decimals: 0)),
                      ),
                      DataCell(
                        Text(formatCurrencyMad(row.charges, decimals: 0)),
                      ),
                      DataCell(
                        Text(
                          formatCurrencyMad(row.margin, decimals: 0),
                          style: TextStyle(
                            color: row.margin >= 0
                                ? AppColors.primaryDark
                                : AppColors.error,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      DataCell(_StatusPill(status: row.status)),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Les resultats de la campagne en cours sont provisoires et peuvent evoluer.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final isFinal = status.toUpperCase() == 'FINAL';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: isFinal ? AppColors.primaryLight : const Color(0xFFFFF5D8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isFinal ? 'Final' : 'Provisoire',
        style: TextStyle(
          color: isFinal ? AppColors.primaryDark : AppColors.warning,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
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
        offset: const Offset(0, 6),
      ),
    ],
  );
}
