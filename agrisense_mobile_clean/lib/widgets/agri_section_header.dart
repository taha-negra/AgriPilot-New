import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Titre d'une partie de page, avec un total ou une action à droite.
class AgriSectionHeader extends StatelessWidget {
  const AgriSectionHeader({
    super.key,
    required this.title,
    this.detail,
    this.onActionTap,
    this.actionLabel,
  });

  final String title;
  final String? detail;
  final VoidCallback? onActionTap;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: AppTextStyles.headlineSmall),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(width: 12),
              Text(detail!, style: AppTextStyles.bodySmall),
            ],
            if (onActionTap != null)
              TextButton(
                onPressed: onActionTap,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 36),
                ),
                child: Text(actionLabel ?? 'Tout voir'),
              ),
          ],
        ),
      ),
    );
  }
}
