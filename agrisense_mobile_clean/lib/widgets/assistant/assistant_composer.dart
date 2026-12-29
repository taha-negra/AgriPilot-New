import 'package:flutter/material.dart';

import '../../models/farm_parcel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../parcel_plan/parcel_thumbnail.dart';
import '../smart_selection_sheet.dart';

/// Zone de saisie : à quoi se rapporte la question, puis la question.
class AssistantComposer extends StatelessWidget {
  const AssistantComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.parcels,
    required this.parcel,
    required this.onParcelChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final List<FarmParcel> parcels;

  /// Parcelle visée, ou `null` pour toute la ferme.
  final FarmParcel? parcel;
  final ValueChanged<FarmParcel?> onParcelChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (parcels.isNotEmpty) ...[
          _ScopeButton(
            parcel: parcel,
            onTap: () => _chooseScope(context),
            onClear: () => onParcelChanged(null),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: 1,
                maxLines: 5,
                // Entrée envoie la question, au clavier comme au téléphone.
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onEditingComplete: () {},
                onSubmitted: (_) => onSend(),
                style: AppTextStyles.bodyLarge.copyWith(color: AppColors.text),
                decoration: InputDecoration(
                  hintText: parcel == null
                      ? 'Posez votre question'
                      : 'Votre question sur cette parcelle',
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) {
                final ready = !sending && value.text.trim().isNotEmpty;
                return SizedBox(
                  width: 50,
                  height: 50,
                  child: IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: ready ? onSend : null,
                    style: IconButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.buttonRadius,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _chooseScope(BuildContext context) async {
    const wholeFarm = '';
    final id = await showSmartSelectionSheet<String>(
      context,
      title: 'Votre question concerne',
      searchHint: 'Rechercher une parcelle',
      selectedValue: parcel?.id ?? wholeFarm,
      options: [
        const SmartSelectionOption(
          value: wholeFarm,
          title: 'Toute la ferme',
          leading: SizedBox(
            width: 40,
            child: Icon(Icons.map_outlined, color: AppColors.primary),
          ),
        ),
        for (final parcel in parcels)
          SmartSelectionOption(
            value: parcel.id,
            title: parcel.name,
            subtitle: parcel.details.culture ?? 'Culture non définie',
            leading: ParcelThumbnail(points: parcel.points),
          ),
      ],
    );
    if (id == null) return;
    onParcelChanged(parcels.where((parcel) => parcel.id == id).firstOrNull);
  }
}

class _ScopeButton extends StatelessWidget {
  const _ScopeButton({
    required this.parcel,
    required this.onTap,
    required this.onClear,
  });

  final FarmParcel? parcel;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final chosen = parcel;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Tooltip(
            message: 'Choisir la parcelle concernée',
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (chosen == null)
                        const Icon(
                          Icons.map_outlined,
                          size: 20,
                          color: AppColors.primary,
                        )
                      else
                        ParcelThumbnail(points: chosen.points, size: 26),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          chosen?.name ?? 'Toute la ferme',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: AppColors.primaryDark,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (chosen != null)
          IconButton(
            tooltip: 'Revenir à toute la ferme',
            onPressed: onClear,
            icon: const Icon(Icons.close, size: 18, color: AppColors.muted),
          ),
      ],
    );
  }
}
