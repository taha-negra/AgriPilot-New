import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'agri_panel.dart';

/// Un chiffre d'[AgriFigures] : ce qu'il compte, sa valeur, une précision.
class AgriFigure {
  const AgriFigure({
    required this.label,
    required this.value,
    this.note,
    this.valueColor,
    this.noteColor,
  });

  final String label;
  final String value;
  final String? note;
  final Color? valueColor;
  final Color? noteColor;
}

/// Chiffres importants d'une page, séparés par des filets.
///
/// Sur téléphone, ils vont par deux ; un nombre impair passe en liste.
class AgriFigures extends StatelessWidget {
  const AgriFigures(this.figures, {super.key});

  static const _wideFrom = 640.0;

  final List<AgriFigure> figures;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _wideFrom) {
          return AgriPanel(children: [_Band(figures)]);
        }
        return AgriPanel(
          children: [
            if (figures.length.isOdd)
              for (final figure in figures) _FigureRow(figure)
            else
              for (var i = 0; i < figures.length; i += 2)
                _Band(figures.sublist(i, i + 2)),
          ],
        );
      },
    );
  }
}

class _Band extends StatelessWidget {
  const _Band(this.figures);

  final List<AgriFigure> figures;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, figure) in figures.indexed) ...[
            if (index > 0)
              const VerticalDivider(
                width: 1,
                thickness: 1,
                color: AppColors.border,
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(figure.label, style: AppTextStyles.labelLarge),
                    const SizedBox(height: 4),
                    _Value(figure),
                    if (figure.note != null) ...[
                      const SizedBox(height: 2),
                      _Note(figure),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FigureRow extends StatelessWidget {
  const _FigureRow(this.figure);

  final AgriFigure figure;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(figure.label, style: AppTextStyles.labelLarge),
              ),
              const SizedBox(width: 12),
              _Value(figure),
            ],
          ),
          if (figure.note != null) _Note(figure),
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.figure);

  final AgriFigure figure;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        figure.value,
        style: AppTextStyles.figure.copyWith(
          color: figure.valueColor,
          fontSize: AppSpacing.isPhone(context) ? 18 : null,
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.figure);

  final AgriFigure figure;

  @override
  Widget build(BuildContext context) => Text(
    figure.note!,
    style: AppTextStyles.labelMedium.copyWith(color: figure.noteColor),
  );
}
