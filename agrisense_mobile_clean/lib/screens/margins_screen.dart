import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/economic_margin_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_choice_button.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/agri_tabs.dart';
import '../widgets/empty_state.dart';
import '../widgets/margin/margin_bars.dart';
import '../widgets/margin/margin_columns.dart';
import '../widgets/parcel_chip.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import 'margin_details_screen.dart';
import 'margin_year_history_screen.dart';
import '../widgets/live_server_data.dart';
import '../services/page_preloader.dart';
import '../widgets/margin/margin_statement.dart';
import 'final_campaign_bilan_screen.dart';
import '../widgets/agri_fade.dart';

enum _MarginView {
  parcels('Par parcelle'),
  statement('Calcul détaillé'),
  chart('Graphique');

  const _MarginView(this.label);

  final String label;
}

class MarginsScreen extends StatefulWidget {
  const MarginsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcel,
    required this.availableParcels,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel parcel;
  final List<FarmParcel> availableParcels;

  @override
  State<MarginsScreen> createState() => _MarginsScreenState();
}

class _MarginsScreenState extends State<MarginsScreen> with LiveServerData {
  final _api = EconomicMarginApi();

  late FarmParcel _selectedParcel;
  late bool _allParcels;
  bool _isLoading = true;
  String? _error;
  EconomicParcelMargin? _margin;
  List<EconomicParcelMargin> _margins = const [];
  int _selectedYear = DateTime.now().year;

  /// Tant que la campagne n'a pas été choisie, la page ouvre sur la dernière
  /// qui a des mouvements.
  bool _isOpening = true;
  _MarginView _view = _MarginView.parcels;

  /// Numéro de la dernière demande : une réponse plus ancienne est ignorée.
  int _request = 0;

  List<FarmParcel> get _availableParcels {
    final parcels = [...widget.availableParcels];
    if (!parcels.any((parcel) => _sameParcel(parcel, widget.parcel))) {
      parcels.insert(0, widget.parcel);
    }
    return parcels;
  }

  @override
  List<String> get serverData => const ['/gestion-economique/marges/'];

  @override
  Future<void> reloadQuietly() => _loadMargin();

  @override
  void initState() {
    super.initState();
    _selectedParcel = widget.parcel;
    _allParcels = _availableParcels.length > 1;
    _loadMargin();
  }

  /// Change la parcelle ou la campagne, puis charge ses résultats.
  void _select(VoidCallback change) {
    setState(() {
      change();
      _margin = null;
      _margins = const [];
    });
    _loadMargin();
  }

  Future<void> _loadMargin() async {
    final request = ++_request;
    final parcelId = _allParcels ? null : _selectedParcel.backendId;
    if (!_allParcels && parcelId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Cette parcelle doit être enregistrée pour calculer sa marge.';
      });
      return;
    }
    setState(() {
      _isLoading = _margin == null;
      _error = null;
    });

    String? error;
    var year = _selectedYear;
    var rows = const <EconomicParcelMargin>[];
    try {
      if (_isOpening) {
        (year, rows) = await _api.latestMargins(
          exploitationId: widget.exploitation.id,
          parcelId: parcelId,
          year: year,
        );
      } else {
        rows = await _api.marginsByParcel(
          exploitationId: widget.exploitation.id,
          parcelId: parcelId,
          year: year,
        );
      }
    } on EconomicMarginApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'Chargement des marges impossible.';
    }
    if (!mounted || request != _request) return;
    setState(() {
      _isLoading = false;
      _error = error;
      if (error != null) return;
      _isOpening = false;
      _selectedYear = year;
      _margins = [...rows]
        ..sort((a, b) => b.grossMargin.compareTo(a.grossMargin));
      _margin = _allParcels
          ? combineParcelMargins(rows)
          : (rows.isEmpty ? null : rows.first);
    });
    if (error == null) {
      unawaited(
        preloadMarginDetails([
          for (final margin in _margins)
            if (margin.parcelId > 0) margin.parcelId,
        ], _selectedYear),
      );
    }
  }

  FarmParcel? _parcelForMargin(EconomicParcelMargin margin) {
    if (margin.parcelId <= 0) return null;
    for (final parcel in _availableParcels) {
      if (parcel.backendId == margin.parcelId) return parcel;
    }
    return null;
  }

  void _openParcelPage(
    EconomicParcelMargin margin,
    Widget Function(FarmParcel parcel) page,
  ) {
    final parcel = _parcelForMargin(margin);
    if (parcel == null) {
      AgriSnackBar.show(
        context,
        'Cette parcelle n’existe plus dans votre exploitation.',
        type: AgriSnackType.error,
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page(parcel)));
  }

  void _openDetails(EconomicParcelMargin margin) => _openParcelPage(
    margin,
    (parcel) => MarginDetailsScreen(
      user: widget.user,
      parcel: parcel,
      year: _selectedYear,
    ),
  );

  /// Le bilan complet, une fois la campagne de la parcelle clôturée.
  VoidCallback? _bilanOf(EconomicParcelMargin margin) {
    final parcel = _parcelForMargin(margin);
    if (parcel == null || !parcel.isCampaignClosed) return null;
    return () => _openParcelPage(
      margin,
      (parcel) => FinalCampaignBilanScreen(parcel: parcel),
    );
  }

  void _openYearHistory(EconomicParcelMargin margin) => _openParcelPage(
    margin,
    (parcel) => MarginYearHistoryScreen(user: widget.user, parcel: parcel),
  );

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Marges',
              actions: [
                AgriChoiceButton<int>(
                  tooltip: 'Choisir la campagne',
                  value: _selectedYear,
                  values: [
                    for (var year = thisYear + 2; year >= thisYear - 2; year--)
                      year,
                  ],
                  labelOf: (year) => 'Campagne $year',
                  onChanged: (year) => _select(() => _selectedYear = year),
                ),
              ],
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadMargin,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    if (_availableParcels.length > 1) ...[
                      _buildParcelChips(),
                      const SizedBox(height: 16),
                    ],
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

  Widget _buildParcelChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: AppSpacing.isPhone(context) ? Clip.none : Clip.hardEdge,
      child: Row(
        children: [
          ParcelChip.all(
            selected: _allParcels,
            onTap: () => _select(() => _allParcels = true),
          ),
          for (final parcel in _availableParcels) ...[
            const SizedBox(width: 8),
            ParcelChip(
              leading: ParcelThumbnail(points: parcel.points, size: 26),
              label: parcel.name,
              selected: !_allParcels && _sameParcel(parcel, _selectedParcel),
              onTap: () => _select(() {
                _selectedParcel = parcel;
                _allParcels = false;
              }),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildContent() {
    if (_isLoading) return const [AgriListSkeleton()];
    if (_error != null) {
      return [AgriErrorState(message: _error!, onRetry: _loadMargin)];
    }
    final margin = _margin;
    if (margin == null) {
      return [
        EmptyState(
          icon: Icons.trending_up_outlined,
          title: 'Aucune marge pour la campagne $_selectedYear',
          subtitle:
              'La marge se calcule dès que vous enregistrez une dépense ou une vente.',
        ),
      ];
    }

    final views = [
      if (_allParcels) _MarginView.parcels,
      _MarginView.statement,
      _MarginView.chart,
    ];
    final selected = math.max(0, views.indexOf(_view));
    return [
      AgriFigures([
        AgriFigure(
          label: 'Produits',
          value: formatMoney(margin.revenue, decimals: 0),
          note: countLabel(margin.salesCount, 'vente'),
        ),
        AgriFigure(
          label: 'Charges variables',
          value: formatMoney(margin.directCosts, decimals: 0),
          note: 'intrants, main-d’œuvre, carburant, équipement',
        ),
        AgriFigure(
          label: 'Marge brute',
          value: formatMoney(margin.grossMargin, decimals: 0),
          valueColor: margin.grossMargin < 0 ? AppColors.error : null,
          note: margin.grossMarginPerHa == null
              ? null
              : '${formatMoney(margin.grossMarginPerHa, decimals: 0)}/ha',
        ),
      ]),
      const SizedBox(height: 12),
      _MarginStatus(margin: margin),
      const SizedBox(height: 16),
      AgriTabs(
        tabs: [for (final view in views) AgriTab(view.label)],
        selected: selected,
        onSelect: (index) => setState(() => _view = views[index]),
      ),
      const SizedBox(height: 16),
      AgriFade.list(
        step: selected,
        slides: true,
        children: switch (views[selected]) {
          _MarginView.parcels => [
            MarginColumns(rows: _margins, onOpen: _openDetails),
            const SizedBox(height: 16),
            _buildParcelTable(),
          ],
          _MarginView.statement => [
            AgriSplit(
              main: MarginStatement.parcel(margin),
              side: _MarginRatiosCard(margin: margin),
            ),
          ],
          _MarginView.chart => [MarginCascade(margin: margin)],
        },
      ),
      if (!_allParcels) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (_bilanOf(margin) case final openBilan?)
              FilledButton(
                onPressed: openBilan,
                child: const Text('Voir le bilan final'),
              ),
            OutlinedButton(
              onPressed: () => _openDetails(margin),
              child: const Text('Voir les ventes et les coûts'),
            ),
            OutlinedButton(
              onPressed: () => _openYearHistory(margin),
              child: const Text('Voir l’historique'),
            ),
          ],
        ),
      ],
    ];
  }

  Widget _buildParcelTable() {
    Widget thumbnail(EconomicParcelMargin row) => ParcelThumbnail(
      parcelId: row.parcelId,
      parcelName: row.parcelName,
      size: 40,
    );
    Widget menu(EconomicParcelMargin row) => AgriRowMenu([
      if (_bilanOf(row) case final openBilan?)
        AgriRowAction('Voir le bilan final', openBilan),
      AgriRowAction('Voir les ventes et les coûts', () => _openDetails(row)),
      AgriRowAction('Voir l’historique', () => _openYearHistory(row)),
    ]);
    Color? lossColor(double value) => value < 0 ? AppColors.error : null;
    return AgriDataTable<EconomicParcelMargin>(
      rows: _margins,
      onOpen: _openDetails,
      columns: [
        AgriTableColumn(
          label: 'Parcelle',
          flex: 4,
          cell: (row) => AgriNameCell(
            row.parcelName,
            leading: thumbnail(row),
            detail: row.culture,
          ),
        ),
        AgriTableColumn(
          label: 'Produits',
          numeric: true,
          cell: (row) => AgriTextCell(formatMoney(row.revenue, decimals: 0)),
        ),
        AgriTableColumn(
          label: 'Charges',
          numeric: true,
          cell: (row) =>
              AgriTextCell(formatMoney(row.directCosts, decimals: 0)),
        ),
        AgriTableColumn(
          label: 'Marge brute',
          numeric: true,
          cell: (row) => AgriTextCell(
            formatMoney(row.grossMargin, decimals: 0),
            strong: true,
            color: lossColor(row.grossMargin),
          ),
        ),
        AgriTableColumn(
          label: 'Par hectare',
          numeric: true,
          cell: (row) => AgriTextCell(
            row.grossMarginPerHa == null
                ? '—'
                : formatMoney(row.grossMarginPerHa, decimals: 0),
          ),
        ),
        AgriTableColumn(
          label: 'Taux',
          numeric: true,
          cell: (row) => AgriTextCell(
            row.grossMarginRate == null
                ? '—'
                : '${formatNumber(row.grossMarginRate!)} %',
          ),
        ),
      ],
      trailing: menu,
      compact: (row) => AgriListRow(
        leading: thumbnail(row),
        title: row.parcelName,
        subtitle:
            'Produits ${formatNumber(row.revenue, decimals: 0)}, charges ${formatNumber(row.directCosts, decimals: 0)}',
        value: formatMoney(row.grossMargin, decimals: 0),
        valueColor: lossColor(row.grossMargin),
        menu: menu(row),
        onTap: () => _openDetails(row),
      ),
    );
  }
}

/// Dit si le résultat peut encore changer, et ce qui lui manque.
class _MarginStatus extends StatelessWidget {
  const _MarginStatus({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (margin.status) {
      'FINALE' => ('Marge finale', AgriBadgeTone.success),
      'PROVISOIRE' => ('Marge provisoire', AgriBadgeTone.neutral),
      'SANS_RECETTE' => ('Aucune vente enregistrée', AgriBadgeTone.warning),
      'SANS_COUT' => ('Aucun coût enregistré', AgriBadgeTone.warning),
      'COUT_FIXE_NON_DISPONIBLE' => (
        'Charges fixes à répartir',
        AgriBadgeTone.warning,
      ),
      'SURFACE_NON_DISPONIBLE' => ('Surface manquante', AgriBadgeTone.warning),
      _ => (margin.status, AgriBadgeTone.neutral),
    };
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AgriStatusBadge(label: label, tone: tone, compact: true),
        Text(
          margin.isFinal
              ? 'Calculée après la clôture de la campagne.'
              : margin.parcelId == 0
              ? 'Des campagnes sont en cours, les résultats peuvent évoluer.'
              : 'La campagne est en cours, les résultats peuvent évoluer.',
          style: AppTextStyles.bodySmall,
        ),
      ],
    );
  }
}

class _MarginRatiosCard extends StatelessWidget {
  const _MarginRatiosCard({required this.margin});

  final EconomicParcelMargin margin;

  @override
  Widget build(BuildContext context) {
    String rate(double? value) =>
        value == null ? 'Non disponible' : '${formatNumber(value)} %';
    String perHectare(double? value) => value == null
        ? 'Non disponible'
        : '${formatMoney(value, decimals: 0)}/ha';
    return AgriPanel(
      children: [
        AgriValueRow('Surface', formatHectares(margin.surface)),
        AgriValueRow(
          'Marge brute par hectare',
          perHectare(margin.grossMarginPerHa),
        ),
        AgriValueRow(
          'Marge nette par hectare',
          perHectare(margin.completeMarginPerHa),
        ),
        AgriValueRow('Taux de marge brute', rate(margin.grossMarginRate)),
        AgriValueRow('Taux de marge nette', rate(margin.completeMarginRate)),
      ],
    );
  }
}

/// Additionne les résultats de plusieurs parcelles en une seule marge.
@visibleForTesting
EconomicParcelMargin? combineParcelMargins(List<EconomicParcelMargin> rows) {
  if (rows.isEmpty) return null;
  final revenue = rows.fold<double>(0, (sum, row) => sum + row.revenue);
  final direct = rows.fold<double>(0, (sum, row) => sum + row.directCosts);
  final surface = rows.fold<double>(0, (sum, row) => sum + (row.surface ?? 0));
  final allFixedAvailable = rows.every((row) => row.fixedCosts != null);
  final fixed = allFixedAvailable
      ? rows.fold<double>(0, (sum, row) => sum + (row.fixedCosts ?? 0))
      : null;
  final gross = revenue - direct;
  final salesCharges = rows.fold<double>(
    0,
    (sum, row) => sum + row.chargesVente,
  );
  final complete = fixed == null
      ? null
      : revenue - direct - salesCharges - fixed;
  final salesCount = rows.fold<int>(0, (sum, row) => sum + row.salesCount);
  final campaignStatus = rows.every((row) => row.isFinal)
      ? 'FINALE'
      : 'PROVISOIRE';
  final breakdown = EconomicMarginCostBreakdown(
    intrants: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.intrants,
    ),
    fuel: rows.fold<double>(0, (sum, row) => sum + row.costBreakdown.fuel),
    equipment: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.equipment,
    ),
    occasionalLabor: rows.fold<double>(
      0,
      (sum, row) => sum + row.costBreakdown.occasionalLabor,
    ),
    others: rows.fold<double>(0, (sum, row) => sum + row.costBreakdown.others),
  );

  return EconomicParcelMargin(
    parcelId: 0,
    parcelName: 'Toutes les parcelles',
    culture: 'Analyse globale',
    variety: countLabel(rows.length, 'parcelle'),
    surface: surface > 0 ? surface : null,
    salesCount: salesCount,
    revenue: revenue,
    directCosts: direct,
    chargesVente: salesCharges,
    fixedCosts: fixed,
    grossMargin: gross,
    completeMargin: complete,
    grossMarginPerHa: surface > 0 ? gross / surface : null,
    completeMarginPerHa: surface > 0 && complete != null
        ? complete / surface
        : null,
    grossMarginRate: revenue > 0 ? (gross / revenue) * 100 : null,
    completeMarginRate: revenue > 0 && complete != null
        ? (complete / revenue) * 100
        : null,
    status: fixed == null ? 'COUT_FIXE_NON_DISPONIBLE' : campaignStatus,
    campaignStatus: campaignStatus,
    message: fixed == null
        ? 'Analyse globale calculée, mais une partie des coûts fixes imputés reste indisponible.'
        : "Analyse globale de l'exploitation pour la campagne sélectionnée.",
    costBreakdown: breakdown,
  );
}

bool _sameParcel(FarmParcel a, FarmParcel b) {
  final aId = a.backendId;
  final bId = b.backendId;
  if (aId != null && bId != null) return aId == bId;
  return a.name == b.name;
}
