import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/operation_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/profile_icon_button.dart';

class CostDistributionScreen extends StatefulWidget {
  const CostDistributionScreen({
    super.key,
    required this.user,
    required this.operations,
    required this.parcel,
  });

  final AppUser user;
  final List<OperationCost> operations;
  final FarmParcel parcel;

  @override
  State<CostDistributionScreen> createState() => _CostDistributionScreenState();
}

class _OperationGroup {
  _OperationGroup({
    required this.name,
    required this.totalCost,
    required this.operations,
    required this.color,
  });

  final String name;
  final double totalCost;
  final List<OperationCost> operations;
  final Color color;

  double percentage(double totalProductionCost) {
    if (totalProductionCost <= 0) return 0;
    return (totalCost / totalProductionCost) * 100;
  }
}

class _ChargeData {
  _ChargeData({
    required this.intrants,
    required this.equipment,
    required this.fuel,
    required this.labor,
    required this.others,
  });

  final double intrants;
  final double equipment;
  final double fuel;
  final double labor;
  final double others;

  double get total => intrants + equipment + fuel + labor + others;

  double percentage(double value) {
    if (total <= 0) return 0;
    return (value / total) * 100;
  }
}

class _ChargeEntry {
  const _ChargeEntry({
    required this.label,
    required this.value,
    required this.color,
    required this.valueForOperation,
  });

  final String label;
  final double value;
  final Color color;
  final double Function(OperationCost operation) valueForOperation;
}

class _OperationCostEntry {
  const _OperationCostEntry({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  double percentage(double total) {
    if (total <= 0) return 0;
    return (value / total) * 100;
  }
}

class _CostDistributionScreenState extends State<CostDistributionScreen> {
  late AppUser _currentUser;
  late final List<_OperationGroup> _groups;
  late final _ChargeData _chargeData;
  late final double _totalCost;
  int _touchedPieIndex = -1;
  int _touchedStackIndex = -1;

  static const _palette = [
    Color(0xFF4B8F5A),
    Color(0xFF5B7EA4),
    Color(0xFFB07016),
    Color(0xFFD94A38),
    Color(0xFF8E6B30),
    Color(0xFF2E7D32),
    Color(0xFF1565C0),
    Color(0xFFD98A1B),
    Color(0xFF7B1FA2),
    Color(0xFF00695C),
  ];

  static const _chargeColors = {
    'Intrants': Color(0xFF64B5F6),
    'Équipement': Color(0xFF66BB6A),
    'Carburant': Color(0xFFE85D04),
    'Main d\'œuvre': Color(0xFFEF5350),
    'Autres': Color(0xFFFFCA28),
  };

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _groups = _buildGroups();
    _chargeData = _buildChargeData();
    _totalCost = _chargeData.total;
  }

  List<_OperationGroup> _buildGroups() {
    final allZero = widget.operations.every((o) => o.totalCost <= 0);
    final filtered = allZero
        ? widget.operations
        : widget.operations.where((o) => o.totalCost > 0).toList();

    filtered.sort((a, b) => b.totalCost.compareTo(a.totalCost));

    return filtered.asMap().entries.map((entry) {
      final idx = entry.key % _palette.length;
      final operation = entry.value;
      return _OperationGroup(
        name: operation.name,
        totalCost: operation.totalCost,
        operations: [operation],
        color: _palette[idx],
      );
    }).toList();
  }

  _ChargeData _buildChargeData() {
    double intrants = 0;
    double equipment = 0;
    double fuel = 0;
    double labor = 0;
    double others = 0;
    for (final op in widget.operations) {
      intrants += op.intrantCost;
      equipment += op.equipmentCost;
      fuel += op.fuelCost;
      labor += op.laborCost;
      others += op.otherCost;
    }
    return _ChargeData(
      intrants: intrants,
      equipment: equipment,
      fuel: fuel,
      labor: labor,
      others: others,
    );
  }

  List<_ChargeEntry> _chargeEntries() {
    return [
      _ChargeEntry(
        label: 'Intrants',
        value: _chargeData.intrants,
        color: _chargeColors['Intrants']!,
        valueForOperation: (operation) => operation.intrantCost,
      ),
      _ChargeEntry(
        label: 'Équipements',
        value: _chargeData.equipment,
        color: _chargeColors['Équipement']!,
        valueForOperation: (operation) => operation.equipmentCost,
      ),
      _ChargeEntry(
        label: 'Carburant',
        value: _chargeData.fuel,
        color: _chargeColors['Carburant']!,
        valueForOperation: (operation) => operation.fuelCost,
      ),
      _ChargeEntry(
        label: 'Main-d’œuvre',
        value: _chargeData.labor,
        color: _chargeColors['Main d\'œuvre']!,
        valueForOperation: (operation) => operation.laborCost,
      ),
      _ChargeEntry(
        label: 'Autres',
        value: _chargeData.others,
        color: _chargeColors['Autres']!,
        valueForOperation: (operation) => operation.otherCost,
      ),
    ];
  }

  void _showGroupDetail(_OperationGroup group) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) =>
          _GroupDetailSheet(group: group, totalProductionCost: _totalCost),
    );
  }

  void _showChargeDetail(int index) {
    final entries = _chargeEntries();
    if (index < 0 || index >= entries.length) return;
    final entry = entries[index];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ChargeDetailSheet(
        label: entry.label,
        value: entry.value,
        percentage: _chargeData.percentage(entry.value),
        color: entry.color,
        total: _chargeData.total,
        operations: widget.operations,
        valueForOperation: entry.valueForOperation,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          child: Column(
            children: [
              AgriAppBar(
                title: 'Répartition des coûts',
                showBack: true,
                onBack: () => Navigator.of(context).maybePop(),
                trailing: ProfileIconButton(
                  user: _currentUser,
                  onUserChanged: (user) => setState(() => _currentUser = user),
                ),
              ),
              Container(
                color: AppColors.white,
                child: TabBar(
                  indicatorColor: AppColors.primary,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.muted,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  tabs: const [
                    Tab(text: 'Par opération'),
                    Tab(text: 'Par charge'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [_buildOperationTab(), _buildChargeTab()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOperationTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        _HeaderCard(parcelName: widget.parcel.name, totalCost: _totalCost),
        const SizedBox(height: 20),
        if (widget.operations.isEmpty)
          const _EmptyDistributionCard(
            message: 'Aucune opération réalisée pour cette parcelle.',
          )
        else if (_totalCost <= 0)
          const _EmptyDistributionCard(
            message: 'Aucun coût enregistré pour cette parcelle.',
          )
        else if (_groups.isEmpty)
          const _EmptyDistributionCard(
            message: 'Impossible de générer la répartition des coûts.',
          )
        else ...[
          _buildDonutChart(),
          const SizedBox(height: 20),
          _buildOperationLegend(),
        ],
      ],
    );
  }

  Widget _buildChargeTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        _HeaderCard(parcelName: widget.parcel.name, totalCost: _totalCost),
        const SizedBox(height: 20),
        if (widget.operations.isEmpty)
          const _EmptyDistributionCard(
            message: 'Aucune opération réalisée pour cette parcelle.',
          )
        else if (_chargeData.total <= 0)
          const _EmptyDistributionCard(
            message: 'Aucun coût enregistré pour cette parcelle.',
          )
        else ...[
          _buildStackedBarChart(),
          const SizedBox(height: 20),
          _buildChargeLegend(),
        ],
      ],
    );
  }

  Widget _buildDonutChart() {
    return Container(
      height: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                pieTouchData: PieTouchData(
                  touchCallback: (FlTouchEvent event, pieTouchResponse) {
                    setState(() {
                      if (!event.isInterestedForInteractions ||
                          pieTouchResponse == null ||
                          pieTouchResponse.touchedSection == null) {
                        _touchedPieIndex = -1;
                        return;
                      }
                      _touchedPieIndex =
                          pieTouchResponse.touchedSection!.touchedSectionIndex;
                    });
                    if (event is FlTapUpEvent &&
                        _touchedPieIndex >= 0 &&
                        _touchedPieIndex < _groups.length) {
                      _showGroupDetail(_groups[_touchedPieIndex]);
                    }
                  },
                ),
                borderData: FlBorderData(show: false),
                sectionsSpace: 2,
                centerSpaceRadius: 48,
                sections: _groups.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final group = entry.value;
                  final isTouched = idx == _touchedPieIndex;
                  final radius = isTouched ? 72.0 : 60.0;
                  final pct = group.percentage(_totalCost).round();
                  return PieChartSectionData(
                    color: group.color,
                    value: group.totalCost,
                    radius: radius,
                    title: pct > 0 ? '$pct%' : '',
                    titleStyle: const TextStyle(
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 4)],
                    ),
                    titlePositionPercentageOffset: 0.6,
                  );
                }).toList(),
              ),
            ),
          ),
          Text(
            'Coût total : ${formatCurrencyMad(_totalCost)}',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperationLegend() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Répartition par opération',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          for (final group in _groups) ...[
            Builder(
              builder: (context) {
                final operation = group.operations.first;
                return InkWell(
                  onTap: () => _showGroupDetail(group),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          margin: const EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            color: group.color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                formatDateFr(operation.date),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatCurrencyMad(group.totalCost),
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${formatNumber(group.percentage(_totalCost), decimals: 1)}%',
                                style: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (group != _groups.last)
              const Divider(height: 1, color: Color(0xFFE8EDE9)),
          ],
        ],
      ),
    );
  }

  Widget _buildStackedBarChart() {
    final entries = _chargeEntries();
    final total = _chargeData.total;
    double cumulative = 0;
    final stackItems = <BarChartRodStackItem>[];
    for (final entry in entries) {
      final from = cumulative;
      cumulative += entry.value;
      stackItems.add(BarChartRodStackItem(from, cumulative, entry.color));
    }

    return Container(
      height: 320,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.center,
                maxY: total,
                barTouchData: BarTouchData(
                  touchCallback: (FlTouchEvent event, response) {
                    setState(() {
                      if (!event.isInterestedForInteractions ||
                          response == null ||
                          response.spot == null) {
                        _touchedStackIndex = -1;
                        return;
                      }
                      _touchedStackIndex = response.spot!.touchedStackItemIndex;
                    });
                    if (event is FlTapUpEvent && _touchedStackIndex >= 0) {
                      _showChargeDetail(_touchedStackIndex);
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primaryDark,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      // Dans fl_chart, rodIndex correspond a la barre entiere,
                      // pas au segment empile. Ici il vaut toujours 0 car il
                      // n'y a qu'une seule barre, ce qui affichait toujours
                      // "Intrants". Le vrai segment survole vient du callback.
                      final idx = _touchedStackIndex;
                      if (idx < 0 || idx >= entries.length) return null;
                      final entry = entries[idx];
                      final pct = _chargeData.percentage(entry.value).round();
                      return BarTooltipItem(
                        '${entry.label}\n',
                        const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                        children: [
                          TextSpan(
                            text: '${formatCurrencyMad(entry.value)} ($pct%)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Cette parcelle',
                            style: TextStyle(
                              color: AppColors.text,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [
                      BarChartRodData(
                        toY: total,
                        width: 80,
                        borderRadius: BorderRadius.circular(8),
                        rodStackItems: stackItems,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Text(
            'Coût total : ${formatCurrencyMad(total)}',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChargeLegend() {
    final items = _chargeEntries();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Répartition des charges',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            InkWell(
              onTap: () => _showChargeDetail(i),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: items[i].color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        items[i].label,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      formatCurrencyMad(items[i].value),
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${_chargeData.percentage(items[i].value).round()}%',
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < items.length - 1)
              const Divider(height: 1, color: Color(0xFFE8EDE9)),
          ],
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.parcelName, required this.totalCost});

  final String parcelName;
  final double totalCost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.pie_chart,
              color: AppColors.primaryDark,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parcelName,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Coût total : ${formatCurrencyMad(totalCost)}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

class _EmptyDistributionCard extends StatelessWidget {
  const _EmptyDistributionCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.pie_chart_outline, size: 40, color: AppColors.muted),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineEmptyMessage extends StatelessWidget {
  const _InlineEmptyMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
      ),
    );
  }
}

class _GroupDetailSheet extends StatelessWidget {
  const _GroupDetailSheet({
    required this.group,
    required this.totalProductionCost,
  });

  final _OperationGroup group;
  final double totalProductionCost;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF7FCFA),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4DEDD),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: group.color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        group.name,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${group.percentage(totalProductionCost).round()}% du total',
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
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                  itemCount: group.operations.length,
                  itemBuilder: (context, index) {
                    final op = group.operations[index];
                    return _OperationRow(operation: op, accent: group.color);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChargeOperationRow extends StatelessWidget {
  const _ChargeOperationRow({
    required this.operation,
    required this.chargeLabel,
    required this.chargeValue,
    required this.color,
  });

  final OperationCost operation;
  final String chargeLabel;
  final double chargeValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = operation.totalCost > 0
        ? (chargeValue / operation.totalCost) * 100
        : 0.0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  operation.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatDateFr(operation.date),
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$chargeLabel : ${formatCurrencyMad(chargeValue)} '
                  '(${formatNumber(pct, decimals: 1)}% de cette opération)',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatCurrencyMad(operation.totalCost),
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _OperationRow extends StatelessWidget {
  const _OperationRow({required this.operation, required this.accent});

  final OperationCost operation;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDateFr(operation.date),
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                formatCurrencyMad(operation.totalCost),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            operation.name,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _OperationCostPie(operation: operation),
          const SizedBox(height: 12),
          _MiniBar(
            label: 'M.-O.',
            value: operation.laborCost,
            total: operation.totalCost,
            color: accent,
          ),
          _MiniBar(
            label: 'Équipement',
            value: operation.equipmentCost,
            total: operation.totalCost,
            color: accent,
          ),
          _MiniBar(
            label: 'Carburant',
            value: operation.fuelCost,
            total: operation.totalCost,
            color: accent,
          ),
          _MiniBar(
            label: 'Intrants',
            value: operation.intrantCost,
            total: operation.totalCost,
            color: accent,
          ),
          _MiniBar(
            label: 'Autres',
            value: operation.otherCost,
            total: operation.totalCost,
            color: accent,
          ),
        ],
      ),
    );
  }
}

class _OperationCostPie extends StatelessWidget {
  const _OperationCostPie({required this.operation});

  final OperationCost operation;

  List<_OperationCostEntry> get _entries => [
    _OperationCostEntry(
      label: 'M.-O.',
      value: operation.laborCost,
      color: const Color(0xFFEF5350),
    ),
    _OperationCostEntry(
      label: 'Équipements',
      value: operation.equipmentCost,
      color: const Color(0xFF66BB6A),
    ),
    _OperationCostEntry(
      label: 'Carburant',
      value: operation.fuelCost,
      color: const Color(0xFFE85D04),
    ),
    _OperationCostEntry(
      label: 'Intrants',
      value: operation.intrantCost,
      color: const Color(0xFF64B5F6),
    ),
    _OperationCostEntry(
      label: 'Autres',
      value: operation.otherCost,
      color: const Color(0xFFFFCA28),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final total = operation.totalCost;
    final positiveEntries = _entries
        .where((entry) => entry.value > 0)
        .toList(growable: false);

    if (total <= 0 || positiveEntries.isEmpty) {
      return const _InlineEmptyMessage(
        message: 'Aucun coût détaillé enregistré pour cette opération.',
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 360;
          final chart = SizedBox(
            width: 128,
            height: 128,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 34,
                borderData: FlBorderData(show: false),
                sections: positiveEntries.map((entry) {
                  final pct = entry.percentage(total);
                  return PieChartSectionData(
                    value: entry.value,
                    color: entry.color,
                    radius: 32,
                    title: pct >= 8 ? '${formatNumber(pct, decimals: 0)}%' : '',
                    titleStyle: const TextStyle(
                      color: AppColors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black26, blurRadius: 3)],
                    ),
                  );
                }).toList(),
              ),
            ),
          );

          final legend = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Composition du coût',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in _entries) ...[
                _OperationCostPieLegend(entry: entry, total: total),
                const SizedBox(height: 6),
              ],
            ],
          );

          if (isCompact) {
            return Column(
              children: [chart, const SizedBox(height: 10), legend],
            );
          }

          return Row(
            children: [
              chart,
              const SizedBox(width: 14),
              Expanded(child: legend),
            ],
          );
        },
      ),
    );
  }
}

class _OperationCostPieLegend extends StatelessWidget {
  const _OperationCostPieLegend({required this.entry, required this.total});

  final _OperationCostEntry entry;
  final double total;

  @override
  Widget build(BuildContext context) {
    final pct = entry.percentage(total);
    final muted = entry.value <= 0;
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: muted ? const Color(0xFFD2DDD7) : entry.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            entry.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted ? AppColors.muted : AppColors.text,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${formatCurrencyMad(entry.value)} - '
          '${formatNumber(pct, decimals: 1)}%',
          style: TextStyle(
            color: muted ? AppColors.muted : AppColors.primaryDark,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _MiniBar extends StatelessWidget {
  const _MiniBar({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });

  final String label;
  final double value;
  final double total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: const Color(0xFFE8EDE9),
                valueColor: AlwaysStoppedAnimation(
                  color.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatCurrencyMad(value),
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChargeDetailSheet extends StatelessWidget {
  const _ChargeDetailSheet({
    required this.label,
    required this.value,
    required this.percentage,
    required this.color,
    required this.total,
    required this.operations,
    required this.valueForOperation,
  });

  final String label;
  final double value;
  final double percentage;
  final Color color;
  final double total;
  final List<OperationCost> operations;
  final double Function(OperationCost operation) valueForOperation;

  @override
  Widget build(BuildContext context) {
    final concerned =
        operations
            .where((operation) => valueForOperation(operation) > 0)
            .toList()
          ..sort(
            (a, b) => valueForOperation(b).compareTo(valueForOperation(a)),
          );

    return DraggableScrollableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.38,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF7FCFA),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4DEDD),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_outlined,
                        color: color,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${formatCurrencyMad(value)} - ${formatNumber(percentage, decimals: 1)}% du total',
                            style: TextStyle(
                              color: color,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: AppColors.muted),
                      tooltip: 'Fermer',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: concerned.isEmpty
                    ? ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                        children: const [
                          _InlineEmptyMessage(
                            message:
                                'Aucune opération associée à cette charge.',
                          ),
                        ],
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: concerned.length,
                        itemBuilder: (context, index) {
                          final operation = concerned[index];
                          final chargeValue = valueForOperation(operation);
                          return _ChargeOperationRow(
                            operation: operation,
                            chargeLabel: label,
                            chargeValue: chargeValue,
                            color: color,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
