import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/equipement_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/search_field.dart';
import 'equipment_detail_screen.dart';
import '../utils/format_helpers.dart';
import '../theme/app_spacing.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_filter_chips.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/equipment/equipment_form.dart';
import '../widgets/material_icon.dart';
import '../widgets/agri_fade.dart';

class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen> with LiveServerData {
  final _api = EquipementApi();

  late AppUser _currentUser;
  var _isLoading = true;
  String? _error;
  var _references = <MaterialReference>[];
  var _items = <EquipmentItem>[];
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedFamily;

  @override
  List<String> get serverData => const ['/equipements/'];

  @override
  Future<void> reloadQuietly() => _load();

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = _items.isEmpty;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        _api.findReferences(),
        _api.findByExploitation(widget.exploitation.id),
      ]);
      if (!mounted) return;
      setState(() {
        _references = results[0] as List<MaterialReference>;
        _items = results[1] as List<EquipmentItem>;
        _isLoading = false;
      });
    } on EquipementApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des équipements impossible';
        _isLoading = false;
      });
    }
  }

  void _openDetail(EquipmentItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EquipmentDetailScreen(
          user: _currentUser,
          equipment: item,
          onEdit: (current) async {
            await _openForm(item: current);
            return _items.where((row) => row.id == current.id).firstOrNull;
          },
        ),
      ),
    );
  }

  Future<void> _openForm({EquipmentItem? item}) async {
    final saved = await showAgriSheet<bool>(
      context,
      isForm: true,
      builder: (_) => EquipmentForm(
        exploitationId: widget.exploitation.id,
        materials: _references,
        initial: item,
      ),
    );
    if (saved != true) return;
    await _load();
    if (!mounted) return;
    _showMessage(
      item == null ? 'Matériel ajouté.' : 'Matériel modifié.',
      type: AgriSnackType.success,
    );
  }

  Future<void> _setActive(EquipmentItem item, bool active) async {
    try {
      await _api.setActive(item.id, active);
      await _load();
      if (!mounted) return;
      _showMessage(
        active
            ? '${item.internalName} est de nouveau actif.'
            : '${item.internalName} est désactivé.',
        type: AgriSnackType.success,
      );
    } on EquipementApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    final sortedFamilies = _items.map((i) => i.family).toSet().toList()..sort();
    final families = withOtherChoicesLast(
      sortedFamilies,
      labelOf: (family) => family,
    );
    final filteredItems = [
      for (final item in _items)
        if ((_selectedFamily == null || item.family == _selectedFamily) &&
            normalizedSearchContains(
              '${item.internalName} ${item.referenceName}',
              _searchQuery,
            ))
          item,
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Équipement',
              primaryAction: AgriPageAction(
                label: 'Ajouter un équipement',
                onPressed: _references.isEmpty ? null : () => _openForm(),
              ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _load,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const AgriListSkeleton(rows: 6)
                        else if (_error != null)
                          AgriErrorState(message: _error!, onRetry: _load)
                        else if (_items.isEmpty)
                          EmptyState(
                            icon: Icons.agriculture_outlined,
                            title: 'Aucun équipement pour le moment',
                            subtitle:
                                'Ajoutez votre matériel : son coût horaire sera calculé et repris dans vos opérations.',
                            actionLabel: 'Ajouter un équipement',
                            onAction: () => _openForm(),
                          )
                        else ...[
                          SearchField(
                            controller: _searchController,
                            hintText: 'Rechercher un équipement',
                            onChanged: (value) =>
                                setState(() => _searchQuery = value.trim()),
                          ),
                          if (families.length > 1) ...[
                            const SizedBox(height: 12),
                            AgriFilterChips<String?>(
                              values: [null, ...families],
                              selected: _selectedFamily,
                              labelOf: (family) => family ?? 'Tous',
                              onSelect: (family) =>
                                  setState(() => _selectedFamily = family),
                            ),
                          ],
                          const SizedBox(height: 16),
                          if (filteredItems.isEmpty)
                            const EmptyState(
                              icon: Icons.search_off,
                              title: 'Aucun équipement ne correspond',
                              subtitle:
                                  'Essayez un autre nom ou un autre type.',
                            )
                          else
                            _buildTable(filteredItems),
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

  Widget _buildTable(List<EquipmentItem> items) {
    Widget menu(EquipmentItem item) => AgriRowMenu([
      AgriRowAction('Modifier', () => _openForm(item: item)),
      AgriRowAction(
        item.active ? 'Désactiver' : 'Réactiver',
        () => _setActive(item, !item.active),
        danger: item.active,
      ),
    ]);
    return AgriDataTable<EquipmentItem>(
      rows: items,
      onOpen: _openDetail,
      columns: [
        AgriTableColumn(
          label: 'Matériel',
          flex: 5,
          cell: (item) => AgriNameCell(
            item.internalName,
            leading: MaterialIcon(
              name: item.referenceName,
              family: item.family,
            ),
            detail: item.referenceName,
          ),
        ),
        AgriTableColumn(
          label: 'État',
          cell: (item) => AgriTextCell(_stateLabel(item.currentState)),
        ),
        AgriTableColumn(
          label: 'Carburant',
          cell: (item) => AgriTextCell(_fuelLabel(item)),
        ),
        AgriTableColumn(
          label: 'Heures par an',
          numeric: true,
          cell: (item) => AgriTextCell(formatQuantity(item.annualHours)),
        ),
        AgriTableColumn(
          label: 'Coût hors carburant',
          flex: 3,
          numeric: true,
          cell: (item) => AgriTextCell(
            formatCostPerHour(item.hourlyCostWithoutFuel),
            strong: true,
          ),
        ),
        AgriTableColumn(
          label: 'Statut',
          cell: (item) => _ActiveBadge(isActive: item.active),
        ),
      ],
      trailing: menu,
      compact: (item) => AgriListRow(
        leading: MaterialIcon(name: item.referenceName, family: item.family),
        title: item.internalName,
        subtitle:
            '${item.referenceName}, ${_stateLabel(item.currentState).toLowerCase()}',
        badge: item.active ? null : const _ActiveBadge(isActive: false),
        value: formatCostPerHour(item.hourlyCostWithoutFuel),
        valueBelow: true,
        menu: menu(item),
        onTap: () => _openDetail(item),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) => AgriStatusBadge(
    label: isActive ? 'Actif' : 'Désactivé',
    tone: isActive ? AgriBadgeTone.success : AgriBadgeTone.neutral,
    compact: true,
  );
}

String _stateLabel(String state) => switch (state) {
  'tres_bon' => 'Très bon état',
  'bon' => 'Bon état',
  'moyen' => 'État moyen',
  'a_reparer' => 'À réparer',
  _ => state,
};

String _fuelLabel(EquipmentItem item) =>
    item.consumesFuel ? item.fuelLabel ?? 'Non précisé' : 'Aucun';
