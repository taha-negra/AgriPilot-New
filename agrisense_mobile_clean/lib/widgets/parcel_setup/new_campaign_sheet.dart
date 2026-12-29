import 'package:flutter/material.dart';

import '../../models/crop_catalog.dart';
import '../../models/farm_parcel.dart';
import '../../services/parcelle_api.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/french_text.dart';
import '../agri_form.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../agri_snackbar.dart';
import 'parcel_form.dart';

/// Commence la culture suivante sur une parcelle clôturée. Renvoie `true` une
/// fois la campagne enregistrée.
class NewCampaignSheet extends StatefulWidget {
  const NewCampaignSheet({
    super.key,
    required this.parcel,
    required this.onStart,
    this.grownCrops = const [],
  });

  final FarmParcel parcel;
  final Future<void> Function(GrownCrop grown, DateTime start) onStart;
  final List<GrownCrop> grownCrops;

  @override
  State<NewCampaignSheet> createState() => _NewCampaignSheetState();
}

class _NewCampaignSheetState extends State<NewCampaignSheet> {
  late final _crop = ParcelFormController(
    name: widget.parcel.name,
    grownCrops: widget.grownCrops,
  );
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  bool _isSaving = false;

  @override
  void dispose() {
    _crop.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final grown = _crop.submitCrop();
    if (grown == null) return;
    setState(() => _isSaving = true);
    try {
      await widget.onStart(grown, _start);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is ParcelleApiException
            ? withAccents(error.message)
            : 'La campagne n’a pas pu commencer. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.parcel.details.culture;
    final today = DateTime.now();
    return AgriSheet(
      title: 'Nouvelle campagne',
      subtitle: widget.parcel.name,
      action: AgriPillButton(
        label: 'Commencer',
        busy: _isSaving,
        onPressed: _save,
      ),
      others: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Annuler'),
        ),
      ],
      children: [
        Text(
          [
            'La campagne terminée et son bilan restent dans la fiche de la parcelle.',
            if (last != null)
              '${CropCatalog.labelOf(last)} sera notée comme culture précédente.',
          ].join(' '),
          style: AppTextStyles.bodyMedium,
        ),
        CropFields(controller: _crop),
        AgriDateField(
          label: 'Début de la campagne',
          value: _start,
          firstDate: DateTime(2020),
          lastDate: DateTime(today.year + 1, today.month, today.day),
          helper: 'Les travaux à partir de ce jour comptent pour elle.',
          onChanged: (date) => setState(() => _start = date!),
        ),
      ],
    );
  }
}
