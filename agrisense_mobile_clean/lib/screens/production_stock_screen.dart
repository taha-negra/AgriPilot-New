import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/recolte_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/profile_icon_button.dart';
import '../services/vente_api.dart';
import 'sales_screen.dart';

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
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<ProductionStockScreen> createState() => _ProductionStockScreenState();
}

class _ProductionStockScreenState extends State<ProductionStockScreen> {
  final _api = RecolteApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  List<Harvest> _harvests = const [];
  final Set<String> _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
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
        builder: (_) => AddSaleScreen(
          user: _currentUser,
          api: VenteApi(),
          exploitation: widget.exploitation,
          initialLotId: lotId,
        ),
      ),
    );
    if (saved == true && mounted) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Stock production',
                  showBack: true,
                  actions: [
                    ProfileIconButton(
                      user: _currentUser,
                      onUserChanged: (user) =>
                          setState(() => _currentUser = user),
                    ),
                  ],
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _load,
                    child: _buildBody(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text(
              'Chargement du stock...',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [_ErrorCard(message: _error!, onRetry: _load)],
      );
    }

    final aggregates = _aggregate();
    if (aggregates.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [SizedBox(height: 80), _EmptyHarvestState()],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        _StockHeader(
          exploitationName: widget.exploitation.name,
          cultureCount: aggregates.length,
          harvestCount: _harvests.length,
        ),
        const SizedBox(height: 16),
        _CultureRecapSection(aggregates: aggregates),
        const SizedBox(height: 16),
        const _StockExplanationCard(),
        const SizedBox(height: 16),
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
          const SizedBox(height: 10),
        ],
      ],
    );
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

class _StockHeader extends StatelessWidget {
  const _StockHeader({
    required this.exploitationName,
    required this.cultureCount,
    required this.harvestCount,
  });

  final String exploitationName;
  final int cultureCount;
  final int harvestCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.warehouse_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exploitationName.isEmpty
                          ? 'Stock de production'
                          : exploitationName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$cultureCount culture${cultureCount > 1 ? 's' : ''} • $harvestCount récolte${harvestCount > 1 ? 's' : ''}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MetricBox(
                  label: 'Total récolté',
                  value: 'Par culture',
                  color: const Color(0xFFB07016),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricBox(
                  label: 'Restant en stock',
                  value: 'Ci-dessous',
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CultureRecapSection extends StatelessWidget {
  const _CultureRecapSection({required this.aggregates});

  final List<_CultureAggregate> aggregates;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recapitulatif par culture',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        for (final aggregate in aggregates)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _CultureRecapTile(aggregate: aggregate),
          ),
      ],
    );
  }
}

class _CultureRecapTile extends StatelessWidget {
  const _CultureRecapTile({required this.aggregate});

  final _CultureAggregate aggregate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              aggregate.culture,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _RecapValue(label: 'Total', value: aggregate.totalHarvestedLabel),
          const SizedBox(width: 10),
          _RecapValue(label: 'Stock', value: aggregate.totalRemainingLabel),
        ],
      ),
    );
  }
}

class _RecapValue extends StatelessWidget {
  const _RecapValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 104),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.85),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _StockExplanationCard extends StatelessWidget {
  const _StockExplanationCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7FD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFB7D4EE)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline, color: Color(0xFF1565C0), size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Le stock est alimenté automatiquement quand vous enregistrez une opération de récolte. Les quantités sont agrégées par culture, toutes parcelles confondues.',
              style: TextStyle(
                color: Color(0xFF0E3E70),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0E5E2)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDF3E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.agriculture_outlined,
                          color: Color(0xFFB07016),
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
                                color: AppColors.text,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${aggregate.harvests.length} récolte${aggregate.harvests.length > 1 ? 's' : ''} cumulée${aggregate.harvests.length > 1 ? 's' : ''}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.primaryDark,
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
                          color: const Color(0xFFB07016),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StockMetric(
                          label: 'Vendu',
                          value: soldLabel,
                          color: const Color(0xFF8E6B30),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StockMetric(
                          label: 'En stock',
                          value: remainingLabel,
                          color: AppColors.primary,
                          emphasis: true,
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
                              Color(0xFFB07016),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$soldPct % vendu',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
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
                  const Divider(height: 1, color: Color(0xFFE0E5E2)),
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
                      const Divider(height: 14, color: Color(0xFFEFEFEF)),
                  ],
                ],
              ),
            ),

          // Lots épuisés : visibles seulement si expanded
          if (expanded && exhaustedHarvests.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                children: [
                  if (availableHarvests.isNotEmpty) const SizedBox(height: 4),
                  const Divider(height: 1, color: Color(0xFFE0E5E2)),
                  const SizedBox(height: 10),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Lots épuisés',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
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
                      const Divider(height: 14, color: Color(0xFFEFEFEF)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Petit bloc metrique pour les 3 valeurs Recolte / Sorti / En stock.
/// La valeur "En stock" est mise en valeur (emphasis=true) car c'est la
/// seule qui represente une donnee de stock courante exploitable.
class _StockMetric extends StatelessWidget {
  const _StockMetric({
    required this.label,
    required this.value,
    required this.color,
    this.emphasis = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: emphasis
            ? color.withValues(alpha: 0.12)
            : const Color(0xFFF8F8F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: emphasis
              ? color.withValues(alpha: 0.30)
              : const Color(0xFFE6E8E2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: emphasis ? color : AppColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: emphasis ? color : AppColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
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
        const Icon(
          Icons.fiber_manual_record,
          color: AppColors.primary,
          size: 8,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lot ${harvest.lotNumber ?? '—'} • ${harvest.date.isEmpty ? '—' : harvest.date}',
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Récolté $qty • Restant $remaining',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (canSell)
          AgriPillButton(
            onPressed: onSell,
            label: 'Vendre',
            icon: Icons.point_of_sale_outlined,
            height: 34,
            fullWidth: false,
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
    return '${formatNumber(displayValue, decimals: _quantityDecimals(displayValue, displayUnit))} $displayUnit';
  }
  return '${formatNumber(value, decimals: _quantityDecimals(value, bucket.unit))} ${bucket.unit}';
}

String _formatHarvestQuantity(
  double value,
  String rawUnit, {
  String? preferredWeightUnit,
}) {
  final unit = _normalizeProductionUnit(rawUnit);
  if (unit.factorToKg == null) {
    return '${formatNumber(value, decimals: _quantityDecimals(value, unit.label))} ${unit.label}';
  }

  final kgValue = value * unit.factorToKg!;
  final displayUnit =
      preferredWeightUnit ?? (kgValue.abs() >= 1000 ? 't' : 'kg');
  final displayValue = displayUnit == 't' ? kgValue / 1000 : kgValue;
  return '${formatNumber(displayValue, decimals: _quantityDecimals(displayValue, displayUnit))} $displayUnit';
}

int _quantityDecimals(double value, String unit) {
  if (value == value.roundToDouble()) return 0;
  if (unit == 't') return 2;
  return 2;
}

class _EmptyHarvestState extends StatelessWidget {
  const _EmptyHarvestState();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          Icons.agriculture_outlined,
          size: 64,
          color: AppColors.muted.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 18),
        const Text(
          'Aucune récolte enregistrée pour le moment.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.text,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Le stock se remplit dès que vous enregistrez une opération de récolte depuis Opérations agricoles → Récolte.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5A48E)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB14A1A), size: 30),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF7A3415),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}
