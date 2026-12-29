import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/economic_analysis_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/cost_parts_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_fade.dart';

class LaborEconomyScreen extends StatefulWidget {
  const LaborEconomyScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<LaborEconomyScreen> createState() => _LaborEconomyScreenState();
}

class _LaborEconomyScreenState extends State<LaborEconomyScreen>
    with LiveServerData {
  final _api = EconomicAnalysisApi();

  bool _isLoading = true;
  String? _error;
  WorkforceSalaryDistribution? _distribution;

  @override
  List<String> get serverData => const ['/analyses/exploitation/'];

  @override
  Future<void> reloadQuietly() => _loadDistribution();

  @override
  void initState() {
    super.initState();
    _loadDistribution();
  }

  Future<void> _loadDistribution() async {
    setState(() {
      _isLoading = _distribution == null;
      _error = null;
    });
    try {
      final data = await _api.workforceSalaryDistribution(
        widget.exploitation.id,
      );
      if (!mounted) return;
      setState(() {
        _distribution = data;
        _isLoading = false;
      });
    } on EconomicAnalysisApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la répartition des salaires impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            const AgriAppBar(title: 'Salaires'),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadDistribution,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(step: _isLoading, children: _buildContent()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent() {
    final distribution = _distribution;
    if (_isLoading) return const [AgriListSkeleton()];
    if (_error != null) {
      return [AgriErrorState(message: _error!, onRetry: _loadDistribution)];
    }
    if (distribution == null || distribution.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.groups_outlined,
          title: 'Aucun salarié permanent',
          subtitle:
              'Ajoutez vos salariés permanents dans Main-d’œuvre : leurs salaires apparaîtront ici.',
        ),
      ];
    }

    final categories = distribution.categories;
    final parts = [
      for (final (index, category) in categories.indexed)
        CostPart(
          category.label,
          category.monthlyTotalCost,
          AppColors.series[index % AppColors.series.length],
        ),
    ];
    return [
      AgriFigures([
        AgriFigure(
          label: 'Masse salariale par mois',
          value: formatMoney(distribution.monthlyPayrollTotal, decimals: 0),
          note: countLabel(
            distribution.workersCount,
            'salarié permanent',
            'salariés permanents',
          ),
        ),
        AgriFigure(
          label: 'Salaires',
          value: formatMoney(distribution.monthlySalaryTotal, decimals: 0),
        ),
        AgriFigure(
          label: 'Cotisations sociales',
          value: formatMoney(
            distribution.monthlySocialContributionsTotal,
            decimals: 0,
          ),
        ),
      ]),
      if (categories.length > 1) ...[
        const SizedBox(height: 24),
        const AgriPanelTitle('Part de chaque catégorie'),
        AgriPanel(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                children: [
                  CostPartsBar(parts: parts),
                  const SizedBox(height: 5),
                  CostPartsLegend(parts: parts),
                ],
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 24),
      AgriPanelTitle('Détail par catégorie', detail: '$moneySymbol par mois'),
      _buildTable(categories),
      const SizedBox(height: 12),
      const Text(
        'Les salaires permanents sont des charges fixes. Le coût des opérations ne compte que la main-d’œuvre occasionnelle.',
        style: AppTextStyles.bodySmall,
      ),
    ];
  }

  Widget _buildTable(List<WorkforceSalaryCategory> categories) {
    String amount(double value) => formatNumber(value, decimals: 0);
    return AgriDataTable<WorkforceSalaryCategory>(
      rows: categories,
      columns: [
        AgriTableColumn(
          label: 'Catégorie',
          flex: 4,
          cell: (row) => AgriNameCell(row.label),
        ),
        AgriTableColumn(
          label: 'Salariés',
          numeric: true,
          cell: (row) => AgriTextCell('${row.workersCount}'),
        ),
        AgriTableColumn(
          label: 'Salaires',
          numeric: true,
          cell: (row) => AgriTextCell(amount(row.monthlySalary)),
        ),
        AgriTableColumn(
          label: 'Cotisations',
          numeric: true,
          cell: (row) => AgriTextCell(amount(row.monthlySocialContributions)),
        ),
        AgriTableColumn(
          label: 'Coût horaire',
          numeric: true,
          cell: (row) => AgriTextCell(formatCostPerHour(row.averageHourlyCost)),
        ),
        AgriTableColumn(
          label: 'Total',
          numeric: true,
          cell: (row) =>
              AgriTextCell(amount(row.monthlyTotalCost), strong: true),
        ),
      ],
      compact: (row) => AgriListRow(
        title: row.label,
        subtitle: [
          countLabel(row.workersCount, 'salarié'),
          if (row.averageHourlyCost != null)
            formatCostPerHour(row.averageHourlyCost),
        ].join(', '),
        value: formatMoney(row.monthlyTotalCost, decimals: 0),
      ),
    );
  }
}
