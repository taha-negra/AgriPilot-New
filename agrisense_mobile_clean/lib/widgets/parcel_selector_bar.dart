import 'package:flutter/material.dart';

import '../models/farm_parcel.dart';
import '../theme/app_colors.dart';
import 'search_field.dart';

class ParcelSelectorBar extends StatelessWidget {
  const ParcelSelectorBar({
    super.key,
    required this.parcels,
    required this.selectedParcel,
    required this.onSelected,
    this.label = 'Parcelle',
  });

  final List<FarmParcel> parcels;
  final FarmParcel selectedParcel;
  final ValueChanged<FarmParcel> onSelected;
  final String label;

  @override
  Widget build(BuildContext context) {
    final currentIndex = _parcelIndex(parcels, selectedParcel);
    final canMovePrevious = parcels.length > 1 && currentIndex > 0;
    final canMoveNext =
        parcels.length > 1 &&
        currentIndex >= 0 &&
        currentIndex < parcels.length - 1;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: parcels.length <= 1 ? null : () => _showPicker(context),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.map_outlined,
                          color: AppColors.primaryDark,
                          size: 21,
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
                                color: AppColors.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedParcel.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (parcels.length > 1) ...[
              const SizedBox(width: 4),
              _ParcelStepButton(
                icon: Icons.chevron_left_rounded,
                enabled: canMovePrevious,
                tooltip: 'Parcelle précédente',
                onTap: () => onSelected(parcels[currentIndex - 1]),
              ),
              _ParcelStepButton(
                icon: Icons.chevron_right_rounded,
                enabled: canMoveNext,
                tooltip: 'Parcelle suivante',
                onTap: () => onSelected(parcels[currentIndex + 1]),
              ),
              IconButton(
                onPressed: () => _showPicker(context),
                tooltip: 'Choisir dans la liste',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.primaryDark,
                  size: 22,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showPicker(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _ParcelPickerSheet(
        parcels: parcels,
        selectedParcel: selectedParcel,
        onSelected: onSelected,
      ),
    );
  }
}

class _ParcelStepButton extends StatelessWidget {
  const _ParcelStepButton({
    required this.icon,
    required this.enabled,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: enabled ? onTap : null,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        padding: EdgeInsets.zero,
        icon: Icon(
          icon,
          size: 21,
          color: enabled ? AppColors.primaryDark : AppColors.disabled,
        ),
      ),
    );
  }
}

class _ParcelPickerSheet extends StatefulWidget {
  const _ParcelPickerSheet({
    required this.parcels,
    required this.selectedParcel,
    required this.onSelected,
  });

  final List<FarmParcel> parcels;
  final FarmParcel selectedParcel;
  final ValueChanged<FarmParcel> onSelected;

  @override
  State<_ParcelPickerSheet> createState() => _ParcelPickerSheetState();
}

class _ParcelPickerSheetState extends State<_ParcelPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<FarmParcel> get _filtered {
    return widget.parcels.where((parcel) {
      final text = [
        parcel.name,
        parcel.details.culture ?? '',
        parcel.details.variety ?? '',
      ].join(' ').toLowerCase();
      return text.contains(_query.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: SizedBox(
                width: 42,
                child: Divider(thickness: 4, color: AppColors.border),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Choisir une parcelle',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            SearchField(
              controller: _searchController,
              hintText: 'Rechercher une parcelle...',
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: filtered.isEmpty
                  ? const _EmptyParcelSearchResult()
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final parcel = filtered[index];
                        final isSelected = _sameParcel(
                          parcel,
                          widget.selectedParcel,
                        );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            isSelected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.muted,
                          ),
                          title: Text(
                            parcel.name,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            [
                              parcel.details.culture ?? 'Culture non définie',
                              if ((parcel.details.variety ?? '')
                                  .trim()
                                  .isNotEmpty)
                                parcel.details.variety,
                            ].join(' - '),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onSelected(parcel);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  bool _sameParcel(FarmParcel a, FarmParcel b) => _sameParcelRef(a, b);
}

int _parcelIndex(List<FarmParcel> parcels, FarmParcel selectedParcel) {
  return parcels.indexWhere((parcel) => _sameParcelRef(parcel, selectedParcel));
}

bool _sameParcelRef(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.id == b.id;
}

class _EmptyParcelSearchResult extends StatelessWidget {
  const _EmptyParcelSearchResult();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 22),
      child: Center(
        child: Text(
          'Aucune parcelle ne correspond a cette recherche.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
