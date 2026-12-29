import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../utils/option_ordering.dart';
import 'edit_scope.dart';
import 'smart_selection_sheet.dart';

/// Vérifie les réponses. S'il en manque, montre la première à corriger.
bool validateForm(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly().toList();
  if (wrong.isEmpty) return true;
  double top(FormFieldState<Object?> field) =>
      (field.context.findRenderObject()! as RenderBox)
          .localToGlobal(Offset.zero)
          .dy;
  wrong.sort((a, b) => top(a).compareTo(top(b)));
  Scrollable.ensureVisible(
    wrong.first.context,
    alignment: 0.15,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOut,
  );
  return false;
}

/// Fait vérifier par le formulaire une réponse qui n'est pas du texte : une
/// date, un article choisi dans une liste.
class AgriCheckedField extends StatelessWidget {
  const AgriCheckedField({
    super.key,
    required this.check,
    required this.builder,
  });

  /// Dit ce qui ne va pas, ou rien si la réponse convient.
  final String? Function() check;
  final Widget Function(String? error) builder;

  @override
  Widget build(BuildContext context) => FormField<Object?>(
    validator: (_) => check(),
    builder: (field) => builder(field.hasError ? check() : null),
  );
}

/// Un champ avec son nom : deux champs voisins peuvent s'accorder.
abstract interface class _NamedField {
  String get label;
  bool get optional;
}

/// Où des champs côte à côte écrivent « facultatif » : tous à côté de leur nom,
/// ou tous dessous.
class _OptionalPlace extends InheritedWidget {
  const _OptionalPlace({required this.beside, required super.child});

  final bool beside;

  static bool? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OptionalPlace>()?.beside;

  @override
  bool updateShouldNotify(_OptionalPlace oldWidget) =>
      beside != oldWidget.beside;
}

/// Une question de formulaire : son nom au-dessus, la réponse, puis l'aide ou
/// l'erreur. Tous les champs de l'application passent par ici.
class AgriField extends StatelessWidget {
  const AgriField({
    super.key,
    required this.label,
    this.optional = false,
    this.helper,
    this.error,
    this.isGroup = false,
    required this.child,
  });

  final String label;
  final bool optional;
  final String? helper;
  final String? error;

  /// Plusieurs commandes répondent à la question, au lieu d'un seul champ.
  final bool isGroup;
  final Widget child;

  static const _optional = TextSpan(
    text: '  facultatif',
    style: AppTextStyles.bodySmall,
  );

  @override
  Widget build(BuildContext context) {
    if (!optional || !AppSpacing.isPhone(context)) {
      return _build(context, optional);
    }
    if (_OptionalPlace.of(context) case final beside?) {
      return _build(context, beside);
    }
    return LayoutBuilder(
      builder: (context, constraints) =>
          _build(context, _fitsBeside(context, label, constraints.maxWidth)),
    );
  }

  /// Le nom et « facultatif » tiennent-ils sur la même ligne ?
  static bool _fitsBeside(BuildContext context, String label, double width) {
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: AppTextStyles.titleSmall,
        children: const [_optional],
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final fits = text.width <= width;
    text.dispose();
    return fits;
  }

  /// Sans la place d'écrire « facultatif » à côté du nom, il passe sous le
  /// champ : deux champs voisins restent alignés.
  Widget _build(BuildContext context, bool optionalBeside) {
    final note =
        error ??
        (optional && !optionalBeside
            ? ['Facultatif', ?helper].join('. ')
            : helper);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: label,
              style: AppTextStyles.titleSmall,
              children: [if (optionalBeside) _optional],
            ),
          ),
        ),
        const SizedBox(height: 7),
        Semantics(
          label: label,
          container: isGroup,
          explicitChildNodes: isGroup,
          child: child,
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: error != null,
              child: Text(
                note,
                style: AppTextStyles.bodySmall.copyWith(
                  color: error == null ? null : AppColors.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Champ de texte. Avec [unit], c'est un nombre et l'unité s'écrit au bout.
class AgriTextField extends StatelessWidget implements _NamedField {
  const AgriTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.error,
    this.unit,
    this.optional = false,
    this.readOnly = false,
    this.maxLines = 1,
    this.keyboardType,
    this.validator,
    this.onChanged,
  });

  final TextEditingController controller;
  @override
  final String label;
  final String? hint;
  final String? helper;
  final String? error;
  final String? unit;
  @override
  final bool optional;
  final bool readOnly;
  final int maxLines;
  final TextInputType? keyboardType;

  /// Dans un `Form`, vérifie la réponse au moment d'enregistrer.
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final validator = this.validator;
    if (validator == null) return _build(context, error);
    return FormField<String>(
      validator: (_) => validator(controller.text),
      builder: (field) => _build(
        context,
        error ?? field.errorText,
        // L'erreur disparaît dès que la réponse convient.
        onEdited: () {
          if (field.hasError) field.validate();
        },
      ),
    );
  }

  Widget _build(BuildContext context, String? error, {VoidCallback? onEdited}) {
    return AgriField(
      label: label,
      optional: optional,
      helper: helper,
      error: error,
      child: TextField(
        controller: controller,
        readOnly: readOnly,
        minLines: maxLines == 1 ? 1 : 2,
        maxLines: maxLines,
        textCapitalization: unit == null && keyboardType == null
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        keyboardType:
            keyboardType ??
            (unit == null
                ? null
                : const TextInputType.numberWithOptions(decimal: true)),
        style: AppTextStyles.titleSmall,
        onChanged: (value) {
          EditScope.mark(context);
          onEdited?.call();
          onChanged?.call(value);
        },
        decoration: InputDecoration(
          hintText: hint,
          fillColor: readOnly ? AppColors.surface : null,
          // Le message est écrit par [AgriField] ; ici, seul le contour change.
          error: error == null ? null : const SizedBox.shrink(),
          suffixIcon: unit == null || unit!.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 8, right: 14),
                  child: Text(unit!, style: AppTextStyles.bodyMedium),
                ),
          suffixIconConstraints: const BoxConstraints(),
        ),
      ),
    );
  }
}

/// Champ qui s'ouvre au toucher : une date, un article choisi dans une liste.
class AgriPickField extends StatelessWidget implements _NamedField {
  const AgriPickField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onTap,
    this.detail,
    this.leading,
    this.onClear,
    this.optional = false,
    this.helper,
    this.error,
  });

  @override
  final String label;

  /// Réponse actuelle. Sans réponse, [hint] s'affiche à la place.
  final String? value;
  final String hint;
  final String? detail;
  final Widget? leading;

  /// Sans action, le champ est verrouillé.
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  @override
  final bool optional;
  final String? helper;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return AgriField(
      label: label,
      optional: optional,
      helper: helper,
      error: error,
      child: AgriPickBox(
        value: value,
        hint: hint,
        detail: detail,
        leading: leading,
        onTap: onTap,
        onClear: onClear,
        hasError: error != null,
      ),
    );
  }
}

/// Le cadre d'un champ à toucher, de la même forme qu'un champ de texte.
class AgriPickBox extends StatelessWidget {
  const AgriPickBox({
    super.key,
    required this.value,
    required this.hint,
    required this.onTap,
    required this.hasError,
    this.detail,
    this.leading,
    this.icon = Icons.expand_more,
    this.onClear,
    this.shrinks = false,
  });

  final String? value;
  final String hint;
  final String? detail;
  final Widget? leading;
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  /// La réponse rétrécit un peu au lieu d'être coupée.
  final bool shrinks;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.inputRadius);
    final enabled = onTap != null;
    return Material(
      color: enabled ? AppColors.white : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: hasError
              ? AppColors.error
              : enabled
              ? AppColors.fieldBorder
              : AppColors.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, 6, onClear == null ? 12 : 2, 6),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 10)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (shrinks)
                        FittedBox(fit: BoxFit.scaleDown, child: _buildValue())
                      else
                        _buildValue(),
                      if (detail case final detail? when detail.isNotEmpty)
                        Text(
                          detail,
                          maxLines: AppSpacing.isPhone(context) ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall,
                        ),
                    ],
                  ),
                ),
                SizedBox(width: shrinks && onClear != null ? 0 : 8),
                if (onClear != null)
                  IconButton(
                    tooltip: 'Effacer',
                    onPressed: onClear,
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  Icon(
                    enabled ? icon : Icons.lock_outline,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildValue() => Text(
    value ?? hint,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: value == null
        ? AppTextStyles.bodyMedium.copyWith(color: AppColors.muted)
        : AppTextStyles.titleSmall,
  );
}

/// Date à choisir dans un calendrier.
class AgriDateField extends StatelessWidget implements _NamedField {
  const AgriDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.optional = false,
    this.helper,
    this.error,
  });

  @override
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// Une date facultative peut aussi s'effacer.
  @override
  final bool optional;
  final String? helper;
  final String? error;

  Future<void> _pick(BuildContext context) async {
    final first = firstDate ?? DateTime(1990);
    final last = lastDate ?? DateTime(2035);
    var initial = value ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: label,
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );
    if (picked != null && context.mounted) _change(context, picked);
  }

  void _change(BuildContext context, DateTime? date) {
    EditScope.mark(context);
    onChanged(date);
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return AgriField(
      label: label,
      optional: optional,
      helper: helper,
      error: error,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final narrow =
              constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(200);
          return AgriPickBox(
            value: value == null
                ? null
                : narrow
                ? shortDate(value)
                : longDate(value),
            hint: narrow ? 'Choisir' : 'Choisir une date',
            icon: Icons.calendar_today_outlined,
            shrinks: narrow,
            onTap: () => _pick(context),
            onClear: optional && value != null
                ? () => _change(context, null)
                : null,
            hasError: error != null,
          );
        },
      ),
    );
  }
}

/// Choix dans une liste. Une longue liste s'ouvre avec une recherche.
class AgriSelect<T extends Object> extends StatelessWidget
    implements _NamedField {
  const AgriSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint = 'Choisir',
    this.emptyLabel,
    this.optional = false,
    this.helper,
    this.error,
  });

  @override
  final String label;
  final T? value;
  final Map<T, String> options;

  /// Reçoit `null` seulement pour la réponse [emptyLabel].
  final ValueChanged<T?>? onChanged;
  final String hint;

  /// Réponse « aucune », proposée en premier.
  final String? emptyLabel;
  @override
  final bool optional;
  final String? helper;
  final String? error;

  static const _menuMax = 10;

  Future<void> _open(BuildContext context) async {
    final entries = <(T?, String)>[
      if (emptyLabel != null) (null, emptyLabel!),
      for (final entry in mapEntriesWithOtherChoicesLast(options))
        (entry.key, entry.value),
    ];
    final picked = await (entries.length > _menuMax
        ? showSmartSelectionSheet<(T?,)>(
            context,
            title: label,
            selectedValue: (value,),
            options: [
              for (final (option, name) in entries)
                SmartSelectionOption(value: (option,), title: name),
            ],
          )
        : _openMenu(context, entries));
    if (picked == null || picked.$1 == value || !context.mounted) return;
    EditScope.mark(context);
    onChanged!(picked.$1);
  }

  /// Le menu s'ouvre sous le cadre et prend sa largeur.
  Future<(T?,)?> _openMenu(BuildContext context, List<(T?, String)> entries) {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final below = box.localToGlobal(
      Offset(0, box.size.height + 4),
      ancestor: overlay,
    );
    return showMenu<(T?,)>(
      context: context,
      position: RelativeRect.fromLTRB(
        below.dx,
        below.dy,
        overlay.size.width - below.dx - box.size.width,
        0,
      ),
      constraints: BoxConstraints.tightFor(width: box.size.width),
      items: [
        for (final (option, name) in entries)
          PopupMenuItem(
            value: (option,),
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: option == value
                        ? AppTextStyles.titleMedium
                        : AppTextStyles.titleSmall,
                  ),
                ),
                if (option == value)
                  const Icon(Icons.check, size: 18, color: AppColors.primary),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AgriField(
      label: label,
      optional: optional,
      helper: helper,
      error: error,
      child: Builder(
        builder: (boxContext) => AgriPickBox(
          value: value == null ? emptyLabel : options[value],
          hint: hint,
          onTap: onChanged == null ? null : () => _open(boxContext),
          hasError: error != null,
        ),
      ),
    );
  }
}

/// Peu de réponses possibles : elles sont toutes visibles, un toucher suffit.
class AgriChoices<T> extends StatelessWidget {
  const AgriChoices({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.optional = false,
    this.helper,
    this.error,
  });

  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final bool optional;
  final String? helper;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return AgriField(
      label: label,
      optional: optional,
      helper: helper,
      error: error,
      isGroup: true,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: option, value: name) in options.entries)
            AgriChoice(
              label: name,
              isSelected: option == value,
              onTap: () {
                EditScope.mark(context);
                onChanged(option);
              },
            ),
        ],
      ),
    );
  }
}

/// Une réponse à toucher.
class AgriChoice extends StatelessWidget {
  const AgriChoice({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.buttonRadius);
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        animateColor: true,
        color: isSelected ? AppColors.primary : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: isSelected ? AppColors.primary : AppColors.fieldBorder,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: AnimatedDefaultTextStyle(
                duration: kThemeChangeDuration,
                style: AppTextStyles.titleSmall.copyWith(
                  color: isSelected ? AppColors.white : AppColors.text,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Oui ou non.
class AgriSwitchField extends StatelessWidget {
  const AgriSwitchField({
    super.key,
    required this.label,
    this.helper,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? helper;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      title: Text(label),
      subtitle: helper == null ? null : Text(helper!),
      value: value,
      onChanged: (value) {
        EditScope.mark(context);
        onChanged(value);
      },
    );
  }
}

/// Champs côte à côte s'il y a la place, l'un sous l'autre sinon.
class AgriFieldRow extends StatelessWidget {
  const AgriFieldRow(this.children, {super.key});

  static const _gap = 14.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth / children.length;
        if (available < MediaQuery.textScalerOf(context).scale(160)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AgriFormSection.fieldGap,
            children: children,
          );
        }
        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: _gap,
          children: [for (final child in children) Expanded(child: child)],
        );
        if (!AppSpacing.isPhone(context)) return row;
        final width =
            (constraints.maxWidth - _gap * (children.length - 1)) /
            children.length;
        return _OptionalPlace(
          beside: children.whereType<_NamedField>().every(
            (field) =>
                !field.optional ||
                AgriField._fitsBeside(context, field.label, width),
          ),
          child: row,
        );
      },
    );
  }
}

/// Partie d'un formulaire : un titre, une explication si elle aide, les champs.
class AgriFormSection extends StatelessWidget {
  const AgriFormSection({
    super.key,
    required this.title,
    this.text,
    required this.children,
  });

  /// Espace entre deux questions.
  static const fieldGap = 18.0;

  final String title;
  final String? text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: fieldGap,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: AppTextStyles.headlineSmall),
            ),
            if (text != null) Text(text!, style: AppTextStyles.bodyMedium),
          ],
        ),
        ...children,
      ],
    );
  }
}
