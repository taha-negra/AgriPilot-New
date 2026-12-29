import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'agri_panel.dart';

/// Emplacement d'un contenu qui se charge : la page garde sa forme au lieu de
/// se vider.
class AgriSkeleton extends StatelessWidget {
  const AgriSkeleton({super.key, this.width, required this.height});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
    );
  }
}

/// Liste en cours de chargement.
class AgriListSkeleton extends StatelessWidget {
  const AgriListSkeleton({super.key, this.rows = 4});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement en cours',
      child: AgriPanel(
        children: [
          for (var i = 0; i < rows; i += 1)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  AgriSkeleton(width: 40, height: 40),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AgriSkeleton(width: 150, height: 12),
                        SizedBox(height: 8),
                        AgriSkeleton(width: 96, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
