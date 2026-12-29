import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../../utils/french_text.dart';
import '../agri_form.dart';
import '../agri_notice.dart';
import '../agri_panel.dart';
import '../agri_sheet.dart';

/// Dernière vérification avant de clôturer une campagne. Renvoie le
/// commentaire, vide s'il n'y en a pas, ou `null` si l'on renonce.
class CampaignClosureSheet extends StatefulWidget {
  const CampaignClosureSheet({
    super.key,
    required this.parcelName,
    required this.check,
  });

  final String parcelName;

  /// Réponse du serveur : ce qui est enregistré, ce qui manque.
  final Map<String, dynamic> check;

  @override
  State<CampaignClosureSheet> createState() => _CampaignClosureSheetState();
}

class _CampaignClosureSheetState extends State<CampaignClosureSheet> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Map<Object?, Object?> _part(String name) => switch (widget.check[name]) {
    final Map<Object?, Object?> part => part,
    _ => const {},
  };

  @override
  Widget build(BuildContext context) {
    final counts = _part('compteurs');
    String count(String name) => '${int.tryParse('${counts[name]}') ?? 0}';
    final margin =
        double.tryParse('${_part('margeProvisoireActuelle')['marge']}') ?? 0;
    final warnings = [
      for (final item in widget.check['avertissements'] as List? ?? const [])
        if (item is Map) withAccents('${item['message'] ?? ''}'),
    ].where((message) => message.isNotEmpty).toList();

    return AgriSheet(
      title: 'Clôturer la campagne ?',
      subtitle: widget.parcelName,
      action: FilledButton(
        onPressed: () => Navigator.of(context).pop(_comment.text.trim()),
        child: const Text('Clôturer'),
      ),
      others: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Plus tard'),
        ),
      ],
      children: [
        const Text(
          'Les coûts et la marge deviennent définitifs. Vous pourrez encore corriger une donnée, avec un avertissement.',
          style: AppTextStyles.bodyMedium,
        ),
        AgriPanel(
          children: [
            AgriValueRow(
              'Marge brute actuelle',
              formatMoney(margin, decimals: 0),
              strong: true,
              valueColor: margin < 0 ? AppColors.error : null,
            ),
            AgriValueRow('Opérations réalisées', count('operationsRealisees')),
            AgriValueRow('Opérations prévues', count('operationsPlanifiees')),
            AgriValueRow('Ventes', count('ventesEnregistrees')),
          ],
        ),
        if (warnings.isNotEmpty)
          AgriNotice.points(
            warnings,
            title: 'À vérifier avant de clôturer',
            tone: AgriNoticeTone.warning,
          ),
        AgriTextField(
          controller: _comment,
          label: 'Commentaire',
          optional: true,
          maxLines: 3,
        ),
      ],
    );
  }
}
