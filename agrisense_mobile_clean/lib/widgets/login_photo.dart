import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import 'auth_layout.dart';
import 'parcel_plan/parcel_geometry.dart';
import 'photo_choices.dart';
import 'satellite_photo.dart';
import 'welcome/sample_farm.dart';
import 'welcome/terrain_notes.dart';
import 'welcome/terrain_view.dart';

/// Photo de la connexion : une exploitation d'exemple, telle que l'application
/// la suit. Ses champs se tracent, puis disent leur culture, leurs travaux et
/// leur marge. Survoler un champ ouvre sa fiche.
class LoginPhoto extends StatefulWidget {
  const LoginPhoto({super.key, required this.wide});

  final bool wide;

  @override
  State<LoginPhoto> createState() => _LoginPhotoState();
}

class _LoginPhotoState extends State<LoginPhoto> with PhotoTour {
  int? _hovered;

  @override
  int get tourLength => SampleTopic.values.length;

  /// Un seul tour : rien ne bouge plus pendant que l'on tape.
  @override
  int get tourEndsOn => SampleTopic.crops.index;

  void _hover(SatelliteFrame frame, Offset at) {
    final found = sampleFields.indexWhere(
      (field) => ParcelGeometry.contains(frame.outline(field), at),
    );
    final hovered = found < 0 ? null : found;
    if (hovered == _hovered) return;
    if (hovered != null) stopTour();
    setState(() => _hovered = hovered);
  }

  @override
  Widget build(BuildContext context) {
    final wide = widget.wide;
    return TerrainView(
      // Sur téléphone, le formulaire remonte sur le bas de la photo.
      creditBottom: wide ? 8 : AppSpacing.sheetRadius + 6,
      creditOnLeft: !wide,
      framing: sampleFields,
      // Sur téléphone, à droite du nom de l'application, et le plus grand
      // possible.
      zone: wide
          ? authPhotoZone
          : (AppSpacing.isPhone(context)
                ? zoneOf(0.31, 0.1, 0.985, 0.89)
                : zoneOf(0.04, 0.2, 0.96, 0.86)),
      builder: (context, frame) {
        final farm = SampleFarm(
          frame: frame,
          topic: SampleTopic.values[tourStep],
          veil: 0.6,
          reveal: true,
          focused: _hovered,
        );
        if (!wide) return farm;
        return Stack(
          fit: StackFit.expand,
          children: [
            MouseRegion(
              onHover: (event) => _hover(frame, event.localPosition),
              onExit: (_) => setState(() => _hovered = null),
              child: farm,
            ),
            if (_hovered case final index?) _FieldCard(frame, index),
            Positioned(
              left: authPanelEnd,
              right: 0,
              bottom: 28,
              child: Center(
                child: PhotoChoices(
                  labels: [for (final topic in SampleTopic.values) topic.label],
                  selected: tourStep,
                  onChanged: showStep,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Fiche d'un champ, posée sur lui.
class _FieldCard extends StatelessWidget {
  const _FieldCard(this.frame, this.index);

  static const _width = 216.0;
  static const _height = 132.0;

  final SatelliteFrame frame;
  final int index;

  @override
  Widget build(BuildContext context) {
    final parcel = sampleParcels[index];
    final center = ParcelGeometry.centroidOf(
      frame.outline(sampleFields[index]),
    );
    final size = frame.size;
    Widget line(String name, String value, Color? dot) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Text(name, style: AppTextStyles.bodySmall),
          const Spacer(),
          if (dot != null) ...[
            DecoratedBox(
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: 6),
          ],
          Text(value, style: AppTextStyles.titleSmall.copyWith(fontSize: 13)),
        ],
      ),
    );
    return Positioned(
      left: (center.dx - _width / 2).clamp(
        authPanelEnd + 12,
        math.max(authPanelEnd + 12, size.width - _width - 12),
      ),
      top: (center.dy - _height / 2).clamp(12, size.height - _height - 12),
      width: _width,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(index),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          builder: (_, shown, child) => Opacity(opacity: shown, child: child),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(parcel.crop, style: AppTextStyles.headlineSmall),
                    line(
                      'Surface',
                      formatHectares(contourAreaHa(sampleFields[index])),
                      null,
                    ),
                    line('Travaux', parcel.work, null),
                    line(
                      'Marge',
                      sampleMarginLabel(parcel),
                      sampleMarginColor(parcel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
