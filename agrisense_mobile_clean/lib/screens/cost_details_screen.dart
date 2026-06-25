import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/parcel_selector_bar.dart';
import '../widgets/profile_icon_button.dart';
import 'cost_distribution_screen.dart';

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

class _CostDetailsScreenState extends State<CostDetailsScreen> {
  final _api = OperationApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  late FarmParcel _selectedParcel;
  List<OperationCost> _operations = const [];
  _SortOption _sortOption = _SortOption.dateDesc;

  List<FarmParcel> get _availableParcels {
    final parcels = [...widget.availableParcels];
    if (!parcels.any((parcel) => _sameParcel(parcel, widget.parcel))) {
      parcels.insert(0, widget.parcel);
    }
    return parcels;
  }

  int? get _parcelId => _selectedParcel.backendId;

  List<OperationCost> get _sortedOperations {
    final list = [..._operations];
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
  void initState() {
    super.initState();
    _currentUser = widget.user;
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
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.findByParcelle(parcelId, origine: 'realisation');
      if (!mounted) return;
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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CostDetailSheet(operation: operation),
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
              title: 'Détails des coûts',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadOperations,
                color: AppColors.primary,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 640;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                      children: [
                        ParcelSelectorBar(
                          parcels: _availableParcels,
                          selectedParcel: _selectedParcel,
                          label: 'Coûts par parcelle',
                          onSelected: (parcel) {
                            setState(() => _selectedParcel = parcel);
                            _loadOperations();
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_isLoading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(30),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (_error != null)
                          _CostMessageCard(message: _error!)
                        else if (_operations.isEmpty)
                          const _EmptyCostsCard()
                        else ...[
                          _CostSummaryCard(operations: _operations),
                          const SizedBox(height: 12),
                          _buildVisualisationButton(),
                          const SizedBox(height: 12),
                          _buildSortDropdown(),
                          const SizedBox(height: 12),
                          if (isWide)
                            _buildTableView(_sortedOperations)
                          else
                            _buildCardView(_sortedOperations),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualisationButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _operations.isEmpty
            ? null
            : () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CostDistributionScreen(
                      user: _currentUser,
                      operations: _operations,
                      parcel: _selectedParcel,
                    ),
                  ),
                );
              },
        icon: const Icon(Icons.analytics_outlined, size: 19),
        label: const Text('Analyser la répartition des coûts'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: const Color(0xFFD4E5DC),
          disabledForegroundColor: const Color(0xFF8BA898),
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  Widget _buildSortDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_SortOption>(
          value: _sortOption,
          isExpanded: true,
          icon: const Icon(Icons.sort, color: AppColors.primary, size: 20),
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
          dropdownColor: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          items: _SortOption.values.map((option) {
            return DropdownMenuItem<_SortOption>(
              value: option,
              child: Text(option.label),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) setState(() => _sortOption = value);
          },
        ),
      ),
    );
  }

  Widget _buildTableView(List<OperationCost> operations) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFEAF7F1)),
          dataRowMinHeight: 48,
          dataRowMaxHeight: 56,
          horizontalMargin: 16,
          columnSpacing: 16,
          border: const TableBorder(
            horizontalInside: BorderSide(color: Color(0xFFE8EDE9)),
          ),
          columns: const [
            DataColumn(label: Text('Date', style: _headerStyle)),
            DataColumn(label: Text('Opération', style: _headerStyle)),
            DataColumn(label: Text('Parcelle', style: _headerStyle)),
            DataColumn(
              label: Text('M.-O.', style: _headerStyle),
              numeric: true,
            ),
            DataColumn(
              label: Text('Équip.', style: _headerStyle),
              numeric: true,
            ),
            DataColumn(
              label: Text('Carb.', style: _headerStyle),
              numeric: true,
            ),
            DataColumn(
              label: Text('Intrants', style: _headerStyle),
              numeric: true,
            ),
            DataColumn(
              label: Text('Total', style: _headerStyle),
              numeric: true,
            ),
            DataColumn(label: Text('Action', style: _headerStyle)),
          ],
          rows: operations.map((op) {
            return DataRow(
              cells: [
                DataCell(Text(formatDateFr(op.date), style: _cellStyle)),
                DataCell(
                  Text(
                    op.name,
                    style: _cellStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DataCell(
                  Text(
                    op.parcelName ?? '-',
                    style: _cellStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DataCell(
                  Text(formatCurrencyMad(op.laborCost), style: _cellStyle),
                ),
                DataCell(
                  Text(formatCurrencyMad(op.equipmentCost), style: _cellStyle),
                ),
                DataCell(
                  Text(formatCurrencyMad(op.fuelCost), style: _cellStyle),
                ),
                DataCell(
                  Text(formatCurrencyMad(op.intrantCost), style: _cellStyle),
                ),
                DataCell(
                  Text(formatCurrencyMad(op.totalCost), style: _totalCellStyle),
                ),
                DataCell(
                  IconButton(
                    onPressed: () => _showOperationDetail(op),
                    icon: const Icon(
                      Icons.visibility_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    tooltip: 'Voir détail',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCardView(List<OperationCost> operations) {
    return Column(
      children: [
        for (final operation in operations) ...[
          _CostCard(
            operation: operation,
            onTap: () => _showOperationDetail(operation),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  static const _headerStyle = TextStyle(
    color: AppColors.primaryDark,
    fontSize: 12,
    fontWeight: FontWeight.w900,
  );
  static const _cellStyle = TextStyle(
    color: AppColors.text,
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );
  static const _totalCellStyle = TextStyle(
    color: AppColors.primaryDark,
    fontSize: 12,
    fontWeight: FontWeight.w900,
  );
}

class _CostSummaryCard extends StatelessWidget {
  const _CostSummaryCard({required this.operations});

  final List<OperationCost> operations;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Synthèse',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CostPill(
                label: 'M.-O.',
                value: operations.fold(0.0, (s, o) => s + o.laborCost),
                color: const Color(0xFF4B8F5A),
              ),
              _CostPill(
                label: 'Équip.',
                value: operations.fold(0.0, (s, o) => s + o.equipmentCost),
                color: const Color(0xFF5B7EA4),
              ),
              _CostPill(
                label: 'Carb.',
                value: operations.fold(0.0, (s, o) => s + o.fuelCost),
                color: const Color(0xFFE85D04),
              ),
              _CostPill(
                label: 'Intrants',
                value: operations.fold(0.0, (s, o) => s + o.intrantCost),
                color: const Color(0xFFB07016),
              ),
              _CostPill(
                label: 'Autres',
                value: operations.fold(0.0, (s, o) => s + o.otherCost),
                color: AppColors.muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CostPill extends StatelessWidget {
  const _CostPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            formatCurrencyMad(value),
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CostCard extends StatelessWidget {
  const _CostCard({required this.operation, required this.onTap});

  final OperationCost operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      operation.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7F1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      formatDateFr(operation.date),
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              if (operation.parcelName != null) ...[
                const SizedBox(height: 4),
                Text(
                  operation.parcelName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xFFE8EDE9)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MiniCost(
                      label: 'M.-O.',
                      value: operation.laborCost,
                    ),
                  ),
                  Expanded(
                    child: _MiniCost(
                      label: 'Équip.',
                      value: operation.equipmentCost,
                    ),
                  ),
                  Expanded(
                    child: _MiniCost(label: 'Carb.', value: operation.fuelCost),
                  ),
                  Expanded(
                    child: _MiniCost(
                      label: 'Intrants',
                      value: operation.intrantCost,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: AppColors.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatCurrencyMad(operation.totalCost),
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.visibility_outlined, size: 14),
                    label: const Text('Voir détail'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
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
      ),
    );
  }
}

class _MiniCost extends StatelessWidget {
  const _MiniCost({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          formatCurrencyMad(value),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CostDetailSheet extends StatelessWidget {
  const _CostDetailSheet({required this.operation});

  final OperationCost operation;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  operation.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 17,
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
                  formatDateFr(operation.date),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          if (operation.parcelName != null) ...[
            const SizedBox(height: 4),
            Text(
              operation.parcelName!,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFE0E5E2)),
          const SizedBox(height: 14),
          _CostLine(
            icon: Icons.people_outline,
            label: 'Main-d\'œuvre',
            value: operation.laborCost,
            color: const Color(0xFF4B8F5A),
          ),
          const SizedBox(height: 10),
          _CostLine(
            icon: Icons.agriculture_outlined,
            label: 'Équipements & matériels',
            value: operation.equipmentCost,
            color: const Color(0xFF5B7EA4),
          ),
          const SizedBox(height: 10),
          _CostLine(
            icon: Icons.local_gas_station_outlined,
            label: 'Carburant',
            value: operation.fuelCost,
            color: const Color(0xFFE85D04),
          ),
          const SizedBox(height: 10),
          _CostLine(
            icon: Icons.inventory_2_outlined,
            label: 'Intrants',
            value: operation.intrantCost,
            color: const Color(0xFFB07016),
          ),
          const SizedBox(height: 10),
          _CostLine(
            icon: Icons.more_horiz,
            label: 'Autres',
            value: operation.otherCost,
            color: AppColors.muted,
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFE0E5E2)),
          const SizedBox(height: 12),
          _CostLine(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Total',
            value: operation.totalCost,
            color: AppColors.primary,
            isTotal: true,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Fermer',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostLine extends StatelessWidget {
  const _CostLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.isTotal = false,
  });

  final IconData icon;
  final String label;
  final double value;
  final Color color;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: isTotal ? AppColors.text : AppColors.muted,
              fontSize: isTotal ? 14 : 13,
              fontWeight: isTotal ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ),
        Text(
          formatCurrencyMad(value),
          style: TextStyle(
            color: isTotal ? AppColors.primaryDark : AppColors.text,
            fontSize: isTotal ? 15 : 14,
            fontWeight: isTotal ? FontWeight.w900 : FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _EmptyCostsCard extends StatelessWidget {
  const _EmptyCostsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Aucune opération réalisée pour cette parcelle.',
        subtitle:
            'Enregistrez des opérations agricoles depuis le module Opérations pour voir leurs coûts ici.',
      ),
    );
  }
}

class _CostMessageCard extends StatelessWidget {
  const _CostMessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4B45E)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFF9B6500)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFF6D4700),
                fontSize: 12,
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

bool _sameParcel(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.id == b.id;
}
