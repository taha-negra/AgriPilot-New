import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/recolte_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/parcel_selector_bar.dart';
import '../widgets/profile_icon_button.dart';

class HarvestStockScreen extends StatefulWidget {
  const HarvestStockScreen({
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
  State<HarvestStockScreen> createState() => _HarvestStockScreenState();
}

class _HarvestStockScreenState extends State<HarvestStockScreen> {
  final _api = RecolteApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  late FarmParcel _selectedParcel;
  List<HarvestLot> _lots = const [];
  String? _statusFilter;

  List<FarmParcel> get _availableParcels {
    final parcels = [...widget.availableParcels];
    if (!parcels.any((parcel) => _sameParcel(parcel, widget.parcel))) {
      parcels.insert(0, widget.parcel);
    }
    return parcels;
  }

  int? get _parcelId => _selectedParcel.backendId;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _selectedParcel = widget.parcel;
    _loadLots();
  }

  Future<void> _loadLots() async {
    final parcelId = _parcelId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Cette parcelle doit être enregistrée pour voir son stock.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.findLotsByParcel(parcelId);
      if (!mounted) return;
      setState(() {
        _lots = rows;
        _isLoading = false;
      });
    } on RecolteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement du stock impossible.';
        _isLoading = false;
      });
    }
  }

  List<HarvestLot> get _filteredLots {
    if (_statusFilter == null) return _lots;
    return _lots.where((l) => l.status == _statusFilter).toList();
  }

  double get _totalInitialQuantity {
    return _lots.fold(0.0, (sum, l) => sum + l.initialQuantity);
  }

  double get _totalRemainingQuantity {
    return _lots.fold(0.0, (sum, l) => sum + l.remainingQuantity);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredLots;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Stock de récolte',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadLots,
                color: AppColors.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    ParcelSelectorBar(
                      parcels: _availableParcels,
                      selectedParcel: _selectedParcel,
                      label: 'Stock par parcelle',
                      onSelected: (parcel) {
                        setState(() => _selectedParcel = parcel);
                        _loadLots();
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_lots.isNotEmpty) ...[
                      _StockSummaryCard(
                        totalInitial: _totalInitialQuantity,
                        totalRemaining: _totalRemainingQuantity,
                        unit: _lots.first.unit,
                        lotCount: _lots.length,
                      ),
                      const SizedBox(height: 12),
                      _StatusFilterBar(
                        selected: _statusFilter,
                        onChanged: (value) =>
                            setState(() => _statusFilter = value),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(30),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_error != null)
                      _StockMessageCard(message: _error!)
                    else if (filtered.isEmpty)
                      const _EmptyStockCard()
                    else
                      for (final lot in filtered) ...[
                        _LotCard(lot: lot),
                        const SizedBox(height: 10),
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

class _StockSummaryCard extends StatelessWidget {
  const _StockSummaryCard({
    required this.totalInitial,
    required this.totalRemaining,
    required this.unit,
    required this.lotCount,
  });

  final double totalInitial;
  final double totalRemaining;
  final String unit;
  final int lotCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Synthèse du stock',
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SummaryItem(label: 'Lots', value: '$lotCount'),
              ),
              Expanded(
                child: _SummaryItem(
                  label: 'Qté initiale',
                  value: '${formatNumber(totalInitial, decimals: 2)} $unit',
                ),
              ),
              Expanded(
                child: _SummaryItem(
                  label: 'Qté restante',
                  value: '${formatNumber(totalRemaining, decimals: 2)} $unit',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: totalInitial > 0 ? totalRemaining / totalInitial : 0,
              backgroundColor: AppColors.border,
              color: AppColors.primary,
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<String?> onChanged;

  static const _filters = [
    (null, 'Tous'),
    ('disponible', 'Disponible'),
    ('partiellement_vendu', 'Partiel'),
    ('epuise', 'Épuisé'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label) in _filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: selected == value,
                onSelected: (_) => onChanged(value),
                selectedColor: AppColors.primaryLight,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: selected == value
                      ? AppColors.primaryDark
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: selected == value
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
            ),
        ],
      ),
    );
  }
}

class _LotCard extends StatelessWidget {
  const _LotCard({required this.lot});

  final HarvestLot lot;

  @override
  Widget build(BuildContext context) {
    final progress = lot.initialQuantity > 0
        ? lot.remainingQuantity / lot.initialQuantity
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.earthLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.earth,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lot.lotNumber,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      lot.culture,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (lot.parcelName != null)
                      Text(
                        'Parcelle source : ${lot.parcelName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: lot.statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  lot.statusLabel,
                  style: TextStyle(
                    color: lot.statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InfoItem(
                  label: 'Initial',
                  value:
                      '${formatNumber(lot.initialQuantity, decimals: 2)} ${lot.unit}',
                ),
              ),
              Expanded(
                child: _InfoItem(
                  label: 'Restant',
                  value:
                      '${formatNumber(lot.remainingQuantity, decimals: 2)} ${lot.unit}',
                ),
              ),
              Expanded(
                child: _InfoItem(
                  label: 'Vendu',
                  value:
                      '${formatNumber(lot.initialQuantity - lot.remainingQuantity, decimals: 2)} ${lot.unit}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppColors.border,
              color: lot.statusColor,
              minHeight: 5,
            ),
          ),
          if (lot.storageLocation != null || lot.quality != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (lot.quality != null)
                  _Tag(icon: Icons.star_outline, text: lot.quality!),
                if (lot.storageLocation != null)
                  _Tag(
                    icon: Icons.warehouse_outlined,
                    text: lot.storageLocation!,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.label, required this.value});

  final String label;
  final String value;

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
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.muted),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStockCard extends StatelessWidget {
  const _EmptyStockCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE9E3)),
      ),
      child: const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: "Aucun lot de récolte en stock.",
        subtitle:
            "Enregistrez une opération de type 'Recolte' pour créer automatiquement un lot.",
      ),
    );
  }
}

class _StockMessageCard extends StatelessWidget {
  const _StockMessageCard({required this.message});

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
