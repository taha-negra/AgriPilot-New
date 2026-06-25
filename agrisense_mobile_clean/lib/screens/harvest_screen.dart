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

class HarvestScreen extends StatefulWidget {
  const HarvestScreen({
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
  State<HarvestScreen> createState() => _HarvestScreenState();
}

class _HarvestScreenState extends State<HarvestScreen> {
  final _api = RecolteApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  late FarmParcel _selectedParcel;
  List<Harvest> _harvests = const [];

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
    _loadHarvests();
  }

  Future<void> _loadHarvests() async {
    final parcelId = _parcelId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Cette parcelle doit être enregistrée pour voir ses récoltes.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _api.findByParcel(parcelId);
      if (!mounted) return;
      setState(() {
        _harvests = rows;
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
        _error = 'Chargement des récoltes impossible.';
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
              title: 'Récoltes',
              showBack: true,
              onBack: () => Navigator.of(context).maybePop(),
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadHarvests,
                color: AppColors.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    ParcelSelectorBar(
                      parcels: _availableParcels,
                      selectedParcel: _selectedParcel,
                      label: 'Récoltes par parcelle',
                      onSelected: (parcel) {
                        setState(() => _selectedParcel = parcel);
                        _loadHarvests();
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
                      _HarvestMessageCard(message: _error!)
                    else if (_harvests.isEmpty)
                      const _EmptyHarvestsCard()
                    else
                      for (final harvest in _harvests) ...[
                        _HarvestCard(harvest: harvest),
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

class _HarvestCard extends StatelessWidget {
  const _HarvestCard({required this.harvest});

  final Harvest harvest;

  @override
  Widget build(BuildContext context) {
    final lotNumber = harvest.lotNumber;
    final remaining = harvest.remainingQuantity;
    final status = harvest.lotStatus;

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
                  color: AppColors.wheatLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.agriculture_outlined,
                  color: AppColors.wheat,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      harvest.culture,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (harvest.variety != null)
                      Text(
                        harvest.variety!,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                formatDateFr(harvest.date),
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _InfoItem(
                  label: 'Quantité récoltée',
                  value:
                      '${formatNumber(harvest.quantity, decimals: 2)} ${harvest.unit}',
                ),
              ),
              if (lotNumber != null)
                Expanded(
                  child: _InfoItem(label: 'Lot', value: lotNumber),
                ),
            ],
          ),
          if (remaining != null && status != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _statusBgColor(status),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _statusColor(status),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${_statusLabel(status)} · ${formatNumber(remaining, decimals: 2)} ${harvest.unit} rest.',
                    style: TextStyle(
                      color: _statusColor(status),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (harvest.harvestMode != null || harvest.quality != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (harvest.harvestMode != null)
                  _Tag(text: harvest.harvestMode!),
                if (harvest.quality != null) _Tag(text: harvest.quality!),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'disponible':
        return 'Disponible';
      case 'partiellement_vendu':
        return 'Partiellement vendu';
      case 'epuise':
        return 'Épuisé';
      default:
        return status;
    }
  }

  static Color _statusColor(String status) {
    switch (status) {
      case 'disponible':
        return AppColors.success;
      case 'partiellement_vendu':
        return AppColors.warning;
      case 'epuise':
        return AppColors.error;
      default:
        return AppColors.muted;
    }
  }

  static Color _statusBgColor(String status) {
    switch (status) {
      case 'disponible':
        return AppColors.successLight;
      case 'partiellement_vendu':
        return AppColors.warningLight;
      case 'epuise':
        return AppColors.errorLight;
      default:
        return AppColors.surface;
    }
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
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyHarvestsCard extends StatelessWidget {
  const _EmptyHarvestsCard();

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
        icon: Icons.agriculture_outlined,
        title: "Aucune récolte enregistrée pour cette parcelle.",
        subtitle:
            "Enregistrez une opération de type 'Recolte' pour créer automatiquement une récolte et un lot.",
      ),
    );
  }
}

class _HarvestMessageCard extends StatelessWidget {
  const _HarvestMessageCard({required this.message});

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
