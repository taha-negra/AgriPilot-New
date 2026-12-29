import 'package:flutter/material.dart';

import '../models/farm_parcel.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'parcel_plan/parcel_thumbnail.dart';
import 'smart_selection_sheet.dart';
import '../models/crop_catalog.dart';

/// Parcelle affichée par la page. On passe à la voisine avec les flèches, ou on
/// choisit dans la liste.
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
    final index = parcels.indexWhere(
      (parcel) => _isSame(parcel, selectedParcel),
    );
    final hasChoice = parcels.length > 1;
    // Sur téléphone, le nom prend la place des flèches : la liste s'ouvre en
    // touchant la barre.
    final phone = AppSpacing.isPhone(context);
    final radius = BorderRadius.circular(AppSpacing.cardRadius);
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: hasChoice ? () => _choose(context) : null,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    ParcelThumbnail(points: selectedParcel.points),
                    const SizedBox(width: 12),
                    Flexible(
                      fit: phone ? FlexFit.tight : FlexFit.loose,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: AppTextStyles.bodySmall),
                          Text(
                            selectedParcel.name,
                            maxLines: phone ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    if (hasChoice) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.expand_more,
                        size: 22,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (hasChoice && !phone) ...[
            IconButton(
              tooltip: 'Parcelle précédente',
              onPressed: index > 0
                  ? () => onSelected(parcels[index - 1])
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Parcelle suivante',
              onPressed: index >= 0 && index < parcels.length - 1
                  ? () => onSelected(parcels[index + 1])
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
            const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final chosen = await showSmartSelectionSheet<FarmParcel>(
      context,
      title: 'Choisir une parcelle',
      searchHint: 'Rechercher une parcelle',
      emptyMessage: 'Aucune parcelle ne correspond à cette recherche.',
      selectedValue: parcels
          .where((parcel) => _isSame(parcel, selectedParcel))
          .firstOrNull,
      options: [
        for (final parcel in parcels)
          SmartSelectionOption(
            value: parcel,
            title: parcel.name,
            subtitle:
                [
                      parcel.details.culture ?? 'Culture non définie',
                      parcel.details.variety ?? '',
                    ]
                    .map(CropCatalog.labelOf)
                    .where((text) => text.trim().isNotEmpty)
                    .join(', '),
            leading: ParcelThumbnail(points: parcel.points),
          ),
      ],
    );
    if (chosen != null) onSelected(chosen);
  }
}

bool _isSame(FarmParcel a, FarmParcel b) =>
    a.backendId != null && b.backendId != null
    ? a.backendId == b.backendId
    : a.id == b.id;
