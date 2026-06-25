import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../utils/search_normalizer.dart';
import 'search_field.dart';

class SmartSelectionOption<T> {
  const SmartSelectionOption({
    required this.value,
    required this.title,
    this.subtitle,
    this.meta,
    this.icon = Icons.check_circle_outline,
    this.recommended = false,
    this.disabled = false,
    this.warning,
    this.searchText,
  });

  final T value;
  final String title;
  final String? subtitle;
  final String? meta;
  final IconData icon;
  final bool recommended;
  final bool disabled;
  final String? warning;
  final String? searchText;

  String get searchable {
    return normalizeSearchText(
      [
        title,
        subtitle,
        meta,
        warning,
        searchText,
      ].whereType<String>().join(' '),
    );
  }
}

Future<T?> showSmartSelectionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SmartSelectionOption<T>> options,
  T? selectedValue,
  String searchHint = 'Rechercher...',
  String emptyMessage = 'Aucun résultat.',
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SmartSelectionSheet<T>(
      title: title,
      options: options,
      selectedValue: selectedValue,
      searchHint: searchHint,
      emptyMessage: emptyMessage,
    ),
  );
}

class SmartSelectionField extends StatelessWidget {
  const SmartSelectionField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.subtitle,
    this.enabled = true,
    this.errorText,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final String? subtitle;
  final bool enabled;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.text : AppColors.muted;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled ? onTap : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontWeight: FontWeight.w800),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              enabled ? Icons.keyboard_arrow_down : Icons.lock_outline,
              color: AppColors.primaryDark,
            ),
          ],
        ),
      ),
    );
  }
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

  List<SmartSelectionOption<T>> get _filtered {
    final query = normalizeSearchText(_search.text);
    final results = query.isEmpty
        ? widget.options
        : widget.options
              .where((option) => option.searchable.contains(query))
              .toList();
    return withOtherChoicesLast(results, labelOf: (option) => option.title);
  }

  @override
  Widget build(BuildContext context) {
    final recommended = withOtherChoicesLast(
      _filtered.where((option) => option.recommended && !option.disabled),
      labelOf: (option) => option.title,
    );
    final allResults = withOtherChoicesLast(
      _filtered.where((option) => !option.recommended && !option.disabled),
      labelOf: (option) => option.title,
    );
    final unavailable = withOtherChoicesLast(
      _filtered.where((option) => option.disabled),
      labelOf: (option) => option.title,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              SearchField(
                controller: _search,
                hintText: widget.searchHint,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.emptyMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : ListView(
                        children: [
                          _Section<T>(
                            title: 'Recommandés',
                            options: recommended,
                            selectedValue: widget.selectedValue,
                          ),
                          _Section<T>(
                            title: 'Tous les résultats',
                            options: allResults,
                            selectedValue: widget.selectedValue,
                          ),
                          _Section<T>(
                            title: 'Indisponibles',
                            options: unavailable,
                            selectedValue: widget.selectedValue,
                            disabledSection: true,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section<T> extends StatelessWidget {
  const _Section({
    required this.title,
    required this.options,
    required this.selectedValue,
    this.disabledSection = false,
  });

  final String title;
  final List<SmartSelectionOption<T>> options;
  final T? selectedValue;
  final bool disabledSection;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: disabledSection ? AppColors.muted : AppColors.primaryDark,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          ...options.map(
            (option) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionTile<T>(
                option: option,
                selected: option.value == selectedValue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile<T> extends StatelessWidget {
  const _OptionTile({required this.option, required this.selected});

  final SmartSelectionOption<T> option;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final disabled = option.disabled;
    final color = disabled ? AppColors.muted : AppColors.text;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        if (disabled) {
          final message = option.warning ?? 'Élément indisponible.';
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
          return;
        }
        Navigator.pop(context, option.value);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: disabled ? AppColors.surface : AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                disabled ? Icons.block : option.icon,
                color: disabled ? AppColors.muted : AppColors.primaryDark,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          option.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (selected)
                        const Icon(
                          Icons.check_circle,
                          color: AppColors.primary,
                          size: 18,
                        ),
                    ],
                  ),
                  if (option.subtitle != null &&
                      option.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      option.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: disabled
                            ? AppColors.muted
                            : AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (option.meta != null &&
                      option.meta!.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      option.meta!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (option.warning != null &&
                      option.warning!.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      option.warning!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
