import 'package:flutter/material.dart';

import '../models/sale_channel.dart';
import '../services/exploitation_api.dart';
import '../services/recolte_api.dart';
import '../services/vente_api.dart';
import '../theme/app_colors.dart';
import '../utils/form_input.dart';
import '../utils/format_helpers.dart';
import '../utils/json_read.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_form_page.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/empty_state.dart';
import '../widgets/form_draft.dart';
import '../widgets/form_result.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/smart_selection_sheet.dart';
import '../models/crop_catalog.dart';

/// Vente d'une récolte : quel lot, combien, à quel prix et avec quels frais.
/// Avec [sale], corrige une vente déjà enregistrée.
class AddSaleScreen extends StatefulWidget {
  const AddSaleScreen({
    super.key,
    required this.exploitation,
    this.parcelId,
    this.lotId,
    this.sale,
  });

  final CreatedExploitation exploitation;

  /// Parcelle ou lot d'où vient la demande, proposé en premier.
  final int? parcelId;
  final int? lotId;
  final ParcelSale? sale;

  @override
  State<AddSaleScreen> createState() => _AddSaleScreenState();
}

class _AddSaleScreenState extends State<AddSaleScreen> with FormDraft {
  static const _knownUnits = {'kg', 'tonne', 'caisse', 'sac'};

  final _form = GlobalKey<FormState>();
  final _api = VenteApi();

  late final _sale = widget.sale;
  late final _quantity = _amountField(_sale?.quantity);
  late final _amount = _amountField(_sale?.totalAmountMad);
  late final _transport = _feeField(_sale?.coutTransport);
  late final _packaging = _feeField(_sale?.coutEmballage);
  late final _commission = _feeField(_sale?.coutCommission);
  late final _handling = _feeField(_sale?.coutManutention);
  late final _otherFees = _feeField(_sale?.autresChargesVente);
  late final _buyer = TextEditingController(text: _sale?.buyer);
  late final _otherChannel = TextEditingController(
    text: _sale?.otherSalesChannel,
  );
  late final _note = TextEditingController(text: _sale?.note);

  List<HarvestLot>? _lots;
  String? _error;
  HarvestLot? _lot;
  LotUnitCost? _lotCost;
  late DateTime _date = DateUtils.dateOnly(
    readDate(_sale?.saleDate) ?? DateTime.now(),
  );
  late String? _channel = _sale?.salesChannel;
  bool _isSaving = false;

  /// Le lot a été supprimé depuis : la vente se corrige sans toucher au stock.
  bool get _hasNoLot => _sale != null && _sale.lotId == null;

  static TextEditingController _amountField(double? value) =>
      TextEditingController(text: numberInput(value));

  static TextEditingController _feeField(double? value) =>
      _amountField(value == 0 ? null : value);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final fields = draftFields.values.toList();
    super.dispose();
    for (final field in fields) {
      field.dispose();
    }
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await RecolteApi().findLotsByExploitation(
        widget.exploitation.id,
      );
      if (!mounted) return;
      final lots = [
        for (final lot in rows)
          if (_available(lot) > 0) lot,
      ];
      final wanted = _sale?.lotId ?? widget.lotId;
      setState(() {
        _lots = lots;
        _lot = lots.where((lot) => lot.id == wanted).firstOrNull;
        if (_sale == null) {
          _lot ??=
              lots
                  .where((lot) => lot.parcelId == widget.parcelId)
                  .firstOrNull ??
              (lots.length == 1 ? lots.single : null);
        }
      });
      await startDraft();
      await _loadLotCost();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Vos récoltes n’ont pas pu se charger.');
    }
  }

  /// Le coût du lot sert seulement à montrer la marge : sans lui, la vente
  /// s'enregistre quand même.
  Future<void> _loadLotCost() async {
    final lot = _lot;
    if (lot == null || !mounted) return;
    LotUnitCost? cost;
    try {
      cost = await _api.getLotUnitCost(lot.id);
    } catch (_) {
      cost = null;
    }
    if (mounted && _lot == lot) setState(() => _lotCost = cost);
  }

  // --- Brouillon -----------------------------------------------------------

  @override
  String? get draftKey =>
      _sale == null ? 'sale.${widget.exploitation.id}' : null;

  @override
  Map<String, TextEditingController> get draftFields => {
    'quantity': _quantity,
    'amount': _amount,
    'transport': _transport,
    'emballage': _packaging,
    'commission': _commission,
    'manutention': _handling,
    'autresCharges': _otherFees,
    'buyer': _buyer,
    'otherChannel': _otherChannel,
    'note': _note,
  };

  @override
  Map<String, Object?> get draftChoices => {
    'lotId': _lot?.id,
    'saleDate': _date.toIso8601String(),
    'channel': _channel,
  };

  @override
  void restoreChoices(Map<String, dynamic> choices) {
    final id = readInt(choices['lotId']);
    // Un lot demandé depuis le stock passe avant celui du brouillon.
    if (widget.lotId == null) {
      _lot = _lots?.where((lot) => lot.id == id).firstOrNull ?? _lot;
    }
    _date = readDate(choices['saleDate']) ?? _date;
    _channel = readText(choices['channel']);
  }

  // --- Calcul --------------------------------------------------------------

  String get _unit => _lot?.unit ?? _sale?.unit ?? 'kg';

  /// Quantité qu'on peut vendre dans ce lot : son reste, plus ce que la vente
  /// corrigée en avait déjà pris.
  double _available(HarvestLot lot) =>
      lot.remainingQuantity + (lot.id == _sale?.lotId ? _sale!.quantity : 0);

  double get _fees => [
    _transport,
    _packaging,
    _commission,
    _handling,
    _otherFees,
  ].fold(0, (sum, field) => sum + (parseNumber(field.text) ?? 0));

  double? get _received {
    final amount = parseNumber(_amount.text);
    return amount == null ? null : amount - _fees;
  }

  String? _checkQuantity(String? text) {
    final wrong = checkPositive(text);
    if (wrong != null) return wrong;
    final lot = _lot;
    if (lot == null || parseNumber(text!)! <= _available(lot)) return null;
    final left = '${formatQuantity(_available(lot))} $_unit';
    return lot.id == _sale?.lotId
        ? 'Au plus $left avec ce lot'
        : 'Il reste $left dans ce lot';
  }

  // --- Actions -------------------------------------------------------------

  static String _lotDetail(HarvestLot lot) => [
    for (final name in [lot.culture, ?lot.variety]) CropCatalog.labelOf(name),
    'reste ${formatQuantity(lot.remainingQuantity)} ${lot.unit}',
  ].join(', ');

  Future<void> _pickLot() async {
    final picked = await showSmartSelectionSheet<HarvestLot>(
      context,
      title: 'Quelle récolte vendez-vous ?',
      selectedValue: _lot,
      searchHint: 'Rechercher une parcelle, une culture ou un lot',
      emptyMessage: 'Aucune récolte ne correspond.',
      options: [
        for (final lot in _lots!)
          SmartSelectionOption(
            value: lot,
            title: lot.parcelName ?? lot.lotNumber,
            subtitle: _lotDetail(lot),
            meta: [
              if (lot.date != null) 'Récolté le ${formatDateFr(lot.date)}',
              lot.lotNumber,
            ].join(', '),
            leading: ParcelThumbnail(
              parcelId: lot.parcelId,
              parcelName: lot.parcelName,
              size: 40,
            ),
            searchText: [
              ?lot.quality,
              ?lot.storageLocation,
              ?lot.note,
            ].join(' '),
          ),
      ],
    );
    if (picked == null || picked == _lot) return;
    answer(() {
      _lot = picked;
      _lotCost = null;
    });
    await _loadLotCost();
  }

  Future<void> _save() async {
    if (_isSaving || !validateForm(_form)) return;
    setState(() => _isSaving = true);
    try {
      final isKnownUnit = _knownUnits.contains(_unit);
      await _api.saveSale(
        saleId: _sale?.id,
        lotId: _lot?.id,
        saleDate: apiDate(_date)!,
        quantity: parseNumber(_quantity.text)!,
        unit: isKnownUnit ? _unit : 'autre',
        otherUnitLabel: isKnownUnit ? null : _unit,
        totalAmountMad: parseNumber(_amount.text)!,
        coutTransport: parseNumber(_transport.text),
        coutEmballage: parseNumber(_packaging.text),
        coutCommission: parseNumber(_commission.text),
        coutManutention: parseNumber(_handling.text),
        autresChargesVente: parseNumber(_otherFees.text),
        buyer: _buyer.text,
        salesChannel: _channel,
        otherSalesChannel: _channel == 'autre' ? _otherChannel.text : null,
        note: _note.text,
      );
      await closeDraft();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is VenteApiException
            ? error.message
            : 'La vente n’a pas pu être enregistrée. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  // --- Affichage -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final received = _received;
    return AgriFormPage(
      title: _sale == null ? 'Ajouter une vente' : 'Modifier la vente',
      formKey: _form,
      keepsDraft: _sale == null,
      hasChanges:
          _sale != null &&
          (_lot?.id != _sale.lotId ||
              _channel != _sale.salesChannel ||
              apiDate(_date) != apiDate(readDate(_sale.saleDate))),
      placeholder: _error != null
          ? AgriErrorState(message: _error!, onRetry: _load)
          : _lots == null
          ? const AgriListSkeleton(rows: 6)
          : _lots!.isEmpty && !_hasNoLot
          ? const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Aucune récolte à vendre',
              subtitle:
                  'Une vente sort d’une récolte en stock. Enregistrez d’abord la récolte dans Opérations.',
            )
          : null,
      summary: FormResult(
        label: 'Reçu après frais',
        value: received == null ? '--' : formatMoney(received),
      ),
      action: AgriPillButton(
        label: 'Enregistrer',
        busy: _isSaving,
        onPressed: _save,
      ),
      children: [
        ?buildDraftNotice(),
        _buildSale(),
        _buildFees(),
        if (_lot != null) _buildMargin(),
        _buildBuyer(),
      ],
    );
  }

  Widget _buildSale() {
    final lot = _lot;
    return AgriFormSection(
      title: 'Ce que vous vendez',
      children: [
        AgriCheckedField(
          check: () =>
              _lot == null && !_hasNoLot ? 'Choisissez une récolte' : null,
          builder: (error) => AgriPickField(
            label: 'Récolte',
            value: lot == null ? null : lot.parcelName ?? lot.lotNumber,
            hint: _hasNoLot
                ? 'Récolte supprimée depuis'
                : 'Choisir une récolte en stock',
            detail: lot == null ? null : _lotDetail(lot),
            leading: lot == null
                ? null
                : ParcelThumbnail(
                    parcelId: lot.parcelId,
                    parcelName: lot.parcelName,
                    size: 34,
                  ),
            error: error,
            onTap: _pickLot,
          ),
        ),
        AgriDateField(
          label: 'Date de la vente',
          value: _date,
          firstDate: DateTime(2020),
          onChanged: (date) => answer(() => _date = date!),
        ),
        AgriFieldRow([
          AgriTextField(
            controller: _quantity,
            label: 'Quantité vendue',
            unit: _unit,
            validator: _checkQuantity,
            onChanged: (_) => setState(() {}),
          ),
          AgriTextField(
            controller: _amount,
            label: 'Montant de la vente',
            unit: moneySymbol,
            helper: 'Avant de retirer les frais.',
            validator: checkAmount,
            onChanged: (_) => setState(() {}),
          ),
        ]),
      ],
    );
  }

  Widget _buildFees() {
    AgriTextField fee(TextEditingController field, String label) =>
        AgriTextField(
          controller: field,
          label: label,
          unit: moneySymbol,
          validator: checkOptionalNumber,
          onChanged: (_) => setState(() {}),
        );
    return AgriFormSection(
      title: 'Les frais de vente',
      text: 'Facultatif. Laissez vide ce que vous n’avez pas payé.',
      children: [
        AgriFieldRow([
          fee(_transport, 'Transport'),
          fee(_packaging, 'Emballage'),
        ]),
        AgriFieldRow([
          fee(_commission, 'Commission'),
          fee(_handling, 'Manutention'),
        ]),
        fee(_otherFees, 'Autres frais'),
      ],
    );
  }

  Widget _buildMargin() {
    final quantity = parseNumber(_quantity.text) ?? 0;
    final amount = parseNumber(_amount.text);
    final price = quantity > 0 && amount != null ? amount / quantity : null;
    final fees = quantity > 0 ? _fees / quantity : 0.0;
    final cost =
        _lotCost?.coutProductionUnitaire ?? _lotCost?.coutRevientUnitaire;
    final margin = price == null || cost == null ? null : price - fees - cost;
    final usualPrice = _lotCost?.prixVenteMoyen;
    String perUnit(double? value) =>
        value == null ? '--' : '${formatMoney(value)}/$_unit';
    return AgriFormSection(
      title: 'Ce que cette vente rapporte',
      children: [
        AgriPanel(
          children: [
            AgriValueRow('Prix de vente', perUnit(price)),
            if (usualPrice != null)
              AgriValueRow(
                'Prix moyen des ventes de ce lot',
                perUnit(usualPrice),
              ),
            if (fees > 0) AgriValueRow('Frais de vente', perUnit(-fees)),
            AgriValueRow(
              'Coût de production',
              cost == null ? 'Pas encore connu' : perUnit(-cost),
            ),
            if (margin != null)
              AgriValueRow(
                margin < 0 ? 'Perte' : 'Marge',
                perUnit(margin),
                strong: true,
                valueColor: margin < 0 ? AppColors.error : null,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildBuyer() {
    return AgriFormSection(
      title: 'L’acheteur',
      children: [
        AgriTextField(
          controller: _buyer,
          label: 'Nom de l’acheteur',
          optional: true,
        ),
        AgriSelect<String>(
          label: 'Où avez-vous vendu ?',
          optional: true,
          value: _channel,
          options: saleChannels,
          emptyLabel: 'Non précisé',
          onChanged: (channel) => answer(() => _channel = channel),
        ),
        if (_channel == 'autre')
          AgriTextField(
            controller: _otherChannel,
            label: 'Précisez',
            validator: checkRequired,
          ),
        AgriTextField(
          controller: _note,
          label: 'Remarque',
          optional: true,
          maxLines: 3,
        ),
      ],
    );
  }
}
