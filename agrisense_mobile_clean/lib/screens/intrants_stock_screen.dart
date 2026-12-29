import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/intrants_stock_api.dart';
import '../theme/app_colors.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/stock/stock_error.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_filter_chips.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/search_field.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_panel.dart';
import 'add_purchase_screen.dart';
import '../widgets/agri_fade.dart';

class IntrantsStockScreen extends StatefulWidget {
  const IntrantsStockScreen({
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
  State<IntrantsStockScreen> createState() => _IntrantsStockScreenState();
}

class _IntrantsStockScreenState extends State<IntrantsStockScreen>
    with LiveServerData {
  final _api = IntrantsStockApi();
  final _searchController = TextEditingController();

  var _items = <IntrantStockItem>[];
  var _isLoading = true;
  String? _error;
  var _selectedCategory = StockCategory.fertilizer;

  @override
  List<String> get serverData => const ['/stocks/intrants/exploitation/'];

  @override
  Future<void> reloadQuietly() => _loadStocks();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _loadStocks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStocks() async {
    final isFirstLoad = _items.isEmpty;
    setState(() {
      _isLoading = isFirstLoad;
      _error = null;
    });

    try {
      final items = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _items = items;
        // La page s'ouvre sur une catégorie qui contient quelque chose.
        if (isFirstLoad &&
            items.isNotEmpty &&
            _countOf(_selectedCategory) == 0) {
          _selectedCategory = items.first.category;
        }
        _isLoading = false;
      });
    } on IntrantsStockApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des stocks impossible';
        _isLoading = false;
      });
    }
  }

  Future<void> _openAddScreen() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddIntrantPurchaseScreen(
          exploitation: widget.exploitation,
          category: _selectedCategory,
        ),
      ),
    );
    if (saved == true) await _loadStocks();
  }

  Future<void> _openMovements(IntrantStockItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => IntrantMovementsScreen(item: item)),
    );
    if (mounted) await _loadStocks();
  }

  int _countOf(StockCategory category) =>
      _items.where((item) => item.category == category).length;

  List<IntrantStockItem> get _visibleItems {
    final query = _searchController.text;
    return _items.where((item) {
      if (item.category != _selectedCategory) return false;
      if (query.isEmpty) return true;
      final haystack = [
        item.name,
        item.subType,
        item.composition,
        item.activeMatter,
        item.productForm,
        item.variety,
        item.associatedCulture,
        item.plantMaterialType,
        item.brand,
      ].whereType<String>().join(' ');
      return normalizedSearchContains(haystack, query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _visibleItems;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Stocks',
              primaryAction: AgriPageAction(
                label: 'Ajouter un achat',
                onPressed: _isLoading ? null : _openAddScreen,
              ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadStocks,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    widget.tabs,
                    const SizedBox(height: 16),
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton(rows: 6)
                        else if (_error != null)
                          StockError(message: _error!, onRetry: _loadStocks)
                        else ...[
                          SearchField(
                            controller: _searchController,
                            hintText: 'Rechercher dans le stock',
                          ),
                          const SizedBox(height: 12),
                          AgriFilterChips<StockCategory>(
                            values: StockCategory.values,
                            selected: _selectedCategory,
                            labelOf: (category) =>
                                '${_tabLabel(category)}  ${_countOf(category)}',
                            onSelect: (category) =>
                                setState(() => _selectedCategory = category),
                          ),
                          const SizedBox(height: 16),
                          if (visibleItems.isEmpty)
                            _EmptyStockState(category: _selectedCategory)
                          else
                            _StockTable(
                              items: visibleItems,
                              onOpen: _openMovements,
                            ),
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

class IntrantMovementsScreen extends StatefulWidget {
  const IntrantMovementsScreen({super.key, required this.item});

  final IntrantStockItem item;

  @override
  State<IntrantMovementsScreen> createState() => _IntrantMovementsScreenState();
}

class _IntrantMovementsScreenState extends State<IntrantMovementsScreen>
    with LiveServerData {
  final _api = IntrantsStockApi();

  late IntrantStockItem _item;
  var _movements = <IntrantStockMovement>[];
  var _isLoading = true;
  String? _error;

  @override
  List<String> get serverData => const ['/stocks/intrants/'];

  @override
  Future<void> reloadQuietly() => _loadMovements();

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _loadMovements();
  }

  Future<void> _loadMovements() async {
    setState(() {
      _isLoading = _movements.isEmpty;
      _error = null;
    });

    try {
      final result = await _api.findMovements(widget.item);
      if (!mounted) return;
      setState(() {
        _item = result.item;
        _movements = result.movements;
        _isLoading = false;
      });
    } on IntrantsStockApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des mouvements impossible';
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
            AgriAppBar(
              title: withAccents(_item.name),
              subtitle: _detailLineForItem(_item),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadMovements,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    _StockFigures(item: _item),
                    const SizedBox(height: 24),
                    const AgriPanelTitle('Achats et utilisations'),
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton()
                        else if (_error != null)
                          StockError(message: _error!, onRetry: _loadMovements)
                        else if (_movements.isEmpty)
                          const EmptyState(
                            icon: Icons.swap_vert,
                            title: 'Aucun mouvement pour cet article',
                            subtitle:
                                'Ses achats et ses utilisations apparaîtront ici.',
                          )
                        else
                          _MovementsTable(item: _item, movements: _movements),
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

class _StockTable extends StatelessWidget {
  const _StockTable({required this.items, required this.onOpen});

  final List<IntrantStockItem> items;
  final ValueChanged<IntrantStockItem> onOpen;

  static String _quantity(IntrantStockItem item) =>
      '${formatStockNumber(item.stockQuantity)}\u00a0${item.unitLabel}';

  static String _price(IntrantStockItem item) =>
      '${formatMoney(item.weightedUnitPrice)}/${item.unitLabel}';

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<IntrantStockItem>(
      rows: items,
      onOpen: onOpen,
      columns: [
        AgriTableColumn(
          label: 'Article',
          flex: 5,
          cell: (item) => AgriNameCell(
            withAccents(item.name),
            detail: _detailLineForItem(item),
          ),
        ),
        AgriTableColumn(
          label: 'Dernier achat',
          cell: (item) => AgriTextCell(formatDateTimeFr(item.lastPurchaseDate)),
        ),
        AgriTableColumn(
          label: 'Prix moyen',
          flex: 3,
          numeric: true,
          cell: (item) => AgriTextCell(_price(item)),
        ),
        AgriTableColumn(
          label: 'En stock',
          numeric: true,
          cell: (item) => AgriTextCell(
            _quantity(item),
            strong: true,
            color: item.alert ? AppColors.error : null,
          ),
        ),
        AgriTableColumn(
          label: 'Statut',
          cell: (item) => item.alert
              ? const _LowStockBadge()
              : const AgriStatusBadge(
                  label: 'Suffisant',
                  tone: AgriBadgeTone.success,
                  compact: true,
                ),
        ),
      ],
      trailingWidth: 32,
      trailing: (_) => const AgriRowChevron(),
      compact: (item) => AgriListRow(
        title: withAccents(item.name),
        subtitle: _price(item),
        badge: item.alert ? const _LowStockBadge() : null,
        value: _quantity(item),
        valueColor: item.alert ? AppColors.error : null,
        onTap: () => onOpen(item),
      ),
    );
  }
}

class _LowStockBadge extends StatelessWidget {
  const _LowStockBadge();

  @override
  Widget build(BuildContext context) => const AgriStatusBadge(
    label: 'Stock faible',
    tone: AgriBadgeTone.danger,
    compact: true,
  );
}

class _EmptyStockState extends StatelessWidget {
  const _EmptyStockState({required this.category});

  final StockCategory category;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: EmptyState(
        icon: _categoryIcon(category),
        title: 'Aucun article dans ${category.label.toLowerCase()}',
        subtitle: _emptyHint(category),
      ),
    );
  }
}

String? _detailLineForItem(IntrantStockItem item) {
  String clean(List<String?> values) {
    return values
        .whereType<String>()
        .where((text) => text.trim().isNotEmpty)
        .join(', ');
  }

  final detail = switch (item.category) {
    StockCategory.fertilizer => clean([
      item.composition,
      item.subType,
      item.brand,
    ]),
    StockCategory.phyto => clean([
      item.subType,
      item.productForm,
      item.activeMatter,
      item.brand,
    ]),
    StockCategory.seedPlant => clean([
      item.plantMaterialType,
      item.associatedCulture,
      item.variety,
    ]),
    StockCategory.fuel => clean([item.subType, item.brand]),
    StockCategory.other => clean([item.subType, item.conditionnement]),
  };
  return detail.isEmpty ? null : withAccents(detail);
}

String _tabLabel(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => 'Fertilisants',
    StockCategory.phyto => 'Produits phyto',
    StockCategory.seedPlant => 'Semences & plants',
    StockCategory.fuel => 'Carburants',
    StockCategory.other => 'Autres',
  };
}

String _emptyHint(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer =>
      'Ajoutez un achat pour créer ou alimenter un stock de fertilisant.',
    StockCategory.phyto =>
      'Ajoutez un achat pour suivre vos produits phytosanitaires.',
    StockCategory.seedPlant =>
      'Ajoutez semences, plants ou tubercules-semences.',
    StockCategory.fuel =>
      'Ajoutez diesel, gasoil ou essence pour préparer le suivi matériel.',
    StockCategory.other =>
      'Ajoutez les articles utiles hors catégories principales.',
  };
}

IconData _categoryIcon(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => Icons.science_outlined,
    StockCategory.phyto => Icons.health_and_safety_outlined,
    StockCategory.seedPlant => Icons.spa_outlined,
    StockCategory.fuel => Icons.local_gas_station_outlined,
    StockCategory.other => Icons.inventory_2_outlined,
  };
}

class _StockFigures extends StatelessWidget {
  const _StockFigures({required this.item});

  final IntrantStockItem item;

  @override
  Widget build(BuildContext context) {
    final expiry = item.nextExpirationDate;
    return AgriFigures([
      AgriFigure(
        label: 'En stock',
        value: '${formatStockNumber(item.stockQuantity)} ${item.unitLabel}',
        valueColor: item.alert ? AppColors.error : null,
        note: item.alert ? 'Stock faible' : null,
        noteColor: item.alert ? AppColors.error : null,
      ),
      AgriFigure(
        label: 'Prix moyen',
        value: '${formatMoney(item.weightedUnitPrice)}/${item.unitLabel}',
      ),
      AgriFigure(
        label: 'Valeur du stock',
        value: formatMoney(
          item.stockQuantity * item.weightedUnitPrice,
          decimals: 0,
        ),
      ),
      if (expiry != null)
        AgriFigure(label: 'Expire le', value: formatStockDate(expiry)),
    ]);
  }
}

class _MovementsTable extends StatelessWidget {
  const _MovementsTable({required this.item, required this.movements});

  final IntrantStockItem item;
  final List<IntrantStockMovement> movements;

  String _unit(IntrantStockMovement movement) =>
      movement.unit == null || movement.unit == 'unite'
      ? item.unitLabel
      : movement.unit!;

  /// Un achat s'ajoute au stock, une utilisation s'en retire.
  String _quantity(IntrantStockMovement movement) =>
      '${movement.isPositive ? '+' : '−'}${formatStockNumber(movement.quantity.abs())} ${_unit(movement)}';

  Color? _color(IntrantStockMovement movement) =>
      movement.isPositive ? AppColors.success : null;

  static String? _origin(IntrantStockMovement movement) {
    final origin = [
      ?(movement.supplier ?? movement.note ?? movement.source),
      ?movement.conditionnement,
      if (movement.lot != null) 'lot ${movement.lot}',
    ].join(', ');
    return origin.isEmpty ? null : withAccents(origin);
  }

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<IntrantStockMovement>(
      rows: movements,
      columns: [
        AgriTableColumn(
          label: 'Mouvement',
          flex: 5,
          cell: (movement) =>
              AgriNameCell(movement.typeLabel, detail: _origin(movement)),
        ),
        AgriTableColumn(
          label: 'Date',
          cell: (movement) => AgriTextCell(formatStockDate(movement.date)),
        ),
        AgriTableColumn(
          label: 'Quantité',
          numeric: true,
          cell: (movement) => AgriTextCell(
            _quantity(movement),
            strong: true,
            color: _color(movement),
          ),
        ),
        AgriTableColumn(
          label: 'Prix unitaire',
          numeric: true,
          cell: (movement) => AgriTextCell(
            '${formatMoney(movement.unitPrice)}/${_unit(movement)}',
          ),
        ),
        AgriTableColumn(
          label: 'Total',
          numeric: true,
          cell: (movement) => AgriTextCell(formatMoney(movement.totalPrice)),
        ),
      ],
      compact: (movement) => AgriListRow(
        title: movement.typeLabel,
        subtitle: [
          formatStockDate(movement.date),
          formatMoney(movement.totalPrice),
          ?_origin(movement),
        ].join(', '),
        value: _quantity(movement),
        valueColor: _color(movement),
      ),
    );
  }
}
