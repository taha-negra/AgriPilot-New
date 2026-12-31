import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../filahapilot_mark.dart';
import 'setup_map.dart';

/// Carte et panneau d'une étape de l'inscription : côte à côte sur ordinateur,
/// l'un sous l'autre sur téléphone.
class SetupLayout extends StatelessWidget {
  const SetupLayout({
    super.key,
    required this.map,
    required this.panel,
    this.footer,
    this.mapFirst = false,
    this.scrollKey,
  });

  /// Porte une `GlobalKey` : la carte garde son cadrage d'une étape à l'autre.
  final Widget map;
  final Widget panel;

  /// Action de l'étape, toujours visible.
  final Widget? footer;

  /// Sur téléphone, laisse à la carte toute la place que le panneau n'utilise
  /// pas. Sinon la carte défile avec le panneau.
  final bool mapFirst;

  /// Change avec l'étape, pour repartir du haut du panneau.
  final Key? scrollKey;

  static const panelWidth = 400.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final footer = this.footer == null ? null : _Footer(this.footer!);
        if (constraints.maxWidth >= 820) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: panelWidth,
                child: ColoredBox(
                  color: AppColors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          key: scrollKey,
                          padding: const EdgeInsets.all(24),
                          child: panel,
                        ),
                      ),
                      ?footer,
                    ],
                  ),
                ),
              ),
              Expanded(child: map),
            ],
          );
        }

        final height = constraints.maxHeight;
        return ColoredBox(
          color: AppColors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mapFirst) ...[
                Expanded(child: map),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: height * 0.5),
                  child: SingleChildScrollView(
                    key: scrollKey,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: panel,
                  ),
                ),
              ] else
                Expanded(
                  child: SingleChildScrollView(
                    key: scrollKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: (height * 0.32).clamp(150, 260),
                          // Un doigt posé sur la carte fait défiler la page.
                          child: IgnorePointer(child: StillMap(child: map)),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                          child: panel,
                        ),
                      ],
                    ),
                  ),
                ),
              ?footer,
            ],
          ),
        );
      },
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: child,
      ),
    );
  }
}

/// En-tête de l'inscription : retour, étapes, et de quoi remettre à plus tard.
class SetupHeader extends StatelessWidget {
  const SetupHeader({super.key, required this.step, this.onBack, this.onSkip});

  final int step;
  final VoidCallback? onBack;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppSpacing.headerHeight,
          child: Row(
            children: [
              SizedBox(width: onBack == null ? 20 : 6),
              if (onBack != null)
                IconButton(
                  tooltip: 'Retour',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back, size: 22),
                  color: AppColors.text,
                ),
              if (wide) ...[
                const FilahaPilotBrand(color: AppColors.primary),
                const Spacer(),
              ] else if (onBack != null)
                const SizedBox(width: 4),
              Flexible(
                flex: wide ? 0 : 1,
                fit: wide ? FlexFit.loose : FlexFit.tight,
                child: SetupSteps(current: step, showLabels: wide),
              ),
              if (wide) const Spacer(),
              if (onSkip != null)
                TextButton(onPressed: onSkip, child: const Text('Plus tard')),
              SizedBox(width: onSkip == null ? 20 : 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les trois étapes de l'inscription, et où l'on en est.
class SetupSteps extends StatelessWidget {
  const SetupSteps({super.key, required this.current, this.showLabels = true});

  static const labels = ['Compte', 'Exploitation', 'Parcelles'];

  final int current;

  /// Sans la place pour tous les noms, seul celui de l'étape reste.
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Étape ${current + 1} sur ${labels.length} : ${labels[current]}',
      child: ExcludeSemantics(
        // Les noms rétrécissent ensemble plutôt que d'être coupés.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, label) in labels.indexed) ...[
                if (index > 0)
                  Container(
                    width: 16,
                    height: 1.5,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: index <= current
                        ? AppColors.primary
                        : AppColors.fieldBorder,
                  ),
                _StepDot(index: index, current: current),
                if (showLabels || index == current) ...[
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: index == current
                        ? AppTextStyles.titleMedium
                        : AppTextStyles.labelLarge.copyWith(
                            color: index < current
                                ? AppColors.text
                                : AppColors.textSecondary,
                          ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.index, required this.current});

  final int index;
  final int current;

  @override
  Widget build(BuildContext context) {
    final reached = index <= current;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: reached ? AppColors.primary : AppColors.white,
        shape: BoxShape.circle,
        border: reached ? null : Border.all(color: AppColors.fieldBorder),
      ),
      child: index < current
          ? const Icon(Icons.check, size: 15, color: AppColors.white)
          : Text(
              '${index + 1}',
              textScaler: TextScaler.noScaling,
              style: AppTextStyles.labelSmall.copyWith(
                height: 1,
                color: reached ? AppColors.white : AppColors.textSecondary,
              ),
            ),
    );
  }
}

/// Titre et explication d'une étape.
class SetupTitle extends StatelessWidget {
  const SetupTitle({super.key, required this.title, this.text});

  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppTextStyles.displayMedium),
        ),
        if (text != null) ...[
          const SizedBox(height: 6),
          Text(text!, style: AppTextStyles.bodyMedium),
        ],
      ],
    );
  }
}
