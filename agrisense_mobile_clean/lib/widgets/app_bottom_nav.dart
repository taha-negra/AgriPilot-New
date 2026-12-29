import 'package:flutter/material.dart';

import '../navigation/app_modules.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Barre de navigation du téléphone : chaque onglet porte son nom.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.active, required this.onTap});

  final AppSection active;
  final ValueChanged<AppSection> onTap;

  static final _label = AppTextStyles.labelSmall.copyWith(
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  /// Taille à laquelle le plus long des noms tient dans [width], pour que tous
  /// s'écrivent pareil sans se toucher.
  static double _labelSize(double width, TextScaler scaler) {
    final wanted = scaler.scale(_label.fontSize!).clamp(0, 15).toDouble();
    var longest = 0.0;
    for (final section in AppSection.values) {
      final text = TextPainter(
        text: TextSpan(
          text: section.label,
          style: _label.copyWith(fontSize: wanted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (text.width > longest) longest = text.width;
      text.dispose();
    }
    final room = width - 8;
    return longest <= room ? wanted : wanted * room / longest;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: const Border(top: BorderSide(color: AppColors.border)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = _labelSize(
                constraints.maxWidth / AppSection.values.length,
                MediaQuery.textScalerOf(context),
              );
              return Row(
                children: [
                  for (final section in AppSection.values)
                    Expanded(
                      child: _BottomEntry(
                        section: section,
                        active: section == active,
                        labelSize: size,
                        onTap: () => onTap(section),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BottomEntry extends StatelessWidget {
  const _BottomEntry({
    required this.section,
    required this.active,
    required this.labelSize,
    required this.onTap,
  });

  final AppSection section;
  final bool active;
  final double labelSize;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.muted;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            // Repère de l'onglet ouvert.
            AnimatedContainer(
              duration: _duration,
              height: 2,
              color: active ? AppColors.primary : Colors.transparent,
            ),
            const Spacer(),
            AnimatedSwitcher(
              duration: _duration,
              child: Icon(
                active ? section.activeIcon : section.icon,
                key: ValueKey(active),
                color: color,
                size: 22,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              section.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              textScaler: TextScaler.noScaling,
              style: AppBottomNav._label.copyWith(
                color: color,
                fontSize: labelSize,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
