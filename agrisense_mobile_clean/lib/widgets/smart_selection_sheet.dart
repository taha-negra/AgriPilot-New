import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/option_ordering.dart';
import '../utils/search_normalizer.dart';
import 'agri_panel.dart';
import 'agri_section_header.dart';
import 'agri_sheet.dart';
import 'search_field.dart';

/// Un choix d'une longue liste : article du stock, matériel, parcelle.
class SmartSelectionOption<T> {
  const SmartSelectionOption({
    required this.value,
    required this.title,
    this.subtitle,
    this.meta,
    this.leading,
    this.recommended = false,
    this.disabled = false,
    this.warning,
    this.searchText,
    this.group,
  });

  final T value;
  final String title;
  final String? subtitle;

  /// Chiffres utiles pour choisir : stock restant, coût.
  final String? meta;
  final Widget? leading;
  final bool recommended;
  final bool disabled;
  final String? warning;
  final String? searchText;

  /// Famille sous laquelle ranger le choix, quand la liste est longue.
  final String? group;

  String get searchable => normalizeSearchText(
    [title, subtitle, meta, group, searchText].nonNulls.join(' '),
  );
}

/// Ouvre une liste avec recherche et renvoie le choix fait.
Future<T?> showSmartSelectionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SmartSelectionOption<T>> options,
  T? selectedValue,
  String searchHint = 'Rechercher',
  String emptyMessage = 'Aucun résultat pour cette recherche.',
}) {
  return showAgriSheet<T>(
    context,
    builder: (_) => _SmartSelectionSheet<T>(
      title: title,
      options: options,
      selectedValue: selectedValue,
      searchHint: searchHint,
      emptyMessage: emptyMessage,
    ),
  );
}

class _SmartSelectionSheet<T> extends StatefulWidget {
  const _SmartSelectionSheet({
    required this.title,
    required this.options,
    required this.selectedValue,
    required this.searchHint,
    required this.emptyMessage,
  });

  final String title;
  final List<SmartSelectionOption<T>> options;
  final T? selectedValue;
  final String searchHint;
  final String emptyMessage;

  @override
  State<_SmartSelectionSheet<T>> createState() =>
      _SmartSelectionSheetState<T>();
}

class _SmartSelectionSheetState<T> extends State<_SmartSelectionSheet<T>> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget? _group(String? title, Iterable<SmartSelectionOption<T>> options) {
    if (options.isEmpty) return null;
    final sorted = withOtherChoicesLast(
      options,
      labelOf: (option) => option.title,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) AgriSectionHeader(title: title),
        AgriPanel(
          children: [
            for (final option in sorted)
              _OptionRow<T>(
                option: option,
                isSelected: option.value == widget.selectedValue,
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = normalizeSearchText(_search.text);
    final found = [
      for (final option in widget.options)
        if (query.isEmpty || option.searchable.contains(query)) option,
    ];
    final recommended = found.where(
      (option) => option.recommended && !option.disabled,
    );
    final others = <String?, List<SmartSelectionOption<T>>>{};
    for (final option in found) {
      if (option.recommended || option.disabled) continue;
      (others[option.group] ??= []).add(option);
    }
    final unavailable = found.where((option) => option.disabled);

    return AgriSheet(
      title: widget.title,
      fullHeight: widget.options.length > 6,
      pinned: widget.options.length > 6
          ? SearchField(
              controller: _search,
              hintText: widget.searchHint,
              onChanged: (_) => setState(() {}),
            )
          : null,
      children: [
        ?_group('Recommandés', recommended),
        // Sans autre groupe, le titre n'apprendrait rien.
        for (final MapEntry(key: group, value: options) in others.entries)
          ?_group(
            group ??
                (recommended.isEmpty && unavailable.isEmpty
                    ? null
                    : 'Autres choix'),
            options,
          ),
        ?_group('Indisponibles', unavailable),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(widget.emptyMessage, style: AppTextStyles.bodyMedium),
          ),
      ],
    );
  }
}

class _OptionRow<T> extends StatelessWidget {
  const _OptionRow({required this.option, required this.isSelected});

  final SmartSelectionOption<T> option;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    Widget? line(String? text, {Color? color}) {
      if (text == null || text.trim().isEmpty) return null;
      return Text(text, style: AppTextStyles.bodySmall.copyWith(color: color));
    }

    return Semantics(
      button: !option.disabled,
      selected: isSelected,
      child: InkWell(
        onTap: option.disabled
            ? null
            : () => Navigator.of(context).pop(option.value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            spacing: 12,
            children: [
              ?option.leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      option.title,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: option.disabled ? AppColors.textSecondary : null,
                        fontWeight: isSelected ? FontWeight.w600 : null,
                      ),
                    ),
                    ?line(option.subtitle),
                    ?line(option.meta, color: AppColors.text),
                    ?line(option.warning, color: AppColors.warning),
                  ],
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
