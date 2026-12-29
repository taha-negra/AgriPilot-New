import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import 'sample_farm.dart';
import 'terrain_notes.dart';
import 'terrain_view.dart';

/// Ce que l'application garde sur chaque parcelle. Les éléments défilent avec
/// ce qui est écrit sur les champs ; en choisir un arrête le défilement.
class ParcelRecord extends StatefulWidget {
  const ParcelRecord({super.key, required this.wide});

  final bool wide;

  @override
  State<ParcelRecord> createState() => _ParcelRecordState();
}

class _ParcelRecordState extends State<ParcelRecord> with PhotoTour {
  static const _entries = [
    ('Sa surface', 'Calculée dès que vous fermez le contour sur la photo.'),
    (
      'Sa culture',
      'Espèce, variété, sol et irrigation, campagne après campagne.',
    ),
    (
      'Ses travaux',
      'Ce qui est fait, ce qui est prévu et ce qui a pris du retard.',
    ),
    ('Sa marge', 'Vos ventes moins vos dépenses, sans calcul à faire.'),
  ];

  @override
  int get tourLength => _entries.length;

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        'Chaque parcelle a son dossier',
        style: AppTextStyles.displayMedium.copyWith(
          fontSize: widget.wide ? 30 : 24,
        ),
      ),
    );
    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (name, text)) in _entries.indexed)
          _Choice(
            name: name,
            text: text,
            longest: [for (final (_, other) in _entries) other],
            selected: index == tourStep,
            last: index == _entries.length - 1,
            onTap: () => showStep(index),
          ),
      ],
    );
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: TerrainView(
        framing: sampleFields,
        zone: zoneOf(0.05, 0.08, 0.95, 0.92),
        builder: (_, frame) =>
            SampleFarm(frame: frame, topic: SampleTopic.values[tourStep]),
      ),
    );

    if (!widget.wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          const SizedBox(height: 20),
          SizedBox(height: 300, child: photo),
          const SizedBox(height: 16),
          choices,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [title, const SizedBox(height: 24), choices],
          ),
        ),
        const SizedBox(width: 56),
        Expanded(child: SizedBox(height: 480, child: photo)),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.name,
    required this.text,
    required this.longest,
    required this.selected,
    required this.last,
    required this.onTap,
  });

  final String name;
  final String text;

  /// Textes de tous les choix : chacun prend la hauteur du plus long, et la
  /// page ne bouge pas quand le choix change.
  final List<String> longest;
  final bool selected;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.only(top: selected ? 15 : 16, bottom: 16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 2 : 1,
              ),
              bottom: last
                  ? const BorderSide(color: AppColors.border)
                  : BorderSide.none,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: AppTextStyles.headlineMedium.copyWith(
                  fontSize: 17,
                  color: selected ? AppColors.text : AppColors.muted,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.topLeft,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Stack(
                          children: [
                            for (final other in longest)
                              if (other != text)
                                Visibility.maintain(
                                  visible: false,
                                  child: ExcludeSemantics(
                                    child: Text(
                                      other,
                                      style: AppTextStyles.bodyLarge,
                                    ),
                                  ),
                                ),
                            Text(text, style: AppTextStyles.bodyLarge),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
