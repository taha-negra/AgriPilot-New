import 'package:flutter/material.dart';

import '../../models/operation_costs.dart';
import '../../services/intrants_stock_api.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../../utils/operation_match.dart';
import '../agri_form.dart';
import '../agri_panel.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../edit_scope.dart';
import '../smart_selection_sheet.dart';
import '../../utils/french_text.dart';

/// Ouvre la liste d'articles du stock, avec ce qu'il en reste.
Future<IntrantStockItem?> pickStockItem(
  BuildContext context, {
  required String title,
  required List<IntrantStockItem> items,
  required IntrantStockItem? selected,
  required double Function(IntrantStockItem) available,
  required bool Function(IntrantStockItem) isRecommended,
}) => showSmartSelectionSheet<IntrantStockItem>(
  context,
  title: title,
  selectedValue: selected,
  searchHint: 'Rechercher un article',
  emptyMessage: 'Aucun article trouvé.',
  options: [
    for (final item in items)
      SmartSelectionOption(
        value: item,
        title: withAccents(item.name),
        subtitle: withAccents(
          {
            item.categoryLabel,
            item.subType,
            item.variety,
            item.associatedCulture,
          }.nonNulls.where((text) => text.trim().isNotEmpty).join(', '),
        ),
        meta: '${formatQuantity(available(item))} ${item.unit}',
        recommended: isRecommended(item),
        disabled: available(item) <= 0,
        warning: available(item) <= 0
            ? 'Stock vide'
            : item.alert
            ? 'Bientôt épuisé'
            : null,
        searchText: [
          item.composition,
          item.activeMatter,
          item.brand,
        ].nonNulls.join(' '),
      ),
  ],
);

/// Saisie d'un intrant sorti du stock. Renvoie un [IntrantCost].
class IntrantCostSheet extends StatefulWidget {
  const IntrantCostSheet({
    super.key,
    required this.items,
    required this.available,
    required this.operationCategory,
    this.initial,
  });

  final List<IntrantStockItem> items;

  /// Ce qu'il reste d'un article, une fois retiré le reste de l'opération.
  final double Function(IntrantStockItem) available;
  final String operationCategory;
  final IntrantCost? initial;

  @override
  State<IntrantCostSheet> createState() => _IntrantCostSheetState();
}

class _IntrantCostSheetState extends State<IntrantCostSheet> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  IntrantStockItem? _item;

  @override
  void initState() {
    super.initState();
    final line = widget.initial;
    if (line == null) return;
    _quantity.text = numberInput(line.quantity);
    _item = widget.items
        .where(
          (item) =>
              item.idIntrant == line.id &&
              item.category.apiValue == line.type.toLowerCase(),
        )
        .firstOrNull;
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickStockItem(
      context,
      title: 'Article du stock',
      items: widget.items,
      selected: _item,
      available: widget.available,
      isRecommended: (item) => isUsualIntrant(item, widget.operationCategory),
    );
    if (picked == null || !mounted) return;
    EditScope.mark(context);
    setState(() => _item = picked);
  }

  String? _checkQuantity(String? text) {
    final wrong = checkPositive(text);
    final item = _item;
    if (wrong != null || item == null) return wrong;
    final available = widget.available(item);
    return parseNumber(text!)! > available
        ? 'Il reste ${formatQuantity(available)} ${item.unit} en stock'
        : null;
  }

  void _submit() {
    if (!validateForm(_form)) return;
    Navigator.of(
      context,
    ).pop(IntrantCost.fromItem(_item!, parseNumber(_quantity.text)!));
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final quantity = parseNumber(_quantity.text) ?? 0;
    return Form(
      key: _form,
      child: AgriSheet(
        title: 'Intrant utilisé',
        action: AgriPillButton(
          label: widget.initial == null ? 'Ajouter' : 'Valider',
          onPressed: _submit,
        ),
        children: [
          AgriCheckedField(
            check: () => _item == null ? 'Choisissez un article' : null,
            builder: (error) => AgriPickField(
              label: 'Article du stock',
              value: item == null ? null : withAccents(item.name),
              hint: 'Choisir un article',
              detail: item?.categoryLabel,
              helper:
                  'Il manque un article ? Enregistrez d’abord son achat dans Stock.',
              error: error,
              onTap: _pick,
            ),
          ),
          AgriTextField(
            controller: _quantity,
            label: 'Quantité utilisée',
            unit: item?.unit ?? '',
            validator: _checkQuantity,
            onChanged: (_) => setState(() {}),
          ),
          if (item != null)
            AgriPanel(
              children: [
                AgriValueRow(
                  'En stock',
                  '${formatQuantity(widget.available(item))} ${item.unit}',
                ),
                AgriValueRow(
                  'Prix moyen d’achat',
                  '${formatMoney(item.weightedUnitPrice)} / ${item.unit}',
                ),
                AgriValueRow(
                  'Coût',
                  formatMoney(quantity * item.weightedUnitPrice),
                  strong: true,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
