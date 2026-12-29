import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_page_body.dart';
import '../theme/app_text_styles.dart';
import '../utils/french_text.dart';
import '../widgets/agri_panel.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_status_badge.dart';
import '../models/crop_catalog.dart';
import '../widgets/agri_fade.dart';

class MarginDetailsScreen extends StatefulWidget {
  const MarginDetailsScreen({
    super.key,
    required this.user,
    required this.parcel,
    required this.year,
  });

  final AppUser user;
  final FarmParcel parcel;
  final int year;

  @override
  State<MarginDetailsScreen> createState() => _MarginDetailsScreenState();
}

class _MarginDetailsScreenState extends State<MarginDetailsScreen>
    with LiveServerData {
  final _api = EconomicMarginApi();

  bool _isLoading = true;
  String? _error;
  EconomicMarginDetails? _details;

  @override
  List<String> get serverData => const ['/gestion-economique/parcelles/'];

  @override
  Future<void> reloadQuietly() => _loadDetails();

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final parcelId = widget.parcel.backendId;
    if (parcelId == null) {
      setState(() {
        _isLoading = false;
        _error =
            'Cette parcelle doit être enregistrée pour afficher le détail.';
      });
      return;
    }
    setState(() {
      _isLoading = _details == null;
      _error = null;
    });
    try {
      final details = await _api.marginDetails(
        parcelId: parcelId,
        year: widget.year,
      );
      if (!mounted) return;
      setState(() {
        _details = details;
        _isLoading = false;
      });
    } on EconomicMarginApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement du détail de marge impossible.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: 'Détail de la marge'),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadDetails,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton()
                        else if (_error != null)
                          AgriErrorState(
                            message: _error!,
                            onRetry: _loadDetails,
                          )
                        else if (_details == null)
                          const EmptyState(
                            icon: Icons.analytics_outlined,
                            title: 'Aucune donnée économique',
                            subtitle:
                                'Aucune donnée économique disponible pour cette parcelle.',
                          )
                        else ...[
                          _Summary(details: _details!),
                          const SizedBox(height: 14),
                          _Charges(details: _details!),
                          const SizedBox(height: 14),
                          _Sales(sales: _details!.sales),
                          const SizedBox(height: 14),
                          _Costs(costs: _details!.costs),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.details});

  final EconomicMarginDetails details;

  @override
  Widget build(BuildContext context) {
    final net = details.completeMargin;
    final isFinal = details.status.toUpperCase().startsWith('FINAL');
    Color? lossColor(double value) => value < 0 ? AppColors.error : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailHeader(
          leading: ParcelThumbnail(
            parcelId: details.parcelId,
            parcelName: details.parcelName,
            size: 40,
          ),
          title: details.parcelName,
          subtitle: [
            for (final name in [?details.culture, ?details.variety])
              CropCatalog.labelOf(name),
            if (details.year != null) 'campagne ${details.year}',
          ].join(', '),
          trailing: AgriStatusBadge(
            label: isFinal ? 'Final' : 'Provisoire',
            tone: isFinal ? AgriBadgeTone.success : AgriBadgeTone.neutral,
          ),
        ),
        const SizedBox(height: 16),
        AgriPanel(
          children: [
            AgriValueRow('Surface', formatHectares(details.surface)),
            AgriValueRow('Recettes', formatMoney(details.revenue)),
            AgriValueRow(
              'Marge brute',
              formatMoney(details.grossMargin),
              valueColor: lossColor(details.grossMargin),
            ),
            if (net != null)
              AgriValueRow(
                'Marge nette',
                formatMoney(net),
                valueColor: lossColor(net),
                strong: true,
              )
            else
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'La marge nette apparaîtra quand la main-d’œuvre permanente sera répartie sur cette campagne.',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Tout ce qui est retiré des recettes, avec le total.
class _Charges extends StatelessWidget {
  const _Charges({required this.details});

  final EconomicMarginDetails details;

  @override
  Widget build(BuildContext context) {
    final summary = details.chargeSummary;
    final salesCharges = details.sales.fold<double>(
      0,
      (sum, sale) => sum + (sale.chargesVente ?? 0),
    );
    final permanent = summary.permanentLabor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AgriPanelTitle('Charges'),
        AgriPanel(
          children: [
            AgriValueRow('Intrants', formatMoney(summary.intrants)),
            AgriValueRow('Équipements', formatMoney(summary.equipment)),
            AgriValueRow('Carburant', formatMoney(summary.fuel)),
            AgriValueRow(
              'Main-d’œuvre occasionnelle',
              formatMoney(summary.occasionalLabor),
            ),
            if (summary.others != 0)
              AgriValueRow('Autres', formatMoney(summary.others)),
            AgriValueRow('Charges de vente', formatMoney(salesCharges)),
            AgriValueRow(
              'Main-d’œuvre permanente',
              permanent == null ? 'Non disponible' : formatMoney(permanent),
            ),
            AgriValueRow(
              'Total',
              formatMoney(
                details.directCosts + salesCharges + (permanent ?? 0),
              ),
              strong: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _Sales extends StatelessWidget {
  const _Sales({required this.sales});

  final List<EconomicMarginSaleDetail> sales;

  /// Sur téléphone, le net passe à la ligne au lieu d'être coupé.
  static List<String> _fees(EconomicMarginSaleDetail sale, bool phone) {
    final fees = sale.chargesVente ?? 0;
    if (fees <= 0) return const [];
    final paid = formatMoney(fees);
    final net = formatMoney(sale.montantNet ?? sale.totalAmount - fees);
    return phone
        ? ['Frais de vente $paid', 'Montant net $net']
        : ['Frais de vente $paid, soit $net net'];
  }

  @override
  Widget build(BuildContext context) {
    final phone = AppSpacing.isPhone(context);
    return _Section(
      title: 'Ventes',
      detail: countLabel(sales.length, 'vente'),
      emptyMessage: 'Aucune vente enregistrée pour cette parcelle.',
      rows: [
        for (final sale in sales)
          _LineRow(
            title: sale.product,
            amount: sale.totalAmount,
            lines: [
              '${formatQuantity(sale.quantity)} ${sale.unit} à ${formatMoney(sale.unitPrice)}/${sale.unit}',
              [formatDateFr(sale.date), ?sale.client].join(', '),
              ..._fees(sale, phone),
              if (sale.margeNetteUnitaire != null)
                'Marge nette ${formatMoney(sale.margeNetteUnitaire)}/${sale.unit}',
            ],
          ),
      ],
    );
  }
}

class _Costs extends StatelessWidget {
  const _Costs({required this.costs});

  final List<EconomicMarginCostDetail> costs;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Coûts des opérations',
      detail: countLabel(costs.length, 'opération'),
      emptyMessage: 'Aucun coût enregistré pour cette parcelle.',
      rows: [
        for (final cost in costs)
          _LineRow(
            title: withAccents(cost.operation),
            amount: cost.totalCost,
            lines: [formatDateFr(cost.date), ?_breakdown(cost)],
          ),
      ],
    );
  }

  /// Postes de dépense de l'opération, sans ceux qui sont à zéro.
  static String? _breakdown(EconomicMarginCostDetail cost) {
    final parts = [
      for (final (label, amount) in [
        ('intrants', cost.inputCost),
        ('équipements', cost.equipmentCost),
        ('carburant', cost.fuelCost),
        ('main-d’œuvre', cost.laborCost),
        ('autres', cost.otherCost),
      ])
        if (amount != 0) '$label ${formatNumber(amount, decimals: 0)}',
    ].join(', ');
    if (parts.isEmpty) return null;
    return '${parts[0].toUpperCase()}${parts.substring(1)} $moneySymbol';
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.detail,
    required this.emptyMessage,
    required this.rows,
  });

  final String title;
  final String detail;
  final String emptyMessage;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanelTitle(title, detail: rows.isEmpty ? null : detail),
        AgriPanel(
          children: rows.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(emptyMessage, style: AppTextStyles.bodyMedium),
                  ),
                ]
              : rows,
        ),
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.title,
    required this.amount,
    required this.lines,
  });

  final String title;
  final double amount;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: AppTextStyles.titleSmall)),
              const SizedBox(width: 12),
              Text(
                amount == 0 ? 'Sans coût' : formatMoney(amount),
                style: amount == 0
                    ? AppTextStyles.bodySmall
                    : AppTextStyles.figure.copyWith(fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 2),
          for (final line in lines) Text(line, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}
