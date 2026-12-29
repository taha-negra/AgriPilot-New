import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';
import '../widgets/cost_parts_bar.dart';
import '../widgets/agri_panel.dart';
import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/parcel_selector_bar.dart';
import 'cost_distribution_screen.dart';
import '../widgets/agri_page_body.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_choice_button.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_fade.dart';
import '../widgets/campaign_years.dart';

enum _SortOption {
  dateDesc('Date la plus récente'),
  dateAsc('Date la plus ancienne'),
  costDesc('Coût le plus élevé'),
  costAsc('Coût le plus faible'),
  nameAsc('Ordre alphabétique');

  final String label;
  const _SortOption(this.label);
}

class CostDetailsScreen extends StatefulWidget {
  const CostDetailsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcel,
    this.availableParcels = const [],
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel parcel;
  final List<FarmParcel> availableParcels;

  @override
  State<CostDetailsScreen> createState() => _CostDetailsScreenState();
}

class _CostDetailsScreenState extends State<CostDetailsScreen>
    with LiveServerData {
  final _api = OperationApi();

  bool _isLoading = true;
  String? _error;
  late FarmParcel _selectedParcel;
  List<OperationCost> _operations = const [];
  _SortOption _sortOption = _SortOption.dateDesc;

  /// Campagne choisie. Sans choix, la plus récente.
  int? _year;

  List<int> get _years =>
      campaignYears(_operations.map((operation) => operation.date));

  /// Opérations de la campagne affichée.
  List<OperationCost> _shownIn(List<int> years) {
    final year = _yearAmong(years);
    return [
      for (final operation in _operations)
        if (year == null || campaignYearOf(operation.date) == year) operation,
    ];
  }

  int? _yearAmong(List<int> years) =>
      years.contains(_year) ? _year : years.firstOrNull;

  List<FarmParcel> get _availableParcels {
    final parcels = [...widget.availableParcels];
    if (!parcels.any((parcel) => _sameParcel(parcel, widget.parcel))) {
      parcels.insert(0, widget.parcel);
    }
    return parcels;
  }

  int? get _parcelId => _selectedParcel.backendId;

  List<OperationCost> _sorted(List<OperationCost> operations) {
    final list = [...operations];
    switch (_sortOption) {
      case _SortOption.dateDesc:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _SortOption.dateAsc:
        list.sort((a, b) => a.date.compareTo(b.date));
      case _SortOption.costDesc:
        list.sort((a, b) => b.totalCost.compareTo(a.totalCost));
      case _SortOption.costAsc:
        list.sort((a, b) => a.totalCost.compareTo(b.totalCost));
      case _SortOption.nameAsc:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return list;
  }

  @override
  List<String> get serverData => const ['/operations/parcelle/'];

  @override
  Future<void> reloadQuietly() => _loadOperations();

  @override
  void initState() {
    super.initState();
    _selectedParcel = widget.parcel;
    _loadOperations();
  }

  Future<void> _loadOperations() async {
    final parcelId = _parcelId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Cette parcelle doit être enregistrée pour voir ses coûts.';
      });
      return;
    }
    setState(() {
      _isLoading = _operations.isEmpty;
      _error = null;
    });
    try {
      final rows = await _api.findByParcelle(parcelId, origine: 'realisation');
      // Une autre parcelle a pu être choisie pendant la lecture.
      if (!mounted || parcelId != _parcelId) return;
      setState(() {
        _operations = rows.map(OperationCost.fromJson).toList();
        _isLoading = false;
      });
    } on OperationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des coûts impossible.';
        _isLoading = false;
      });
    }
  }

  void _showOperationDetail(OperationCost operation) {
    final parts = _partsOf([operation]);
    showAgriSheet<void>(
      context,
      builder: (_) => AgriSheet(
        leading: ParcelThumbnail(parcelName: operation.parcelName, size: 40),
        title: operation.name,
        subtitle: [
          ?operation.parcelName,
          formatDateFr(operation.date),
        ].join(', '),
        children: [
          AgriPanel(
            children: [
              for (final part in parts)
                if (part.amount > 0)
                  AgriValueRow(part.label, formatMoney(part.amount)),
              AgriValueRow(
                'Total',
                formatMoney(operation.totalCost),
                strong: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openCharts() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CostDistributionScreen(
          operations: _shownIn(_years),
          parcel: _selectedParcel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final years = _years;
    final shown = _shownIn(years);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Coûts',
              primaryAction: _operations.isEmpty
                  ? null
                  : AgriPageAction(
                      label: 'Voir les graphiques',
                      icon: Icons.bar_chart_rounded,
                      onPressed: _openCharts,
                    ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadOperations,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    ParcelSelectorBar(
                      parcels: _availableParcels,
                      selectedParcel: _selectedParcel,
                      label: 'Coûts par parcelle',
                      onSelected: (parcel) {
                        setState(() {
                          _selectedParcel = parcel;
                          _operations = const [];
                        });
                        _loadOperations();
                      },
                    ),
                    const SizedBox(height: 16),
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton(rows: 6)
                        else if (_error != null)
                          AgriErrorState(
                            message: _error!,
                            onRetry: _loadOperations,
                          )
                        else if (_operations.isEmpty)
                          const EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: 'Aucun coût pour cette parcelle',
                            subtitle:
                                'Enregistrez une opération réalisée : ses coûts apparaîtront ici.',
                          )
                        else ...[
                          if (years.length > 1) ...[
                            CampaignYearChips(
                              years: years,
                              selected: _yearAmong(years)!,
                              onSelect: (year) => setState(() => _year = year),
                            ),
                            const SizedBox(height: 16),
                          ],
                          AgriFade.list(
                            step: -(_yearAmong(years) ?? 0),
                            slides: true,
                            children: [
                              _CostSummaryCard(operations: shown),
                              const SizedBox(height: 20),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  const Text(
                                    'Opérations',
                                    style: AppTextStyles.headlineSmall,
                                  ),
                                  AgriChoiceButton<_SortOption>(
                                    tooltip: 'Trier les opérations',
                                    icon: Icons.sort,
                                    value: _sortOption,
                                    values: _SortOption.values,
                                    labelOf: (option) => option.label,
                                    onChanged: (option) =>
                                        setState(() => _sortOption = option),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildTable(_sorted(shown)),
                            ],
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

  Widget _buildTable(List<OperationCost> operations) {
    AgriTableColumn<OperationCost> amount(
      String label,
      double Function(OperationCost operation) value, {
      bool strong = false,
    }) {
      return AgriTableColumn(
        label: label,
        numeric: true,
        cell: (operation) {
          final cost = value(operation);
          return AgriTextCell(
            cost == 0 ? '—' : formatNumber(cost, decimals: 0),
            strong: strong,
            color: cost == 0 ? AppColors.muted : null,
          );
        },
      );
    }

    return AgriDataTable<OperationCost>(
      rows: operations,
      onOpen: _showOperationDetail,
      columns: [
        AgriTableColumn(
          label: 'Opération, montants en $moneySymbol',
          flex: 4,
          cell: (operation) => AgriNameCell(
            operation.name,
            detail: formatDateFr(operation.date),
          ),
        ),
        amount('Main-d’œuvre', (operation) => operation.laborCost),
        amount('Équipement', (operation) => operation.equipmentCost),
        amount('Carburant', (operation) => operation.fuelCost),
        amount('Intrants', (operation) => operation.intrantCost),
        amount('Total', (operation) => operation.totalCost, strong: true),
      ],
      trailingWidth: 32,
      trailing: (_) => const AgriRowChevron(),
      compact: (operation) => _CostRow(
        operation: operation,
        onTap: () => _showOperationDetail(operation),
      ),
    );
  }
}

List<CostPart> _partsOf(Iterable<OperationCost> operations) {
  double sum(double Function(OperationCost) amount) =>
      operations.fold(0, (total, operation) => total + amount(operation));
  return CostPart.of(
    inputs: sum((operation) => operation.intrantCost),
    fuel: sum((operation) => operation.fuelCost),
    equipment: sum((operation) => operation.equipmentCost),
    labor: sum((operation) => operation.laborCost),
    other: sum((operation) => operation.otherCost),
  );
}

class _CostSummaryCard extends StatelessWidget {
  const _CostSummaryCard({required this.operations});

  final List<OperationCost> operations;

  @override
  Widget build(BuildContext context) {
    final parts = _partsOf(operations);
    final total = operations.fold<double>(
      0,
      (sum, operation) => sum + operation.totalCost,
    );
    final count = operations.length;
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Coût de $count opération${count > 1 ? 's' : ''}',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                formatMoney(total, decimals: 0),
                style: AppTextStyles.figure.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 14),
              CostPartsBar(parts: parts),
              const SizedBox(height: 5),
              CostPartsLegend(parts: parts),
            ],
          ),
        ),
      ],
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({required this.operation, required this.onTap});

  final OperationCost operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          operation.name,
                          style: AppTextStyles.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatMoney(operation.totalCost, decimals: 0),
                        style: AppTextStyles.figure.copyWith(fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDateFr(operation.date),
                    style: AppTextStyles.bodySmall,
                  ),
                  const SizedBox(height: 9),
                  CostPartsBar(parts: _partsOf([operation]), height: 6),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

bool _sameParcel(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.id == b.id;
}
