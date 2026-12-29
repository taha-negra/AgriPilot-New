import 'package:flutter/material.dart';

import '../../models/farm_parcel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../parcel_plan/parcel_geometry.dart';
import 'outline_draft.dart';

/// Panneau du tracé : quoi faire maintenant, la surface, et les corrections.
class OutlinePanel extends StatelessWidget {
  const OutlinePanel({
    super.key,
    required this.draft,
    required this.title,
    this.others = const [],
    this.onAddDevicePoint,
  });

  final OutlineDraft draft;
  final String title;

  /// Autres parcelles, pour prévenir d'un recouvrement.
  final List<FarmParcel> others;

  /// Pose un coin là où se trouve l'appareil. Seulement sur téléphone.
  final VoidCallback? onAddDevicePoint;

  /// Au-delà, le recouvrement n'est plus un simple bord mal ajusté.
  static const _overlap = 0.1;

  static FarmParcel? coveredBy(OutlineDraft draft, List<FarmParcel> others) {
    if (!draft.isClosed) return null;
    final origin = draft.points.first;
    final outline = ParcelGeometry.toMeters(draft.points, origin);
    for (final other in others) {
      final area = ParcelGeometry.toMeters(other.points, origin);
      if (ParcelGeometry.overlapShare(outline, area) > _overlap ||
          ParcelGeometry.overlapShare(area, outline) > _overlap) {
        return other;
      }
    }
    return null;
  }

  String _instruction(bool touch) {
    final count = draft.length;
    if (draft.isClosed) {
      return 'Glissez un coin pour l’ajuster, ou le milieu d’un côté pour '
          'ajouter un coin.';
    }
    if (count == 0) {
      return touch
          ? 'Touchez chaque coin de la parcelle sur la carte, en suivant son bord.'
          : 'Cliquez sur chaque coin de la parcelle, en suivant son bord.';
    }
    if (count < 3) return 'Continuez jusqu’au dernier coin.';
    return touch
        ? 'Au dernier coin, touchez le premier pour fermer le contour.'
        : 'Au dernier coin, cliquez sur le premier pour fermer le contour.';
  }

  @override
  Widget build(BuildContext context) {
    final touch = MediaQuery.sizeOf(context).width < 820;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final covered = coveredBy(draft, others);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: touch
                  ? AppTextStyles.headlineMedium
                  : AppTextStyles.displayMedium,
            ),
            const SizedBox(height: 6),
            Text(_instruction(touch), style: AppTextStyles.bodyMedium),
            SizedBox(height: touch ? 10 : 20),
            Row(
              children: [
                Expanded(child: _Measures(draft: draft)),
                if (draft.canRemoveSelected)
                  IconButton(
                    tooltip: 'Supprimer ce coin',
                    onPressed: draft.removeSelected,
                    icon: const Icon(Icons.wrong_location_outlined, size: 22),
                    color: AppColors.error,
                  ),
                if (onAddDevicePoint != null && !draft.isClosed)
                  IconButton(
                    tooltip: 'Ajouter un coin à ma position',
                    onPressed: onAddDevicePoint,
                    icon: const Icon(Icons.add_location_alt_outlined, size: 22),
                  ),
                IconButton(
                  tooltip: 'Annuler la dernière action',
                  onPressed: draft.canUndo ? draft.undo : null,
                  icon: const Icon(Icons.undo, size: 22),
                ),
                IconButton(
                  tooltip: 'Recommencer le contour',
                  onPressed: draft.isEmpty ? null : draft.clear,
                  icon: const Icon(Icons.delete_outline, size: 22),
                ),
              ],
            ),
            if (draft.crossingSides.isNotEmpty)
              const _Notice(
                'Deux côtés se croisent. Déplacez un coin pour les séparer.',
                isBlocking: true,
              )
            else if (draft.isTooSmall)
              const _Notice(
                'Cette surface est trop petite pour une parcelle.',
                isBlocking: true,
              )
            else if (covered != null)
              _Notice(
                'Ce contour recouvre en partie ${covered.name}. Vérifiez la '
                'limite entre les deux.',
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _Measures extends StatelessWidget {
  const _Measures({required this.draft});

  final OutlineDraft draft;

  @override
  Widget build(BuildContext context) {
    if (draft.length < 3) {
      return Text(
        draft.isEmpty ? 'Aucun coin posé' : countLabel(draft.length, 'coin'),
        style: AppTextStyles.titleMedium,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(formatHectares(draft.areaHa), style: AppTextStyles.figure),
        Text(
          '${formatNumber(draft.perimeter, decimals: 0)}\u00a0m de contour',
          style: AppTextStyles.bodySmall,
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.isBlocking = false});

  final String text;
  final bool isBlocking;

  @override
  Widget build(BuildContext context) {
    final color = isBlocking ? AppColors.error : AppColors.warning;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isBlocking ? AppColors.errorLight : AppColors.warningLight,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              text,
              style: AppTextStyles.bodyMedium.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton du tracé : ferme le contour, puis passe à la suite.
class OutlineAction extends StatelessWidget {
  const OutlineAction({
    super.key,
    required this.draft,
    required this.label,
    required this.onDone,
    this.isSaving = false,
  });

  final OutlineDraft draft;

  /// Ce que fait le bouton une fois le contour fermé.
  final String label;
  final VoidCallback onDone;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final closed = draft.isClosed;
        final VoidCallback? action = isSaving
            ? null
            : closed
            ? (draft.isValid ? onDone : null)
            : (draft.canClose ? draft.close : null);
        return FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: isSaving
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(closed ? label : 'Fermer le contour'),
        );
      },
    );
  }
}
