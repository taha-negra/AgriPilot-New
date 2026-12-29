import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/recolte_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../theme/app_fonts.dart';
import '../theme/app_text_styles.dart';
import '../theme/crop_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/empty_state.dart';
import '../widgets/live_server_data.dart';
import 'add_sale_screen.dart';
import '../widgets/agri_fade.dart';

/// Stock de production agrege par culture.
///
/// Toutes les recoltes de l'exploitation (toutes parcelles confondues) sont
/// fusionnees par couple (culture, unite) pour afficher un total unique du
/// type :
///   "Pomme de terre - 45 t (restant : 32 t)"
///   "Tomate          - 12 t (restant : 12 t)"
///
/// Chaque carte est repliable pour montrer le detail par parcelle si
/// l'utilisateur le souhaite, sans que ce detail apparaisse par defaut.
///
/// L'enregistrement d'une recolte se fait automatiquement quand l'utilisateur
/// saisit une operation de categorie "Recolte" dans Operations agricoles :
/// le backend cree la ligne `recolte` + le lot `lot_recolte` dans la meme
/// transaction.
class ProductionStockScreen extends StatefulWidget {
  const ProductionStockScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.tabs,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  /// Onglets de la page Stocks, affichés au-dessus de la liste.
  final Widget tabs;

  @override
  State<ProductionStockScreen> createState() => _ProductionStockScreenState();
}

class _ProductionStockScreenState extends State<ProductionStockScreen>
    with LiveServerData {
  final _api = RecolteApi();

  bool _isLoading = true;
  String? _error;
  List<Harvest> _harvests = const [];
  final Set<String> _expanded = <String>{};

  @override
  List<String> get serverData => const ['/recoltes/exploitation/'];

  @override
  Future<void> reloadQuietly() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = _harvests.isEmpty;
      _error = null;
    });
    try {
      final rows = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _harvests = rows;
        _isLoading = false;
      });
    } on RecolteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement du stock de production impossible.';
        _isLoading = false;
      });
    }
  }

  /// Regroupe les recoltes par culture et harmonise les unites de poids
  /// compatibles vers une base kg avant affichage.
  List<_CultureAggregate> _aggregate() {
    final byKey = <String, _CultureAggregate>{};
    for (final harvest in _harvests) {
      final culture = harvest.culture.trim().isEmpty
          ? 'Culture'
          : harvest.culture.trim();
      final key = culture.toLowerCase();
      final aggregate = byKey.putIfAbsent(
        key,
        () => _CultureAggregate(culture: culture),
      );
      aggregate.addHarvest(harvest);
    }
    final list = byKey.values.toList();
    list.sort((a, b) => b.primaryRemaining.compareTo(a.primaryRemaining));
    return list;
  }

  void _openSale(int lotId) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AddSaleScreen(exploitation: widget.exploitation, lotId: lotId),
      ),
    );
    if (saved == true && mounted) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            const AgriAppBar(title: 'Stocks'),
            Expanded(
              child: AgriRefresh(
                onRefresh: _load,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    widget.tabs,
                    const SizedBox(height: 16),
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
    if (_isLoading) return const [AgriListSkeleton()];
    if (_error != null) {
      return [AgriErrorState(message: _error!, onRetry: _load)];
    }

    final aggregates = _aggregate();
    if (aggregates.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.agriculture_outlined,
          title: 'Aucune récolte en stock',
          subtitle:
              'Le stock se remplit dès que vous enregistrez une récolte dans Opérations.',
        ),
      ];
    }

    return [
      Text(
        [
          countLabel(aggregates.length, 'culture'),
          countLabel(_harvests.length, 'récolte'),
        ].join(', '),
        style: AppTextStyles.bodySmall,
      ),
      const SizedBox(height: 8),
      for (final aggregate in aggregates) ...[
        _CultureAggregateCard(
          aggregate: aggregate,
          expanded: _expanded.contains(aggregate.key),
          onToggle: () {
            setState(() {
              if (_expanded.contains(aggregate.key)) {
                _expanded.remove(aggregate.key);
              } else {
                _expanded.add(aggregate.key);
              }
            });
          },
          onSellLot: (lotId) => _openSale(lotId),
        ),
        const SizedBox(height: 12),
      ],
      const Text(
        'Le stock augmente à chaque récolte enregistrée et baisse à chaque vente. Les parcelles d’une même culture sont additionnées.',
        style: AppTextStyles.bodySmall,
      ),
    ];
  }
}

/// Aggregat d'une culture avec harmonisation des unites compatibles.
class _CultureAggregate {
  _CultureAggregate({required this.culture});

  final String culture;
  final List<Harvest> harvests = [];
  final Map<String, _QuantityBucket> _buckets = {};

  String get key => culture.toLowerCase();

  void addHarvest(Harvest harvest) {
    harvests.add(harvest);
    final unit = _normalizeProductionUnit(harvest.unit);
    final bucketKey = unit.factorToKg == null ? unit.label.toLowerCase() : 'kg';
    final bucket = _buckets.putIfAbsent(
      bucketKey,
      () => _QuantityBucket(unit: unit.factorToKg == null ? unit.label : 'kg'),
    );
    final factor = unit.factorToKg ?? 1;
    bucket.totalHarvested += harvest.quantity * factor;
    bucket.totalRemaining +=
        (harvest.remainingQuantity ?? harvest.quantity) * factor;
  }

  List<_QuantityBucket> get buckets {
    final list = _buckets.values.toList();
    list.sort((a, b) => b.totalRemaining.compareTo(a.totalRemaining));
    return list;
  }

  _QuantityBucket get primaryBucket =>
      _buckets['kg'] ?? buckets.firstOrNull ?? _QuantityBucket(unit: 'kg');

  double get primaryRemaining => primaryBucket.totalRemaining;

  String? get preferredWeightUnit {
    final weight = _buckets['kg'];
    if (weight == null) return null;
    return weight.totalHarvested >= 1000 ? 't' : 'kg';
  }

  String get totalHarvestedLabel => buckets
      .map((bucket) => _formatBucket(bucket.totalHarvested, bucket))
      .join(' + ');

  String get totalRemainingLabel => buckets
      .map((bucket) => _formatBucket(bucket.totalRemaining, bucket))
      .join(' + ');

  String get totalSoldLabel => buckets
      .map(
        (bucket) => _formatBucket(
          (bucket.totalHarvested - bucket.totalRemaining).clamp(
            0.0,
            double.infinity,
          ),
          bucket,
        ),
      )
      .join(' + ');

  double get soldRatio {
    final bucket = primaryBucket;
    if (bucket.totalHarvested <= 0) return 0;
    return ((bucket.totalHarvested - bucket.totalRemaining) /
            bucket.totalHarvested)
        .clamp(0.0, 1.0);
  }
}

class _QuantityBucket {
  _QuantityBucket({required this.unit});

  final String unit;
  double totalHarvested = 0;
  double totalRemaining = 0;
}

class _CultureAggregateCard extends StatelessWidget {
  const _CultureAggregateCard({
    required this.aggregate,
    required this.expanded,
    required this.onToggle,
    this.onSellLot,
  });

  final _CultureAggregate aggregate;
  final bool expanded;
  final VoidCallback onToggle;
  final void Function(int lotId)? onSellLot;

  @override
  Widget build(BuildContext context) {
    final harvestedLabel = aggregate.totalHarvestedLabel;
    final remainingLabel = aggregate.totalRemainingLabel;
    final soldLabel = aggregate.totalSoldLabel;
    // Aujourd'hui le backend ne decremente lot_recolte.quantite_restante
    // QUE via les ventes (vente.service.ts). Il n'y a pas (encore) de flux
    // perte / autoconsommation / don. Donc "sorti du stock" est strictement
    // egal a "vendu" dans cette version. Le jour ou un autre flux est
    // ajoute, ce label devra etre regeneralise en "Sorti".
    final soldRatio = aggregate.soldRatio;
    final soldPct = (soldRatio * 100).round();
    final availableHarvests = aggregate.harvests
        .where((h) => (h.remainingQuantity ?? 0) > 0)
        .toList();
    final exhaustedHarvests = aggregate.harvests
        .where((h) => (h.remainingQuantity ?? 0) <= 0)
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 14,
                        height: 36,
                        decoration: BoxDecoration(
                          color: CropColors.of(aggregate.culture).color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              aggregate.culture,
                              style: const TextStyle(
                                fontFamily: AppFonts.family,
                                color: AppColors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              countLabel(aggregate.harvests.length, 'récolte'),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Trois mesures cote a cote : recolte, sorti, en stock.
                  // Ces 3 valeurs verifient la regle : Recolte = Sorti + Stock.
                  Row(
                    children: [
                      Expanded(
                        child: _StockMetric(
                          label: 'Récolté',
                          value: harvestedLabel,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StockMetric(label: 'Vendu', value: soldLabel),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StockMetric(
                          label: 'En stock',
                          value: remainingLabel,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Barre qui se remplit a mesure que le stock se vide :
                  // 0 % = recolte complete encore en stock, 100 % = tout sorti.
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: soldRatio,
                            minHeight: 8,
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.15,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$soldPct % vendu',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Lots avec stock restant : toujours visibles avec bouton Vendre
          if (availableHarvests.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                children: [
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 10),
                  for (final harvest in availableHarvests) ...[
                    _HarvestLine(
                      harvest: harvest,
                      preferredWeightUnit: aggregate.preferredWeightUnit,
                      onSell: harvest.lotId != null && onSellLot != null
                          ? () => onSellLot!(harvest.lotId!)
                          : null,
                    ),
                    if (harvest != availableHarvests.last)
                      const Divider(height: 14, color: AppColors.border),
                  ],
                ],
              ),
            ),

          // Lots épuisés : visibles seulement si expanded
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !expanded || exhaustedHarvests.isEmpty
                ? const SizedBox(width: double.infinity)
                : Container(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      children: [
                        if (availableHarvests.isNotEmpty)
                          const SizedBox(height: 4),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 10),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Lots épuisés',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final harvest in exhaustedHarvests) ...[
                          _HarvestLine(
                            harvest: harvest,
                            preferredWeightUnit: aggregate.preferredWeightUnit,
                          ),
                          if (harvest != exhaustedHarvests.last)
                            const Divider(height: 14, color: AppColors.border),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Une des trois valeurs : récolté, vendu, en stock.
class _StockMetric extends StatelessWidget {
  const _StockMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.bodySmall),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: AppFonts.family,
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _HarvestLine extends StatelessWidget {
  const _HarvestLine({
    required this.harvest,
    this.preferredWeightUnit,
    this.onSell,
  });

  final Harvest harvest;
  final String? preferredWeightUnit;
  final VoidCallback? onSell;

  @override
  Widget build(BuildContext context) {
    final qty = _formatHarvestQuantity(
      harvest.quantity,
      harvest.unit,
      preferredWeightUnit: preferredWeightUnit,
    );
    final remaining = harvest.remainingQuantity != null
        ? _formatHarvestQuantity(
            harvest.remainingQuantity!,
            harvest.unit,
            preferredWeightUnit: preferredWeightUnit,
          )
        : qty;
    final canSell = (harvest.remainingQuantity ?? 0) > 0 && onSell != null;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lot ${harvest.lotNumber ?? '—'}, ${harvest.date.isEmpty ? '—' : formatDateFr(harvest.date)}',
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Récolté $qty, restant $remaining',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        if (canSell)
          OutlinedButton(
            onPressed: onSell,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: const Text('Vendre'),
          ),
      ],
    );
  }
}

class _ProductionUnit {
  const _ProductionUnit({required this.label, this.factorToKg});

  final String label;
  final double? factorToKg;
}

_ProductionUnit _normalizeProductionUnit(String rawUnit) {
  final original = rawUnit.trim().isEmpty ? 'kg' : rawUnit.trim();
  final normalized = original
      .toLowerCase()
      .replaceAll(RegExp(r'[\u00e9\u00e8\u00ea\u00eb]'), 'e')
      .replaceAll(RegExp(r'[\u00e0\u00e2\u00e4]'), 'a')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  if (normalized == 'g' || normalized == 'gramme' || normalized == 'grammes') {
    return const _ProductionUnit(label: 'kg', factorToKg: 0.001);
  }
  if (normalized == 'kg' ||
      normalized == 'kilo' ||
      normalized == 'kilos' ||
      normalized == 'kilogramme' ||
      normalized == 'kilogrammes') {
    return const _ProductionUnit(label: 'kg', factorToKg: 1);
  }
  if (normalized == 'q' ||
      normalized == 'qx' ||
      normalized == 'quintal' ||
      normalized == 'quintaux') {
    return const _ProductionUnit(label: 'kg', factorToKg: 100);
  }
  if (normalized == 't' || normalized == 'tonne' || normalized == 'tonnes') {
    return const _ProductionUnit(label: 'kg', factorToKg: 1000);
  }

  return _ProductionUnit(label: original);
}

String _formatBucket(double value, _QuantityBucket bucket) {
  if (bucket.unit == 'kg') {
    final displayUnit = bucket.totalHarvested.abs() >= 1000 ? 't' : 'kg';
    final displayValue = displayUnit == 't' ? value / 1000 : value;
    return '${formatQuantity(displayValue)} $displayUnit';
  }
  return '${formatQuantity(value)} ${bucket.unit}';
}

String _formatHarvestQuantity(
  double value,
  String rawUnit, {
  String? preferredWeightUnit,
}) {
  final unit = _normalizeProductionUnit(rawUnit);
  if (unit.factorToKg == null) {
    return '${formatQuantity(value)} ${unit.label}';
  }

  final kgValue = value * unit.factorToKg!;
  final displayUnit =
      preferredWeightUnit ?? (kgValue.abs() >= 1000 ? 't' : 'kg');
  final displayValue = displayUnit == 't' ? kgValue / 1000 : kgValue;
  return '${formatQuantity(displayValue)} $displayUnit';
}
