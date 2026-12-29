import 'package:flutter/material.dart';

import '../../models/crop_catalog.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/crop_colors.dart';

/// Demande une culture : liste par famille, recherche, ou nom libre. Fenêtre au
/// centre sur ordinateur, feuille qui monte du bas sur téléphone.
Future<String?> pickCrop(
  BuildContext context, {
  String? selected,
  List<String> alreadyGrown = const [],
}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  if (wide) {
    return showDialog<String>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 440,
          height: 560,
          child: _CropList(
            selected: selected,
            alreadyGrown: alreadyGrown,
            autofocus: true,
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: _CropList(
          selected: selected,
          alreadyGrown: alreadyGrown,
          autofocus: false,
        ),
      ),
    ),
  );
}

class _CropList extends StatefulWidget {
  const _CropList({
    required this.selected,
    required this.alreadyGrown,
    required this.autofocus,
  });

  final String? selected;
  final List<String> alreadyGrown;

  /// Sur téléphone, le clavier cacherait la liste.
  final bool autofocus;

  @override
  State<_CropList> createState() => _CropListState();
}

class _CropListState extends State<_CropList> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _choose(String crop) => Navigator.of(context).pop(crop);

  /// Titres de famille et cultures, dans l'ordre d'affichage.
  List<({String text, bool isTitle})> get _rows {
    final query = CropCatalog.searchKey(_search.text);
    final groups = {
      if (widget.alreadyGrown.isNotEmpty)
        'Déjà sur l’exploitation': widget.alreadyGrown,
      for (final family in CropCatalog.families.entries)
        family.key: family.value.keys.toList(),
    };
    if (query.isEmpty) {
      return [
        for (final group in groups.entries) ...[
          (text: group.key, isTitle: true),
          for (final crop in group.value) (text: crop, isTitle: false),
        ],
      ];
    }
    final found = {
      for (final crop in groups.values.expand((crops) => crops))
        if (CropCatalog.searchKey(crop).contains(query)) crop,
    }.toList();
    // Les noms qui commencent par la recherche passent devant.
    int rank(String crop) =>
        CropCatalog.searchKey(crop).startsWith(query) ? 0 : 1;
    found.sort((a, b) {
      final order = rank(a).compareTo(rank(b));
      return order != 0 ? order : a.compareTo(b);
    });
    return [for (final crop in found) (text: crop, isTitle: false)];
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final typed = CropCatalog.storedNameOf(_search.text);
    final isKnown = rows.any(
      (row) => !row.isTitle && CropCatalog.searchKey(row.text) == _key(typed),
    );
    final proposal = typed.isEmpty || isKnown ? null : typed;

    return Material(
      color: AppColors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, widget.autofocus ? 20 : 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                const Text('Quelle culture ?', style: AppTextStyles.titleLarge),
                TextField(
                  controller: _search,
                  autofocus: widget.autofocus,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    final first = rows.where((row) => !row.isTitle).firstOrNull;
                    if (proposal != null && first == null) _choose(proposal);
                    if (first != null && typed.isNotEmpty) _choose(first.text);
                  },
                  decoration: const InputDecoration(
                    hintText: 'Chercher ou écrire une culture',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                for (final row in rows)
                  if (row.isTitle)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                      child: Text(row.text, style: AppTextStyles.labelMedium),
                    )
                  else
                    _CropRow(
                      crop: row.text,
                      label: CropCatalog.labelOf(row.text),
                      isSelected: row.text == widget.selected,
                      onTap: () => _choose(row.text),
                    ),
                if (proposal != null)
                  _CropRow(
                    crop: proposal,
                    label: 'Utiliser « $proposal »',
                    isSelected: false,
                    onTap: () => _choose(proposal),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _key(String text) => CropCatalog.searchKey(text);
}

class _CropRow extends StatelessWidget {
  const _CropRow({
    required this.crop,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String crop;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: 44,
          child: Row(
            spacing: 12,
            children: [
              CropSwatch(crop: crop),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isSelected
                      ? AppTextStyles.titleMedium
                      : AppTextStyles.titleSmall,
                ),
              ),
              if (isSelected)
                const Icon(Icons.check, size: 20, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Couleur de la culture, la même que sur les cartes et le calendrier.
class CropSwatch extends StatelessWidget {
  const CropSwatch({super.key, required this.crop});

  final String? crop;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CropColors.of(crop).color,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius - 1),
      ),
      child: const SizedBox.square(dimension: 14),
    );
  }
}
