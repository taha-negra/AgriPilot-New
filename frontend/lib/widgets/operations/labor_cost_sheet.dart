import 'package:flutter/material.dart';

import '../../models/operation_costs.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../agri_form.dart';
import '../agri_panel.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../../theme/app_spacing.dart';

/// Saisie de la main-d'œuvre payée pour une opération. Renvoie un [LaborCost].
class LaborCostSheet extends StatefulWidget {
  const LaborCostSheet({super.key, this.initial});

  final LaborCost? initial;

  @override
  State<LaborCostSheet> createState() => _LaborCostSheetState();
}

class _LaborCostSheetState extends State<LaborCostSheet> {
  final _form = GlobalKey<FormState>();
  final _people = TextEditingController();
  final _hours = TextEditingController();
  final _paid = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final line = widget.initial;
    if (line == null) return;
    final people = line.people ?? 1;
    _people.text = '$people';
    _hours.text = numberInput(line.hours / people);
    _paid.text = numberInput(line.totalPaid);
    _note.text = line.note ?? '';
  }

  @override
  void dispose() {
    for (final field in [_people, _hours, _paid, _note]) {
      field.dispose();
    }
    super.dispose();
  }

  LaborCost get _line {
    final people = int.tryParse(_people.text.trim()) ?? 0;
    return LaborCost(
      people: people,
      hours: people * (parseNumber(_hours.text) ?? 0),
      totalPaid: parseNumber(_paid.text) ?? 0,
      note: typedText(_note.text),
    );
  }

  static String? _checkPeople(String? text) {
    if ((text ?? '').trim().isEmpty) return 'À remplir';
    final people = int.tryParse(text!.trim());
    return people == null || people < 1
        ? 'Écrivez un nombre entier, par exemple 4'
        : null;
  }

  void _refresh(String _) => setState(() {});

  void _submit() {
    if (validateForm(_form)) Navigator.of(context).pop(_line);
  }

  @override
  Widget build(BuildContext context) {
    final line = _line;
    return Form(
      key: _form,
      child: AgriSheet(
        title: 'Main-d’œuvre occasionnelle',
        subtitle: 'Les ouvriers permanents sont comptés à part.',
        action: AgriPillButton(
          label: widget.initial == null ? 'Ajouter' : 'Valider',
          onPressed: _submit,
        ),
        children: [
          AgriFieldRow([
            AgriTextField(
              controller: _people,
              // Sur une ligne, comme le champ voisin.
              label: AppSpacing.isPhone(context)
                  ? 'Personnes'
                  : 'Nombre de personnes',
              keyboardType: TextInputType.number,
              validator: _checkPeople,
              onChanged: _refresh,
            ),
            AgriTextField(
              controller: _hours,
              label: 'Heures par personne',
              unit: 'h',
              validator: checkPositive,
              onChanged: _refresh,
            ),
          ]),
          AgriTextField(
            controller: _paid,
            label: 'Montant payé en tout',
            unit: moneySymbol,
            validator: checkAmount,
            onChanged: _refresh,
          ),
          AgriTextField(
            controller: _note,
            label: 'Remarque',
            optional: true,
            maxLines: 3,
          ),
          if (line.hours > 0)
            AgriPanel(
              children: [
                AgriValueRow(
                  'Temps de travail',
                  '${formatQuantity(line.hours)} h',
                ),
                AgriValueRow(
                  'Coût horaire',
                  formatCostPerHour(line.hourlyCost),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
