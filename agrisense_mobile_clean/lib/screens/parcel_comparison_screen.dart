import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_choice_button.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/agri_tabs.dart';
import '../widgets/empty_state.dart';
import '../widgets/margin/margin_bars.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import 'margin_details_screen.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_fade.dart';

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

class _ParcelComparisonScreenState extends State<ParcelComparisonScreen>
    with LiveServerData {
  final _api = EconomicMarginApi();

  bool _isLoading = true;
  String? _error;
  List<EconomicParcelMargin> _rows = const [];
  int _selectedYear = DateTime.now().year;

  /// Tant que la campagne n'a pas été choisie, la page ouvre sur la dernière
  /// qui a des mouvements.
  bool _isOpening = true;
  String _cultureFilter = 'all';
  String _statusFilter = 'all';
  int _tab = 0;

  /// Numéro de la dernière demande : une réponse plus ancienne est ignorée.
  int _request = 0;

  @override
  List<String> get serverData => const ['/gestion-economique/marges/'];

  @override
  Future<void> reloadQuietly() => _loadComparison();

  @override
  void initState() {
    super.initState();
    _loadComparison();
  }

  /// Change la campagne demandée, puis charge ses résultats.
  void _select(VoidCallback change) {
    setState(() {
      change();
      _rows = const [];
    });
    _loadComparison();
  }

  Future<void> _loadComparison() async {
    final request = ++_request;
    setState(() {
      _isLoading = _rows.isEmpty;
      _error = null;
    });

    String? error;
    var year = _selectedYear;
    var rows = const <EconomicParcelMargin>[];
    try {
      if (_isOpening) {
        (year, rows) = await _api.latestMargins(
          exploitationId: widget.exploitation.id,
          year: year,
        );
      } else {
        rows = await _api.parcelComparison(
          exploitationId: widget.exploitation.id,
          year: year,
        );
      }
    } on EconomicMarginApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'Chargement de la comparaison impossible.';
    }
    if (!mounted || request != _request) return;
    setState(() {
      _isLoading = false;
      _error = error;
      if (error != null) return;
      _isOpening = false;
      _selectedYear = year;
      _rows = rows;
      if (!_availableCultures(rows).contains(_cultureFilter)) {
        _cultureFilter = 'all';
      }
    });
  }

  List<EconomicParcelMargin> get _filteredRows {
    return [
      for (final row in _rows)
        if ((_cultureFilter == 'all' || row.culture == _cultureFilter) &&
            (_statusFilter == 'all' ||
                row.isFinal == (_statusFilter == 'FINALE')))
          row,
    ]..sort((a, b) => b.margin.compareTo(a.margin));
  }

  FarmParcel? _parcelForMargin(EconomicParcelMargin margin) {
    for (final parcel in widget.availableParcels) {
      if (parcel.backendId == margin.parcelId) return parcel;
    }
    return null;
  }

  void _showQuickDetails(EconomicParcelMargin margin) {
    final parcel = _parcelForMargin(margin);
    final perHa = _marginPerHa(margin);
    Color? lossColor(double? value) =>
        value != null && value < 0 ? AppColors.error : null;
    showAgriSheet<void>(
      context,
      builder: (sheetContext) => AgriSheet(
        leading: _thumbnail(margin),
        title: margin.parcelName,
        subtitle: _cultureAndSurface(margin),
        trailing: _StatusBadge(margin),
        action: parcel == null
            ? null
            : FilledButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MarginDetailsScreen(
                        user: widget.user,
                        parcel: parcel,
                        year: _selectedYear,
                      ),
                    ),
                  );
                },
                child: const Text('Voir les ventes et les coûts'),
              ),
        children: [
          AgriPanel(
            children: [
              AgriValueRow('Recettes', formatMoney(margin.revenue)),
              AgriValueRow('Charges', formatMoney(margin.deductedCharges)),
              AgriValueRow(
                'Marge brute',
                formatMoney(margin.grossMargin),
                valueColor: lossColor(margin.grossMargin),
              ),
              AgriValueRow(
                'Marge nette',
                margin.completeMargin == null
                    ? 'Non disponible'
                    : formatMoney(margin.completeMargin),
                valueColor: lossColor(margin.completeMargin),
                strong: true,
              ),
              AgriValueRow(
                'Marge par hectare',
                perHa == null ? 'Non disponible' : '${formatMoney(perHa)}/ha',
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            const AgriAppBar(title: 'Comparaison'),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadComparison,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    _buildFilters(),
                    const SizedBox(height: 16),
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

  Widget _buildFilters() {
    final thisYear = DateTime.now().year;
    final cultures = _availableCultures(_rows);
    final filters = [
      AgriChoiceButton<int>(
        tooltip: 'Choisir la campagne',
        value: _selectedYear,
        values: [
          for (var year = thisYear + 1; year >= thisYear - 4; year--) year,
        ],
        labelOf: (year) => 'Campagne $year',
        onChanged: (year) => _select(() => _selectedYear = year),
      ),
      if (cultures.length > 1)
        AgriChoiceButton<String>(
          tooltip: 'Choisir la culture',
          value: _cultureFilter,
          values: ['all', ...cultures],
          labelOf: (culture) =>
              culture == 'all' ? 'Toutes les cultures' : culture,
          onChanged: (culture) => setState(() => _cultureFilter = culture),
        ),
      AgriChoiceButton<String>(
        tooltip: 'Choisir les résultats',
        value: _statusFilter,
        values: const ['all', 'PROVISOIRE', 'FINALE'],
        labelOf: (status) => switch (status) {
          'PROVISOIRE' => 'Résultats provisoires',
          'FINALE' => 'Résultats finaux',
          _ => 'Tous les résultats',
        },
        onChanged: (status) => setState(() => _statusFilter = status),
      ),
    ];
    if (MediaQuery.sizeOf(context).width >= AppSpacing.wideLayout) {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: filters,
      );
    }
    // Sur téléphone, une seule ligne qui défile : les résultats restent hauts.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(spacing: 10, children: filters),
    );
  }

  List<Widget> _buildContent() {
    if (_isLoading) return const [AgriListSkeleton()];
    if (_error != null) {
      return [AgriErrorState(message: _error!, onRetry: _loadComparison)];
    }
    final rows = _filteredRows;
    if (rows.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.compare_arrows_rounded,
          title: 'Aucune parcelle à comparer',
          subtitle: 'Choisissez une autre campagne ou retirez un filtre.',
        ),
      ];
    }
    if (!rows.any(_hasEconomicData)) {
      return const [
        EmptyState(
          icon: Icons.insights_rounded,
          title: 'Rien à comparer pour cette campagne',
          subtitle:
              'Enregistrez des dépenses ou des ventes : les parcelles seront classées ici.',
        ),
      ];
    }
    return [
      _InsightsCard(rows: rows),
      const SizedBox(height: 20),
      AgriTabs(
        tabs: const [AgriTab('Graphique'), AgriTab('Tableau')],
        selected: _tab,
        onSelect: (tab) => setState(() => _tab = tab),
      ),
      const SizedBox(height: 16),
      AgriFade(
        step: _tab,
        slides: true,
        child: _tab == 0 ? _buildChart(rows) : _buildTable(rows),
      ),
      const SizedBox(height: 12),
      Text(_note(rows), style: AppTextStyles.bodySmall),
    ];
  }

  /// Recettes et charges de chaque parcelle, à la même échelle.
  Widget _buildChart(List<EconomicParcelMargin> rows) {
    final highest = rows.fold<double>(
      1,
      (highest, row) =>
          math.max(highest, math.max(row.revenue, row.deductedCharges)),
    );
    return AgriPanel(
      children: [
        const MarginLegend(),
        for (final row in rows)
          MarginRow.parcel(
            row: row,
            highest: highest,
            onTap: () => _showQuickDetails(row),
          ),
      ],
    );
  }

  Widget _buildTable(List<EconomicParcelMargin> rows) {
    AgriTableColumn<EconomicParcelMargin> amount(
      String label,
      double? Function(EconomicParcelMargin row) value, {
      bool strong = false,
      bool isMargin = false,
    }) {
      return AgriTableColumn(
        label: label,
        numeric: true,
        cell: (row) {
          final figure = value(row);
          return AgriTextCell(
            figure == null ? '—' : formatMoney(figure, decimals: 0),
            strong: strong,
            color: isMargin && figure != null && figure < 0
                ? AppColors.error
                : null,
          );
        },
      );
    }

    return AgriDataTable<EconomicParcelMargin>(
      rows: rows,
      onOpen: _showQuickDetails,
      columns: [
        AgriTableColumn(
          label: 'Parcelle',
          flex: 4,
          cell: (row) => AgriNameCell(
            row.parcelName,
            leading: _thumbnail(row),
            detail: _cultureAndSurface(row),
          ),
        ),
        amount('Recettes', (row) => row.revenue),
        amount('Charges', (row) => row.deductedCharges),
        amount('Marge brute', (row) => row.grossMargin, isMargin: true),
        amount(
          'Marge nette',
          (row) => row.completeMargin,
          isMargin: true,
          strong: true,
        ),
        amount('Par hectare', _marginPerHa, isMargin: true),
        AgriTableColumn(label: 'Résultat', cell: (row) => _StatusBadge(row)),
      ],
      trailingWidth: 32,
      trailing: (_) => const AgriRowChevron(),
      compact: (row) => AgriListRow(
        leading: _thumbnail(row),
        title: row.parcelName,
        subtitle: _cultureAndSurface(row),
        value: formatMoney(row.margin, decimals: 0),
        valueColor: row.margin < 0 ? AppColors.error : null,
        onTap: () => _showQuickDetails(row),
      ),
    );
  }

  /// Ce qu'il faut savoir pour lire ces résultats, en une phrase ou deux.
  String _note(List<EconomicParcelMargin> rows) {
    return [
      if (rows.every((row) => row.revenue <= 0)) 'Aucune vente enregistrée.',
      if (rows.every((row) => row.directCosts <= 0)) 'Aucun coût enregistré.',
      if (rows.any((row) => row.completeMargin == null))
        'Sans charges fixes réparties, c’est la marge brute qui est comparée.',
      if (rows.any((row) => (row.surface ?? 0) <= 0))
        'La marge par hectare manque pour les parcelles sans surface.',
      if (rows.any((row) => !row.isFinal))
        'Les résultats provisoires peuvent encore évoluer.',
    ].join(' ');
  }
}

Widget _thumbnail(EconomicParcelMargin row) => ParcelThumbnail(
  parcelId: row.parcelId,
  parcelName: row.parcelName,
  size: 40,
);

String _cultureAndSurface(EconomicParcelMargin row) => [
  row.culture ?? 'Culture non renseignée',
  if ((row.surface ?? 0) > 0) formatHectares(row.surface),
].join(', ');

/// Les trois parcelles à retenir : la meilleure marge, la meilleure à
/// l'hectare, la plus coûteuse.
class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.rows});

  final List<EconomicParcelMargin> rows;

  @override
  Widget build(BuildContext context) {
    final bestProfit = _bestBy(rows, (row) => row.margin);
    final costliest = _bestBy(rows, (row) => row.deductedCharges);
    final bestPerHa = _bestBy([
      for (final row in rows)
        if (_marginPerHa(row) != null) row,
    ], (row) => _marginPerHa(row) ?? 0);

    return AgriPanel(
      dividerIndent: 70,
      children: [
        if (bestProfit != null)
          _InsightRow(
            row: bestProfit,
            title: 'La plus rentable',
            value: formatMoney(bestProfit.margin, decimals: 0),
          ),
        if (bestPerHa != null)
          _InsightRow(
            row: bestPerHa,
            title: 'La meilleure marge par hectare',
            value: '${formatMoney(_marginPerHa(bestPerHa), decimals: 0)}/ha',
          ),
        if (costliest != null)
          _InsightRow(
            row: costliest,
            title: 'La plus coûteuse',
            value: formatMoney(costliest.deductedCharges, decimals: 0),
          ),
      ],
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.row,
    required this.title,
    required this.value,
  });

  final EconomicParcelMargin row;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          _thumbnail(row),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.bodySmall),
                AgriTitleValue(row.parcelName, value: value),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.margin);

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    return AgriStatusBadge(
      label: margin.isFinal ? 'Final' : 'Provisoire',
      tone: margin.isFinal ? AgriBadgeTone.success : AgriBadgeTone.neutral,
      compact: true,
    );
  }
}

List<String> _availableCultures(List<EconomicParcelMargin> rows) {
  return {
    for (final row in rows)
      if ((row.culture ?? '').isNotEmpty) row.culture!,
  }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}

bool _hasEconomicData(EconomicParcelMargin row) {
  return row.revenue.abs() > 0 ||
      row.directCosts.abs() > 0 ||
      (row.fixedCosts ?? 0).abs() > 0;
}

double? _marginPerHa(EconomicParcelMargin row) =>
    row.completeMarginPerHa ?? row.grossMarginPerHa;

EconomicParcelMargin? _bestBy(
  List<EconomicParcelMargin> rows,
  double Function(EconomicParcelMargin row) score,
) {
  if (rows.isEmpty) return null;
  return rows.reduce((best, row) => score(row) > score(best) ? row : best);
}
