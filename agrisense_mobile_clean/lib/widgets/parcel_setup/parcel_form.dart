import 'package:flutter/material.dart';

import '../../models/crop_catalog.dart';
import '../../models/farm_parcel.dart';
import '../../theme/app_text_styles.dart';
import 'crop_picker.dart';
import '../agri_form.dart';
import '../edit_scope.dart';

/// Culture et variété déjà présentes sur l'exploitation.
typedef GrownCrop = ({String crop, String variety});

/// Réponses d'une parcelle. Rien n'est coché d'avance : une réponse affichée a
/// toujours été donnée par quelqu'un.
class ParcelFormController extends ChangeNotifier {
  ParcelFormController({
    required String name,
    ParcelDetails details = const ParcelDetails(),
    Iterable<String> takenNames = const [],
    this.grownCrops = const [],
    this.reusedFrom,
  }) : name = TextEditingController(text: name),
       _kept = details,
       _taken = takenNames.map(CropCatalog.searchKey).toSet(),
       _crop = _clean(details.culture),
       _soil = _clean(details.soilType),
       _irrigation = _clean(details.irrigationMethod),
       _previousCrop = _clean(details.previousCrop) {
    final variety = _clean(details.variety);
    if (variety != null) {
      _variety = _known(_crop, variety);
      _isOtherVariety = _variety == null;
      if (_isOtherVariety) otherVariety.text = variety;
    }
    _initial = _answers;
    this.name.addListener(notifyListeners);
    otherVariety.addListener(notifyListeners);
  }

  /// Ce qui est enregistré sans être demandé ici doit être conservé.
  final ParcelDetails _kept;

  /// Noms des autres parcelles : deux parcelles ne portent pas le même.
  final Set<String> _taken;
  final List<GrownCrop> grownCrops;

  /// Parcelle dont le sol et l'irrigation ont été repris.
  final String? reusedFrom;

  final TextEditingController name;
  final otherVariety = TextEditingController();

  String? _crop;
  String? _variety;
  bool _isOtherVariety = false;
  String? _soil;
  String? _irrigation;
  String? _previousCrop;
  bool _showProblems = false;
  late final List<String?> _initial;

  String? get crop => _crop;
  String? get variety => _isOtherVariety ? _clean(otherVariety.text) : _variety;
  bool get isOtherVariety => _isOtherVariety;
  String? get soil => _soil;
  String? get irrigation => _irrigation;
  String? get previousCrop => _previousCrop;

  List<String?> get _answers => [
    name.text.trim(),
    _crop,
    variety,
    _soil,
    _irrigation,
    _previousCrop,
  ];

  bool get isChanged {
    final now = _answers;
    return [
      for (var i = 0; i < now.length; i += 1) now[i] != _initial[i],
    ].contains(true);
  }

  static String? _clean(String? text) {
    final value = text?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  /// La variété telle que la liste l'écrit, sans regarder les accents : « Désirée »
  /// et « Desiree » sont la même.
  static String? _known(String? crop, String variety) {
    final key = CropCatalog.searchKey(variety);
    return CropCatalog.varietiesOf(
      crop,
    ).where((known) => CropCatalog.searchKey(known) == key).firstOrNull;
  }

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  void chooseCrop(String crop) => _set(() {
    if (crop == _crop) return;
    _crop = crop;
    _variety = null;
    otherVariety.clear();
    _isOtherVariety = CropCatalog.varietiesOf(crop).isEmpty;
  });

  void chooseGrown(GrownCrop grown) => _set(() {
    _crop = grown.crop;
    _variety = _known(grown.crop, grown.variety);
    _isOtherVariety = _variety == null;
    otherVariety.text = _isOtherVariety ? grown.variety : '';
  });

  void chooseVariety(String variety) => _set(() {
    _isOtherVariety = false;
    _variety = variety;
  });

  void chooseOtherVariety() => _set(() {
    _isOtherVariety = true;
    _variety = null;
  });

  /// Toucher un choix facultatif déjà coché le retire.
  void chooseSoil(String soil) =>
      _set(() => _soil = soil == _soil ? null : soil);
  void chooseIrrigation(String method) => _set(() => _irrigation = method);
  void choosePreviousCrop(String? crop) => _set(() => _previousCrop = crop);

  String? get nameProblem {
    if (!_showProblems) return null;
    final text = name.text.trim();
    if (text.isEmpty) return 'Donnez un nom à la parcelle';
    if (text.length > 150) return 'Choisissez un nom plus court';
    return _taken.contains(CropCatalog.searchKey(text))
        ? 'Une autre parcelle porte déjà ce nom'
        : null;
  }

  String? get cropProblem =>
      _showProblems && _crop == null ? 'Choisissez la culture' : null;
  String? get varietyProblem =>
      _showProblems && _crop != null && variety == null
      ? 'Indiquez la variété'
      : null;
  String? get irrigationProblem =>
      _showProblems && _irrigation == null ? 'Choisissez l’irrigation' : null;

  /// Culture et variété seules, ou `null` après avoir signalé ce qui manque.
  GrownCrop? submitCrop() {
    _set(() => _showProblems = true);
    final crop = _crop;
    final variety = this.variety;
    if (crop == null || variety == null) return null;
    return (crop: crop, variety: variety);
  }

  /// Réponses complètes, ou `null` après avoir signalé ce qui manque.
  ({String name, ParcelDetails details})? submit() {
    _set(() => _showProblems = true);
    if ([
      nameProblem,
      cropProblem,
      varietyProblem,
      irrigationProblem,
    ].any((problem) => problem != null)) {
      return null;
    }
    return (
      name: name.text.trim(),
      details: ParcelDetails(
        culture: _crop,
        variety: variety,
        soilType: _soil,
        irrigationMethod: _irrigation,
        previousCrop: _previousCrop,
        sameCultureTreatment: _kept.sameCultureTreatment,
        sameCultureGroupCode: _kept.sameCultureGroupCode,
      ),
    );
  }

  @override
  void dispose() {
    name.dispose();
    otherVariety.dispose();
    super.dispose();
  }
}

/// Questions sur une parcelle, dans l'ordre où l'on y répond.
class ParcelForm extends StatelessWidget {
  const ParcelForm({super.key, required this.controller});

  final ParcelFormController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 22,
          children: [
            AgriField(
              label: 'Nom de la parcelle',
              error: controller.nameProblem,
              child: TextField(
                controller: controller.name,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                style: AppTextStyles.titleSmall,
                decoration: InputDecoration(
                  // Le message est écrit sous la question ; ici, le contour
                  // seul change de couleur.
                  error: controller.nameProblem == null
                      ? null
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            CropFields(controller: controller),
            AgriField(
              label: 'Irrigation',
              isGroup: true,
              error: controller.irrigationProblem,
              child: _wrapped(
                _options(
                  CropCatalog.irrigations,
                  controller.irrigation,
                  controller.chooseIrrigation,
                ),
              ),
            ),
            AgriField(
              label: 'Type de sol',
              isGroup: true,
              optional: true,
              helper: controller.reusedFrom == null
                  ? null
                  : 'Irrigation et sol repris de ${controller.reusedFrom}.',
              child: _wrapped(
                _options(
                  CropCatalog.soils,
                  controller.soil,
                  controller.chooseSoil,
                ),
              ),
            ),
            AgriSelect<String>(
              label: 'Culture précédente',
              value: controller.previousCrop,
              optional: true,
              helper: 'Sert aux alertes de rotation dans la planification.',
              emptyLabel: 'Non précisée',
              options: {
                for (final crop in {
                  ...CropCatalog.previousCrops,
                  ?controller.previousCrop,
                })
                  crop: CropCatalog.labelOf(crop),
              },
              onChanged: controller.choosePreviousCrop,
            ),
          ],
        );
      },
    );
  }

  static Widget _wrapped(List<Widget> choices) =>
      Wrap(spacing: 8, runSpacing: 8, children: choices);

  /// Une réponse enregistrée hors de la liste reste proposée telle quelle.
  static List<Widget> _options(
    Map<String, String> known,
    String? value,
    ValueChanged<String> onChanged,
  ) {
    final key = value == null ? null : CropCatalog.searchKey(value);
    final isListed = known.keys.any(
      (choice) => CropCatalog.searchKey(choice) == key,
    );
    return [
      for (final MapEntry(key: choice, value: label) in known.entries)
        AgriChoice(
          label: label,
          isSelected: CropCatalog.searchKey(choice) == key,
          onTap: () => onChanged(choice),
        ),
      if (value != null && !isListed)
        AgriChoice(
          label: CropCatalog.labelOf(value),
          isSelected: true,
          onTap: () => onChanged(value),
        ),
    ];
  }
}

/// Culture, puis variété quand la culture est choisie.
class CropFields extends StatelessWidget {
  const CropFields({super.key, required this.controller});

  final ParcelFormController controller;

  Future<void> _pickCrop(BuildContext context) async {
    final crop = await pickCrop(
      context,
      selected: controller.crop,
      alreadyGrown: {
        for (final grown in controller.grownCrops) grown.crop,
      }.toList(),
    );
    if (crop == null || !context.mounted) return;
    EditScope.mark(context);
    controller.chooseCrop(crop);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final crop = controller.crop;
        final varieties = CropCatalog.varietiesOf(crop);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 22,
          children: [
            AgriField(
              label: 'Culture',
              isGroup: true,
              error: controller.cropProblem,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (controller.grownCrops.isNotEmpty)
                    ParcelForm._wrapped([
                      for (final grown in controller.grownCrops)
                        AgriChoice(
                          label:
                              '${CropCatalog.labelOf(grown.crop)}, '
                              '${CropCatalog.labelOf(grown.variety)}',
                          isSelected:
                              crop == grown.crop &&
                              controller.variety == grown.variety,
                          onTap: () => controller.chooseGrown(grown),
                        ),
                    ]),
                  AgriPickBox(
                    value: crop == null ? null : CropCatalog.labelOf(crop),
                    hint: 'Choisir la culture',
                    leading: crop == null ? null : CropSwatch(crop: crop),
                    hasError: controller.cropProblem != null,
                    onTap: () => _pickCrop(context),
                  ),
                ],
              ),
            ),
            if (crop != null)
              AgriField(
                label: 'Variété',
                isGroup: true,
                error: controller.varietyProblem,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    if (varieties.isNotEmpty)
                      ParcelForm._wrapped([
                        for (final variety in varieties)
                          AgriChoice(
                            label: CropCatalog.labelOf(variety),
                            isSelected:
                                !controller.isOtherVariety &&
                                controller.variety == variety,
                            onTap: () => controller.chooseVariety(variety),
                          ),
                        AgriChoice(
                          label: 'Autre',
                          isSelected: controller.isOtherVariety,
                          onTap: controller.chooseOtherVariety,
                        ),
                      ]),
                    if (controller.isOtherVariety)
                      TextField(
                        controller: controller.otherVariety,
                        textCapitalization: TextCapitalization.sentences,
                        style: AppTextStyles.titleSmall,
                        decoration: const InputDecoration(
                          hintText: 'Nom de la variété',
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
