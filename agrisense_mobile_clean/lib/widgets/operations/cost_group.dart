import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../agri_panel.dart';

/// Une famille de coûts d'une opération : ses lignes, et de quoi en ajouter.
class CostGroup extends StatelessWidget {
  const CostGroup({
    super.key,
    required this.title,
    required this.onAdd,
    required this.lines,
  });

  final String title;
  final VoidCallback onAdd;
  final List<CostLine> lines;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
          child: Row(
            children: [
              Expanded(child: Text(title, style: AppTextStyles.titleMedium)),
              Semantics(
                label: 'Ajouter : $title',
                excludeSemantics: true,
                button: true,
                onTap: onAdd,
                child: TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter'),
                ),
              ),
            ],
          ),
        ),
        ...lines,
      ],
    );
  }
}

/// Une ligne de coût. La toucher l'ouvre pour la corriger.
class CostLine extends StatelessWidget {
  const CostLine({
    super.key,
    required this.title,
    required this.detail,
    required this.amount,
    required this.onTap,
    required this.onRemove,
  });

  final String title;
  final String detail;
  final String amount;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(title, style: AppTextStyles.titleSmall),
                  Text(detail, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(amount, style: AppTextStyles.titleMedium),
            IconButton(
              tooltip: 'Retirer $title',
              onPressed: onRemove,
              icon: const Icon(
                Icons.close,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
