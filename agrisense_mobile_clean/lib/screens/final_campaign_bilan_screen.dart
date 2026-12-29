import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/farm_parcel.dart';
import '../navigation/app_shell.dart';
import '../services/bilan_pdf.dart' deferred as bilan_pdf;
import '../services/economic_margin_api.dart';
import '../services/file_saver.dart' as file_saver;
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/bilan_figures.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_notice.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/cost_parts_bar.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/live_server_data.dart';
import '../widgets/margin/margin_statement.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/agri_fade.dart';

/// Ce que la campagne a rapporté, une fois clôturée.
class FinalCampaignBilanScreen extends StatefulWidget {
  const FinalCampaignBilanScreen({
    super.key,
    required this.parcel,
    this.api,
    this.saveFile = file_saver.saveFile,
  });

  final FarmParcel parcel;
  final EconomicMarginApi? api;

  /// Remplacé dans les tests, qui n'ont pas de dossier de téléchargement.
  final Future<bool> Function(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  })
  saveFile;

  @override
  State<FinalCampaignBilanScreen> createState() =>
      _FinalCampaignBilanScreenState();
}

class _FinalCampaignBilanScreenState extends State<FinalCampaignBilanScreen>
    with LiveServerData {
  late final _api = widget.api ?? EconomicMarginApi();

  EconomicFinalBilan? _bilan;
  String? _error;
  bool _isExporting = false;

  @override
  List<String> get serverData => const ['/gestion-economique/parcelles/'];

  @override
  Future<void> reloadQuietly() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final parcelId = widget.parcel.backendId;
    if (!widget.parcel.isCampaignClosed || parcelId == null) return;
    String? error;
    EconomicFinalBilan? bilan;
    try {
      bilan = await _api.finalCampaignBilan(
        parcelId: parcelId,
        parcelleCultureId: widget.parcel.parcelleCultureId,
      );
    } on EconomicMarginApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'Chargement du bilan impossible.';
    }
    if (!mounted) return;
    setState(() {
      _bilan = bilan ?? _bilan;
      _error = error;
    });
  }

  Future<void> _export(EconomicFinalBilan bilan) async {
    final farmer = AppShell.maybeOf(context)?.user.fullName;
    setState(() => _isExporting = true);
    var saved = false;
    var failed = false;
    try {
      // La partie qui dessine le PDF n'est lue qu'au premier téléchargement.
      await bilan_pdf.loadLibrary();
      final bytes = await bilan_pdf.buildBilanPdf(bilan, farmer: farmer);
      saved = await widget.saveFile(
        bytes,
        name: bilan_pdf.bilanFileName(bilan),
        mimeType: 'application/pdf',
      );
    } catch (error, stack) {
      debugPrint('Bilan en PDF impossible : $error\n$stack');
      failed = true;
    }
    if (!mounted) return;
    setState(() => _isExporting = false);
    if (failed) {
      AgriSnackBar.show(
        context,
        'Le PDF n’a pas pu être créé. Réessayez.',
        type: AgriSnackType.error,
      );
    } else if (saved) {
      AgriSnackBar.show(context, 'Bilan téléchargé');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bilan = _bilan;
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Bilan de campagne',
              primaryAction: bilan == null || _error != null
                  ? null
                  : AgriPageAction(
                      icon: Icons.file_download_outlined,
                      label: _isExporting
                          ? 'Préparation…'
                          : 'Télécharger en PDF',
                      onPressed: _isExporting ? null : () => _export(bilan),
                    ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _load,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: _bilan == null,
                      children: _buildContent(),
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

  List<Widget> _buildContent() {
    if (!widget.parcel.isCampaignClosed) {
      return const [
        EmptyState(
          icon: Icons.lock_outline,
          title: 'La campagne est en cours',
          subtitle:
              'Clôturez-la après la dernière vente : son bilan s’affichera ici.',
        ),
      ];
    }
    final bilan = _bilan;
    if (_error != null) {
      return [
        AgriErrorState(
          message: withAccents(_error!),
          onRetry: () {
            setState(() => _error = null);
            _load();
          },
        ),
      ];
    }
    if (bilan == null) return const [AgriListSkeleton()];

    return [
      DetailHeader(
        leading: ParcelThumbnail(points: widget.parcel.points, size: 40),
        title: bilan.parcelName,
        subtitle: [
          ?bilan.culture,
          if (bilan.variety != null) withAccents(bilan.variety!),
          if (bilan.surface != null) formatHectares(bilan.surface),
        ].join(', '),
        trailing: const AgriStatusBadge(
          label: 'Clôturée',
          tone: AgriBadgeTone.success,
        ),
      ),
      const SizedBox(height: 16),
      _Result(bilan: bilan),
      const SizedBox(height: 10),
      Text(bilanPeriod(bilan), style: AppTextStyles.bodySmall),
      for (final warning in bilan.warnings) ...[
        const SizedBox(height: 12),
        AgriNotice(warning, tone: AgriNoticeTone.warning),
      ],
      const SizedBox(height: 14),
      AgriSplit(
        main: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AgriPanelTitle('Des ventes à la marge nette'),
            MarginStatement.closedCampaign(bilan),
          ],
        ),
        side: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CostParts(charges: bilan.chargeSummary),
            const SizedBox(height: 14),
            _Harvest(bilan: bilan),
          ],
        ),
      ),
      const SizedBox(height: 14),
      AgriColumns(
        children: [
          _Sales(sales: bilan.sales),
          _CostliestOperations(costs: bilan.costs),
        ],
      ),
    ];
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.bilan});

  final EconomicFinalBilan bilan;

  @override
  Widget build(BuildContext context) {
    return AgriFigures([
      for (final figure in bilanResult(bilan))
        AgriFigure(
          label: figure.label,
          value: formatMoney(figure.amount, decimals: 0),
          valueColor: figure.amount < 0 ? AppColors.error : null,
          note: figure.note,
        ),
    ]);
  }
}

class _CostParts extends StatelessWidget {
  const _CostParts({required this.charges});

  final EconomicFinalBilanCharges charges;

  @override
  Widget build(BuildContext context) {
    final parts = bilanCostParts(charges);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AgriPanelTitle('Répartition des charges'),
        AgriPanel(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CostPartsBar(parts: parts),
                  const SizedBox(height: 5),
                  CostPartsLegend(parts: parts),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Ce qui a été récolté, vendu, et à quel prix.
class _Harvest extends StatelessWidget {
  const _Harvest({required this.bilan});

  final EconomicFinalBilan bilan;

  @override
  Widget build(BuildContext context) {
    final figures = bilanHarvest(bilan);
    final count = bilan.production.harvestCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanelTitle(
          'Récolte',
          detail: count == 0 ? null : countLabel(count, 'récolte'),
        ),
        AgriPanel(
          children: [
            if (figures.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Aucune récolte enregistrée pour cette campagne.',
                  style: AppTextStyles.bodyMedium,
                ),
              )
            else
              for (final (label, value) in figures) AgriValueRow(label, value),
          ],
        ),
      ],
    );
  }
}

class _Sales extends StatelessWidget {
  const _Sales({required this.sales});

  final List<EconomicMarginSaleDetail> sales;

  @override
  Widget build(BuildContext context) {
    return _Lines(
      title: 'Ventes',
      detail: countLabel(sales.length, 'vente'),
      emptyMessage: 'Aucune vente enregistrée pour cette campagne.',
      rows: [
        for (final sale in sales)
          AgriListRow(
            title: sale.client ?? sale.product,
            subtitle: [
              formatDateFr(sale.date),
              '${formatQuantity(sale.quantity)} ${sale.unit} à ${formatMoney(sale.unitPrice, decimals: 2)}/${sale.unit}',
            ].join(', '),
            value: formatMoney(sale.totalAmount, decimals: 0),
          ),
      ],
    );
  }
}

class _CostliestOperations extends StatelessWidget {
  const _CostliestOperations({required this.costs});

  static const _count = 5;

  final List<EconomicMarginCostDetail> costs;

  @override
  Widget build(BuildContext context) {
    final costly = [
      for (final cost in costs)
        if (cost.totalCost > 0) cost,
    ]..sort((a, b) => b.totalCost.compareTo(a.totalCost));
    return _Lines(
      title: 'Opérations les plus coûteuses',
      detail: costs.length > _count ? '$_count sur ${costs.length}' : null,
      emptyMessage: 'Aucun coût enregistré pour cette campagne.',
      rows: [
        for (final cost in costly.take(_count))
          AgriListRow(
            title: withAccents(cost.operation),
            subtitle: formatDateFr(cost.date),
            value: formatMoney(cost.totalCost, decimals: 0),
          ),
      ],
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({
    required this.title,
    required this.detail,
    required this.emptyMessage,
    required this.rows,
  });

  final String title;
  final String? detail;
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
