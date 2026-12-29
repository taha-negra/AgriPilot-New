import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/agri_panel.dart';
import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/vente_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_page_body.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/live_server_data.dart';
import '../models/sale_channel.dart';
import 'add_sale_screen.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/agri_fade.dart';
import '../widgets/campaign_years.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.parcel,
    this.availableParcels = const [],
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel? parcel;
  final List<FarmParcel> availableParcels;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> with LiveServerData {
  final _api = VenteApi();

  bool _isLoading = true;
  String? _error;
  List<ParcelSale> _sales = const [];

  /// Campagne choisie. Sans choix, la plus récente.
  int? _year;

  bool get _canCreateSale => widget.exploitation.id > 0;

  @override
  List<String> get serverData => const ['/ventes/exploitation/'];

  @override
  Future<void> reloadQuietly() => _loadSales();

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
    final exploitationId = widget.exploitation.id;
    if (exploitationId <= 0) {
      setState(() {
        _isLoading = false;
        _error =
            "L'exploitation doit être enregistrée avant de saisir une vente.";
      });
      return;
    }
    setState(() {
      _isLoading = _sales.isEmpty;
      _error = null;
    });
    try {
      final sales = await _api.findByExploitation(exploitationId);
      if (!mounted) return;
      setState(() {
        _sales = sales;
        _isLoading = false;
      });
    } on VenteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des ventes impossible.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openSaleDetail(ParcelSale sale) async {
    final action = await showAgriSheet<_SaleAction>(
      context,
      builder: (sheetContext) => AgriSheet(
        leading: ParcelThumbnail(parcelName: sale.sourceParcel, size: 40),
        title: sale.product,
        subtitle: [?sale.sourceParcel, formatDateFr(sale.saleDate)].join(', '),
        spacing: 0,
        action: FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(_SaleAction.edit),
          child: const Text('Modifier'),
        ),
        others: [
          OutlinedButton(
            onPressed: () => Navigator.of(sheetContext).pop(_SaleAction.delete),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Supprimer'),
          ),
        ],
        children: _saleDetail(sale),
      ),
    );
    if (!mounted) return;
    return switch (action) {
      _SaleAction.edit => _editSale(sale),
      _SaleAction.delete => _deleteSale(sale),
      null => null,
    };
  }

  Future<void> _editSale(ParcelSale sale) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddSaleScreen(exploitation: widget.exploitation, sale: sale),
      ),
    );
    if (saved == true) await _showSaved('Vente modifiée.');
  }

  Future<void> _deleteSale(ParcelSale sale) async {
    final quantity = '${formatQuantity(sale.quantity)} ${sale.unit}';
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer cette vente ?',
      message: [
        'Elle ne comptera plus dans vos marges.',
        if (sale.lotId != null) 'Les $quantity vendus reviennent en stock.',
      ].join(' '),
      confirmLabel: 'Supprimer',
    );
    if (confirmed != true) return;
    try {
      await _api.deleteSale(sale.id);
      await _showSaved('Vente supprimée.');
    } catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        error is VenteApiException
            ? error.message
            : 'La vente n’a pas pu être supprimée. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  Future<void> _showSaved(String message) async {
    await _loadSales();
    if (!mounted) return;
    AgriSnackBar.show(context, message, type: AgriSnackType.success);
  }

  Future<void> _openAddSale() async {
    if (!_canCreateSale) {
      AgriSnackBar.show(
        context,
        "L'exploitation doit être enregistrée avant de saisir une vente.",
        type: AgriSnackType.warning,
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddSaleScreen(
          exploitation: widget.exploitation,
          parcelId: widget.parcel?.backendId,
        ),
      ),
    );
    if (saved == true) await _showSaved('Vente enregistrée.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Ventes',
              primaryAction: _canCreateSale
                  ? AgriPageAction(
                      label: 'Ajouter une vente',
                      onPressed: _openAddSale,
                    )
                  : null,
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadSales,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(step: _isLoading, children: _buildContent()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent() {
    if (_isLoading) return const [AgriListSkeleton(rows: 6)];
    if (_error != null) {
      return [
        AgriErrorState(
          message: _error!,
          onRetry: _canCreateSale ? _loadSales : null,
        ),
      ];
    }
    if (_sales.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Aucune vente pour le moment',
          subtitle:
              'Une vente se fait à partir d’un lot récolté. Enregistrez d’abord une récolte dans Opérations.',
        ),
      ];
    }
    final years = campaignYears(_sales.map((sale) => sale.saleDate));
    final year = years.contains(_year) ? _year : years.firstOrNull;
    final sales = [
      for (final sale in _sales)
        if (year == null || campaignYearOf(sale.saleDate) == year) sale,
    ];
    double sum(double Function(ParcelSale sale) amount) =>
        sales.fold(0, (total, sale) => total + amount(sale));
    final amount = sum((sale) => sale.totalAmountMad);
    final fees = sum((sale) => sale.totalChargesVente ?? 0);
    // Des kilos et des caisses ne s'additionnent pas.
    final units = {for (final sale in sales) sale.unit};
    final quantity = units.length == 1
        ? ', ${formatNumber(sum((sale) => sale.quantity), decimals: 0)} ${units.first}'
        : '';
    return [
      if (years.length > 1) ...[
        CampaignYearChips(
          years: years,
          selected: year!,
          onSelect: (year) => setState(() => _year = year),
        ),
        const SizedBox(height: 16),
      ],
      AgriFade.list(
        step: -(year ?? 0),
        slides: true,
        children: [
          AgriFigures([
            AgriFigure(
              label: 'Montant des ventes',
              value: formatMoney(amount, decimals: 0),
              note: '${countLabel(sales.length, 'vente')}$quantity',
            ),
            AgriFigure(
              label: 'Frais de vente',
              value: formatMoney(fees, decimals: 0),
              note: 'transport, emballage, commission',
            ),
            AgriFigure(
              label: 'Reçu après frais',
              value: formatMoney(amount - fees, decimals: 0),
            ),
          ]),
          const SizedBox(height: 16),
          _SalesTable(sales: sales, onOpen: _openSaleDetail),
        ],
      ),
    ];
  }
}

enum _SaleAction { edit, delete }

List<Widget> _saleDetail(ParcelSale sale) {
  final charges = {
    'Transport': sale.coutTransport,
    'Emballage': sale.coutEmballage,
    'Commission': sale.coutCommission,
    'Manutention': sale.coutManutention,
    'Autres frais': sale.autresChargesVente,
  }..removeWhere((_, amount) => amount == null || amount <= 0);
  final margin = sale.margeNetteUnitaireMad;
  final note = sale.note?.trim() ?? '';

  return [
    AgriPanel(
      children: [
        AgriValueRow(
          'Quantité',
          '${formatQuantity(sale.quantity)} ${sale.unit}',
        ),
        AgriValueRow(
          'Prix unitaire',
          '${formatMoney(sale.unitPriceMad)}/${sale.unit}',
        ),
        AgriValueRow(
          'Montant de la vente',
          formatMoney(sale.totalAmountMad),
          strong: charges.isEmpty,
        ),
        for (final MapEntry(key: label, value: amount) in charges.entries)
          AgriValueRow(label, '−${formatMoney(amount)}'),
        if (charges.isNotEmpty)
          AgriValueRow(
            'Montant net reçu',
            formatMoney(sale.montantNetRecuMad),
            strong: true,
          ),
      ],
    ),
    if (sale.coutProductionUnitaireMad != null ||
        sale.coutRevientUnitaireMad != null ||
        margin != null) ...[
      const SizedBox(height: 14),
      AgriPanelTitle('Rentabilité par ${sale.unit}'),
      AgriPanel(
        children: [
          if (sale.coutProductionUnitaireMad != null)
            AgriValueRow(
              'Coût de production',
              formatMoney(sale.coutProductionUnitaireMad),
            ),
          if (sale.coutRevientUnitaireMad != null)
            AgriValueRow(
              'Coût de revient',
              formatMoney(sale.coutRevientUnitaireMad),
            ),
          if (margin != null)
            AgriValueRow(
              'Marge nette',
              formatMoney(margin),
              strong: true,
              valueColor: margin < 0 ? AppColors.error : null,
            ),
        ],
      ),
    ],
    if (sale.buyer != null ||
        sale.salesChannel != null ||
        sale.lotNumber != null) ...[
      const SizedBox(height: 14),
      const AgriPanelTitle('Acheteur et lot'),
      AgriPanel(
        children: [
          if (sale.buyer != null) AgriValueRow('Acheteur', sale.buyer!),
          if (sale.salesChannel != null)
            AgriValueRow(
              'Canal de vente',
              sale.otherSalesChannel ??
                  saleChannels[sale.salesChannel] ??
                  sale.salesChannel!,
            ),
          if (sale.lotNumber != null)
            AgriValueRow('Lot de stock', sale.lotNumber!),
        ],
      ),
    ],
    if (note.isNotEmpty) ...[
      const SizedBox(height: 14),
      const AgriPanelTitle('Remarque'),
      Text(note, style: AppTextStyles.bodyMedium),
    ],
  ];
}

class _SalesTable extends StatelessWidget {
  const _SalesTable({required this.sales, required this.onOpen});

  final List<ParcelSale> sales;
  final ValueChanged<ParcelSale> onOpen;

  static String _quantity(ParcelSale sale) =>
      '${formatNumber(sale.quantity, decimals: 0)}\u00a0${sale.unit}';

  static String _unitPrice(ParcelSale sale) =>
      '${formatMoney(sale.unitPriceMad)}/${sale.unit}';

  static String _amount(double? value) =>
      value == null || value <= 0 ? '—' : formatMoney(value, decimals: 0);

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<ParcelSale>(
      rows: sales,
      onOpen: onOpen,
      columns: [
        AgriTableColumn(
          label: 'Produit',
          flex: 4,
          cell: (sale) => AgriNameCell(
            sale.product,
            leading: ParcelThumbnail(parcelName: sale.sourceParcel, size: 40),
            detail: sale.sourceParcel,
          ),
        ),
        AgriTableColumn(
          label: 'Date',
          cell: (sale) => AgriTextCell(formatDateFr(sale.saleDate)),
        ),
        AgriTableColumn(
          label: 'Quantité',
          numeric: true,
          cell: (sale) => AgriTextCell(_quantity(sale)),
        ),
        AgriTableColumn(
          label: 'Prix unitaire',
          numeric: true,
          cell: (sale) => AgriTextCell(_unitPrice(sale)),
        ),
        AgriTableColumn(
          label: 'Frais',
          numeric: true,
          cell: (sale) => AgriTextCell(_amount(sale.totalChargesVente)),
        ),
        AgriTableColumn(
          label: 'Montant',
          numeric: true,
          cell: (sale) =>
              AgriTextCell(_amount(sale.totalAmountMad), strong: true),
        ),
      ],
      trailingWidth: 32,
      trailing: (_) => const AgriRowChevron(),
      compact: (sale) => AgriListRow(
        leading: ParcelThumbnail(parcelName: sale.sourceParcel, size: 40),
        title: sale.product,
        subtitle:
            '${_quantity(sale)} à ${_unitPrice(sale)}, ${formatDateFr(sale.saleDate)}',
        value: _amount(sale.totalAmountMad),
        onTap: () => onOpen(sale),
      ),
    );
  }
}
