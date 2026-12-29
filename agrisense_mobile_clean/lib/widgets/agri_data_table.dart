import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'agri_panel.dart';

/// Colonne d'un [AgriDataTable].
class AgriTableColumn<T> {
  const AgriTableColumn({
    required this.label,
    required this.cell,
    this.flex = 2,
    this.numeric = false,
  });

  final String label;
  final Widget Function(T row) cell;
  final int flex;

  /// Aligne la colonne à droite : les unités tombent l'une sous l'autre.
  final bool numeric;
}

/// Tableau sur ordinateur, lignes de deux niveaux sur téléphone.
class AgriDataTable<T> extends StatelessWidget {
  const AgriDataTable({
    super.key,
    required this.rows,
    required this.columns,
    required this.compact,
    this.onOpen,
    this.trailing,
    this.trailingWidth = 48,
  });

  /// En dessous de cette largeur, chaque ligne passe sur deux niveaux.
  static const wideFrom = 640.0;

  final List<T> rows;
  final List<AgriTableColumn<T>> columns;

  /// Ligne affichée sur téléphone, en général un [AgriListRow].
  final Widget Function(T row) compact;
  final ValueChanged<T>? onOpen;

  /// Bouton en bout de ligne, sur ordinateur.
  final Widget Function(T row)? trailing;
  final double trailingWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < wideFrom) {
          final lines = [for (final row in rows) compact(row)];
          return _ValuesBelow(
            // Un seul intitulé trop long, et toutes les valeurs passent
            // dessous : la liste garde le même dessin d'un bout à l'autre.
            AppSpacing.isPhone(context) &&
                lines.any(
                  (line) =>
                      line is AgriListRow &&
                      !line._fitsOneLine(
                        constraints.maxWidth,
                        MediaQuery.textScalerOf(context),
                      ),
                ),
            child: AgriPanel(children: lines),
          );
        }
        return AgriPanel(
          children: [
            _line(
              height: 38,
              color: AppColors.surface,
              cells: [
                for (final column in columns)
                  Text(
                    column.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelMedium,
                  ),
              ],
            ),
            for (final row in rows)
              InkWell(
                onTap: onOpen == null ? null : () => onOpen!(row),
                child: _line(
                  height: 58,
                  cells: [for (final column in columns) column.cell(row)],
                  end: trailing?.call(row),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _line({
    required double height,
    required List<Widget> cells,
    Color? color,
    Widget? end,
  }) {
    return Container(
      constraints: BoxConstraints(minHeight: height),
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          for (final (index, cell) in cells.indexed) ...[
            if (index > 0) const SizedBox(width: 16),
            Expanded(
              flex: columns[index].flex,
              child: Align(
                alignment: columns[index].numeric
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: cell,
              ),
            ),
          ],
          if (trailing != null)
            SizedBox(
              width: trailingWidth,
              child: end == null
                  ? null
                  : Align(alignment: Alignment.centerRight, child: end),
            ),
        ],
      ),
    );
  }
}

/// Dit aux lignes d'une liste d'écrire leur valeur sous l'intitulé.
class _ValuesBelow extends InheritedWidget {
  const _ValuesBelow(this.value, {required super.child});

  final bool value;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ValuesBelow>()?.value ??
      false;

  @override
  bool updateShouldNotify(_ValuesBelow oldWidget) => value != oldWidget.value;
}

/// Nom d'un élément dans la première colonne d'un tableau.
class AgriNameCell extends StatelessWidget {
  const AgriNameCell(this.name, {super.key, this.leading, this.detail});

  final String name;
  final Widget? leading;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleSmall,
              ),
              if (detail != null)
                Text(
                  detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Texte d'une cellule.
class AgriTextCell extends StatelessWidget {
  const AgriTextCell(this.text, {super.key, this.color, this.strong = false});

  final String text;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: (strong ? AppTextStyles.titleMedium : AppTextStyles.bodyMedium)
          .copyWith(color: color ?? AppColors.text, height: 1.35),
    );
  }
}

/// Élément d'une liste : image ou pictogramme, intitulé, précision, valeur.
class AgriListRow extends StatelessWidget {
  const AgriListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.value,
    this.valueColor,
    this.valueBelow = false,
    this.trailing,
    this.badge,
    this.menu,
    this.onTap,
  });

  final String title;
  final Widget? leading;
  final String? subtitle;

  /// Chiffre de la ligne, à droite du titre. La précision garde ainsi toute la
  /// largeur en dessous.
  final String? value;
  final Color? valueColor;

  /// Écrit [value] sous le texte, quand les intitulés sont longs.
  final bool valueBelow;

  /// Élément centré en hauteur, à droite du texte.
  final Widget? trailing;
  final Widget? badge;

  /// Autres actions de la ligne, à la place du chevron.
  final Widget? menu;
  final VoidCallback? onTap;

  /// L'intitulé et la valeur tiennent côte à côte dans une ligne de [width].
  bool _fitsOneLine(double width, TextScaler scaler) {
    final value = this.value;
    if (value == null || valueBelow) return true;
    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final sides = 16 + (leading == null ? 0 : 52) + (menu != null ? 44 : 36);
    return widthOf(title, AppTextStyles.titleSmall) +
            12 +
            widthOf(value, AgriTitleValue._phoneValue) <=
        width - sides;
  }

  @override
  Widget build(BuildContext context) {
    final phone = AppSpacing.isPhone(context);
    final valueBelow = this.valueBelow || (phone && _ValuesBelow.of(context));
    return InkWell(
      onTap: onTap,
      child: Padding(
        // Les trois points portent déjà leur propre marge.
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          phone && menu != null ? 4 : 12,
          12,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AgriTitleValue(
                    title,
                    value: valueBelow ? null : value,
                    valueColor: valueColor,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: AppTextStyles.bodySmall),
                  ],
                  if (valueBelow && value != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      value!,
                      style: AppTextStyles.figure.copyWith(
                        fontSize: 14,
                        color: valueColor,
                      ),
                    ),
                  ],
                  if (badge != null) ...[const SizedBox(height: 6), badge!],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (menu != null)
              menu!
            else if (onTap != null) ...[
              const SizedBox(width: 4),
              const AgriRowChevron(),
            ] else
              const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// Intitulé à gauche, chiffre à droite, sur la même ligne d'écriture.
class AgriTitleValue extends StatelessWidget {
  const AgriTitleValue(this.title, {super.key, this.value, this.valueColor});

  final String title;
  final String? value;
  final Color? valueColor;

  static const _phoneValue = AppTextStyles.titleMedium;

  @override
  Widget build(BuildContext context) {
    final name = Text(title, style: AppTextStyles.titleSmall);
    if (value == null) return name;
    if (AppSpacing.isPhone(context)) {
      // Faute de place, la valeur passe sous l'intitulé au lieu de le couper.
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 2,
          children: [
            name,
            Text(value!, style: _phoneValue.copyWith(color: valueColor)),
          ],
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: name),
        const SizedBox(width: 12),
        Text(
          value!,
          style: AppTextStyles.figure.copyWith(fontSize: 15, color: valueColor),
        ),
      ],
    );
  }
}

/// Signale qu'une ligne s'ouvre.
class AgriRowChevron extends StatelessWidget {
  const AgriRowChevron({super.key});

  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.chevron_right, color: AppColors.muted, size: 20);
}
