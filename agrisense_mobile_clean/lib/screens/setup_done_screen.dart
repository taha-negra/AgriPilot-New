import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/crop_catalog.dart';
import '../models/farm_parcel.dart';
import '../navigation/main_navigation_screen.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/crop_colors.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../widgets/satellite_photo.dart';
import '../widgets/welcome/terrain_notes.dart';
import '../widgets/welcome/terrain_view.dart';
import '../widgets/agri_fade.dart';

/// Fin de l'inscription : la ferme vue du ciel, avec ses vraies parcelles.
class SetupDoneScreen extends StatelessWidget {
  const SetupDoneScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcels,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final List<FarmParcel> parcels;

  void _enter(BuildContext context) {
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      AgriFadeRoute<void>(
        MainNavigationScreen(user: user, exploitation: exploitation),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    final area = parcels.fold<double>(0, (sum, parcel) => sum + parcel.areaHa);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Votre exploitation est\u00a0prête',
            style: AppTextStyles.displayMedium.copyWith(
              color: AppColors.white,
              fontSize: wide ? 34 : 26,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${countLabel(parcels.length, 'parcelle')} et ${formatHectares(area)} '
          'enregistrés. Prochaine étape : planifier la campagne de chaque '
          'parcelle.',
          style: AppTextStyles.bodyLarge.copyWith(color: AppColors.white),
        ),
        const SizedBox(height: 22),
        FilledButton(
          autofocus: true,
          onPressed: () => _enter(context),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.primary,
            minimumSize: Size(wide ? 220 : double.infinity, 50),
          ),
          child: const Text('Ouvrir mon exploitation'),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.veil,
      body: Stack(
        fit: StackFit.expand,
        children: [
          TerrainView(
            framing: [for (final parcel in parcels) parcel.points],
            zone: wide
                ? zoneOf(0.44, 0.14, 0.94, 0.86)
                : zoneOf(0.1, 0.1, 0.9, 0.54),
            builder: (_, frame) => _FarmTour(frame: frame, parcels: parcels),
          ),
          SafeArea(
            child: Align(
              alignment: wide ? Alignment.centerLeft : Alignment.bottomCenter,
              child: Padding(
                padding: wide
                    ? const EdgeInsets.only(left: 56)
                    : const EdgeInsets.fromLTRB(20, 0, 20, 36),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 420 : 480),
                  child: summary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Les parcelles s'éclairent l'une après l'autre, dans leur ordre d'ajout, puis
/// disent ce que l'application sait déjà d'elles.
class _FarmTour extends StatefulWidget {
  const _FarmTour({required this.frame, required this.parcels});

  final SatelliteFrame frame;
  final List<FarmParcel> parcels;

  @override
  State<_FarmTour> createState() => _FarmTourState();
}

class _FarmTourState extends State<_FarmTour> with PhotoTour {
  static FieldNote _crop(FarmParcel parcel) {
    final crop = parcel.details.culture;
    return (
      text: crop == null ? parcel.name : CropCatalog.labelOf(crop),
      tint: crop == null ? null : CropColors.of(crop).color,
      chip: true,
    );
  }

  static FieldNote _area(FarmParcel parcel) =>
      (text: formatHectares(parcel.areaHa), tint: null, chip: false);

  static FieldNote _name(FarmParcel parcel) =>
      (text: shortParcelName(parcel.name), tint: null, chip: true);

  static const _notes = [_crop, _area, _name];

  @override
  int get tourLength => _notes.length;

  @override
  Widget build(BuildContext context) {
    final parcels = widget.parcels;
    final compact = MediaQuery.sizeOf(context).width < 600;
    // Trop d'étiquettes se recouvriraient.
    final written = parcels.length <= (compact ? 4 : 10);
    return TerrainNotes(
      outlines: [
        for (final parcel in parcels) widget.frame.outline(parcel.points),
      ],
      notes: [
        for (final parcel in parcels)
          written
              ? _notes[tourStep](parcel)
              : (text: '', tint: null, chip: true),
      ],
      veil: 0.66,
      reveal: true,
    );
  }
}
