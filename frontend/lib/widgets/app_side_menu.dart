import 'package:flutter/material.dart';

import '../navigation/app_modules.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'filahapilot_mark.dart';

/// Menu de l'ordinateur : toutes les pages, toujours au même endroit.
class AppSideMenu extends StatelessWidget {
  const AppSideMenu({
    super.key,
    required this.section,
    required this.module,
    required this.userName,
    required this.farmName,
    required this.onSection,
    required this.onModule,
    required this.onAccount,
  });

  static const width = 232.0;

  /// Onglet ouvert, absent quand c'est la page d'un module.
  final AppSection? section;
  final AppModule? module;
  final String userName;
  final String farmName;
  final ValueChanged<AppSection> onSection;
  final ValueChanged<AppModule> onModule;
  final VoidCallback onAccount;

  static const _single = [
    AppSection.home,
    AppSection.report,
    AppSection.weather,
    AppSection.assistant,
  ];
  static const _groups = [AppSection.crops, AppSection.economy];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.menu,
      child: SizedBox(
        width: width,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: AppSpacing.headerHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilahaPilotBrand(color: AppColors.white),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  children: [
                    for (final value in _single)
                      _Entry(
                        icon: value.icon,
                        label: value.label,
                        active: value == section,
                        onTap: () => onSection(value),
                      ),
                    for (final group in _groups) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 16, 10, 6),
                        child: Text(
                          group.label,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.menuGroup,
                          ),
                        ),
                      ),
                      for (final value in group.modules)
                        _Entry(
                          icon: value.icon,
                          label: value.label,
                          active: value == module,
                          onTap: () => onModule(value),
                        ),
                    ],
                  ],
                ),
              ),
              const Divider(color: AppColors.menuLine),
              _Account(
                userName: userName,
                farmName: farmName,
                onTap: onAccount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.white : AppColors.menuText;
    final radius = BorderRadius.circular(AppSpacing.buttonRadius);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          animateColor: true,
          color: AppColors.menuSelected.withValues(alpha: active ? 1 : 0),
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            hoverColor: AppColors.white.withValues(alpha: 0.06),
            focusColor: AppColors.white.withValues(alpha: 0.16),
            borderRadius: radius,
            child: SizedBox(
              height: 34,
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: color,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Account extends StatelessWidget {
  const _Account({
    required this.userName,
    required this.farmName,
    required this.onTap,
  });

  final String userName;
  final String farmName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: AppColors.white.withValues(alpha: 0.06),
      focusColor: AppColors.white.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 14, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    userName.isEmpty ? 'Mon compte' : userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                  if (farmName.isNotEmpty)
                    Text(
                      farmName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.menuText,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.settings_outlined,
              color: AppColors.menuText,
              size: 18,
              semanticLabel: 'Compte et réglages',
            ),
          ],
        ),
      ),
    );
  }
}
