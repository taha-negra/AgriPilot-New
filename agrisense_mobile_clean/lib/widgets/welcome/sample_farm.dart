import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../satellite_photo.dart';
import 'terrain_notes.dart';
import 'terrain_view.dart';

/// Ce que l'exploitation d'exemple montre sur ses champs.
enum SampleTopic {
  areas('Surfaces'),
  crops('Cultures'),
  works('Travaux'),
  margins('Marges');

  const SampleTopic(this.label);

  final String label;
}

/// Un champ de l'exploitation d'exemple. Il n'appartient à aucun compte.
typedef SampleParcel = ({
  String crop,
  Color cropColor,
  String work,
  bool earns,
});

/// Dans l'ordre de [sampleFields].
const sampleParcels = <SampleParcel>[
  (
    crop: 'Tomate',
    cropColor: Color(0xFFD2452E),
    work: 'Récolte faite',
    earns: true,
  ),
  (
    crop: 'Courgette',
    cropColor: Color(0xFF6F9E36),
    work: 'Traitement',
    earns: true,
  ),
  (
    crop: 'Pomme de terre',
    cropColor: Color(0xFFD49B2A),
    work: 'Irrigation',
    earns: true,
  ),
  (
    crop: 'Pomme de terre',
    cropColor: Color(0xFFD49B2A),
    work: 'Désherbage',
    earns: false,
  ),
  (
    crop: 'Oignon',
    cropColor: Color(0xFF9A4F86),
    work: 'En retard',
    earns: true,
  ),
];

Color sampleMarginColor(SampleParcel parcel) =>
    parcel.earns ? const Color(0xFF2F9E6B) : const Color(0xFFC9543F);
String sampleMarginLabel(SampleParcel parcel) =>
    parcel.earns ? 'Bénéfice' : 'Perte';

/// Les champs d'exemple, avec ce que dit [topic] écrit sur chacun.
class SampleFarm extends StatelessWidget {
  const SampleFarm({
    super.key,
    required this.frame,
    required this.topic,
    this.veil = 0.5,
    this.reveal = false,
    this.focused,
  });

  final SatelliteFrame frame;
  final SampleTopic topic;
  final double veil;

  /// À l'ouverture, trace les champs l'un après l'autre.
  final bool reveal;

  /// Champ mis en avant : les autres retournent sous le voile.
  final int? focused;

  FieldNote _noteOn(int field) {
    final parcel = sampleParcels[field];
    return switch (topic) {
      SampleTopic.areas => (
        text: formatHectares(contourAreaHa(sampleFields[field])),
        tint: null,
        chip: false,
      ),
      SampleTopic.crops => (
        text: parcel.crop,
        tint: parcel.cropColor,
        chip: true,
      ),
      SampleTopic.works => (text: parcel.work, tint: null, chip: true),
      SampleTopic.margins => (
        text: sampleMarginLabel(parcel),
        tint: sampleMarginColor(parcel),
        chip: true,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return TerrainNotes(
      outlines: [for (final field in sampleFields) frame.outline(field)],
      notes: [
        for (var field = 0; field < sampleFields.length; field += 1)
          _noteOn(field),
      ],
      veil: veil,
      reveal: reveal,
      focused: focused,
    );
  }
}

/// Ce que la photo raconte : quatre mots écrits dessus, à choisir.
class SampleTopics extends StatelessWidget {
  const SampleTopics({
    super.key,
    required this.selected,
    required this.onChanged,
    this.large = false,
  });

  final SampleTopic selected;
  final ValueChanged<SampleTopic> onChanged;
  final bool large;

  @override
  Widget build(BuildContext context) {
    const move = Duration(milliseconds: 250);
    return Material(
      type: MaterialType.transparency,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: large ? 22 : 12,
        children: [
          for (final topic in SampleTopic.values)
            Semantics(
              button: true,
              selected: topic == selected,
              child: InkWell(
                onTap: () => onChanged(topic),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: AnimatedContainer(
                    duration: move,
                    padding: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: AppColors.white.withValues(
                            alpha: topic == selected ? 1 : 0,
                          ),
                          width: 2,
                        ),
                      ),
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: move,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontSize: large ? 14 : 12,
                        height: 1.2,
                        color: AppColors.white.withValues(
                          alpha: topic == selected ? 1 : 0.72,
                        ),
                      ),
                      child: Text(topic.label),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
