import 'package:flutter/material.dart';

import '../../models/crop_catalog.dart';
import '../../theme/app_colors.dart';
import '../agri_form.dart';
import '../agri_notice.dart';
import '../agri_sheet.dart';

/// Demande d'écrire le nom de la parcelle avant de tout effacer. Renvoie
/// `true` si la personne confirme.
class DeleteParcelSheet extends StatefulWidget {
  const DeleteParcelSheet({super.key, required this.parcelName});

  final String parcelName;

  @override
  State<DeleteParcelSheet> createState() => _DeleteParcelSheetState();
}

class _DeleteParcelSheetState extends State<DeleteParcelSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _matches =>
      CropCatalog.searchKey(_name.text) ==
      CropCatalog.searchKey(widget.parcelName);

  @override
  Widget build(BuildContext context) {
    return AgriSheet(
      title: 'Supprimer la parcelle ?',
      subtitle: widget.parcelName,
      action: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.error),
        onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
        child: const Text('Supprimer'),
      ),
      others: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
      children: [
        const AgriNotice(
          'Ses campagnes, opérations, récoltes et ventes seront effacées avec elle, et vos marges passées vont changer.',
          title: 'Cette action est définitive',
          tone: AgriNoticeTone.warning,
        ),
        AgriTextField(
          controller: _name,
          label: 'Pour confirmer, écrivez le nom de la parcelle',
          hint: widget.parcelName,
          helper:
              'Pour changer de culture, clôturez plutôt la campagne, puis commencez-en une nouvelle.',
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }
}
