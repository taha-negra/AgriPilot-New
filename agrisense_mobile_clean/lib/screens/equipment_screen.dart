import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/equipement_api.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../utils/material_visual.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_text_field.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/bottom_sheet_handle.dart';
import '../widgets/search_field.dart';
import 'equipment_detail_screen.dart';
import 'profile_screen.dart';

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

class _EquipmentScreenState extends State<EquipmentScreen> {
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
      _isLoading = true;
      _error = null;
    });
    try {
      final refs = await _api.findReferences();
      final items = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _references = refs;
        _items = items;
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

  Future<void> _openProfile() async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updatedUser == null || !mounted) return;
    setState(() => _currentUser = updatedUser);
  }

  void _openDetail(EquipmentItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            EquipmentDetailScreen(user: _currentUser, equipment: item),
      ),
    );
  }

  Future<void> _openForm({EquipmentItem? item}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EquipmentFormSheet(
        api: _api,
        exploitationId: widget.exploitation.id,
        references: _references,
        initial: item,
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _setActive(EquipmentItem item, bool active) async {
    try {
      await _api.setActive(item.id, active);
      await _load();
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
    final filteredItems = _items.where((item) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          item.internalName.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) ||
          item.referenceName.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesFamily =
          _selectedFamily == null || item.family == _selectedFamily;
      return matchesSearch && matchesFamily;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Équipements & matériels',
                  centerTitle: false,
                  fontSize: 21,
                  titleColor: Theme.of(context).colorScheme.onSurface,
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                  trailing: IconButton(
                    tooltip: 'Profil',
                    onPressed: _openProfile,
                    icon: const Icon(Icons.person_outline),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                      children: [
                        FilledButton.icon(
                          onPressed: _references.isEmpty
                              ? null
                              : () => _openForm(),
                          icon: const Icon(Icons.add),
                          label: const Text('Ajouter un équipement permanent'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SearchField(
                          controller: _searchController,
                          hintText: 'Rechercher un équipement...',
                          onChanged: (value) =>
                              setState(() => _searchQuery = value),
                        ),
                        const SizedBox(height: 10),
                        if (families.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilterChip(
                                label: const Text('Tous'),
                                selected: _selectedFamily == null,
                                onSelected: (_) =>
                                    setState(() => _selectedFamily = null),
                                selectedColor: AppColors.primary.withValues(
                                  alpha: 0.15,
                                ),
                                checkmarkColor: AppColors.primary,
                                labelStyle: TextStyle(
                                  color: _selectedFamily == null
                                      ? AppColors.primary
                                      : AppColors.text,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              for (final family in families)
                                FilterChip(
                                  label: Text(family),
                                  selected: _selectedFamily == family,
                                  onSelected: (_) =>
                                      setState(() => _selectedFamily = family),
                                  selectedColor: AppColors.primary.withValues(
                                    alpha: 0.15,
                                  ),
                                  checkmarkColor: AppColors.primary,
                                  labelStyle: TextStyle(
                                    color: _selectedFamily == family
                                        ? AppColors.primary
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        if (families.isNotEmpty) const SizedBox(height: 10),
                        if (_isLoading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(30),
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        else if (_error != null)
                          _EquipmentInfoCard(
                            icon: Icons.error_outline,
                            title: 'Chargement impossible',
                            subtitle: _error!,
                            actionLabel: 'Réessayer',
                            onAction: _load,
                          )
                        else if (filteredItems.isEmpty)
                          EmptyState(
                            icon: Icons.precision_manufacturing_outlined,
                            title: 'Aucun équipement permanent',
                            subtitle:
                                'Ajoutez les matériels possédés par l’exploitation pour les réutiliser dans les opérations agricoles.',
                            actionLabel: 'Ajouter',
                            onAction: () => _openForm(),
                          )
                        else
                          for (final item in filteredItems) ...[
                            _EquipmentCard(
                              item: item,
                              onEdit: () => _openForm(item: item),
                              onToggle: (active) => _setActive(item, active),
                              onTap: () => _openDetail(item),
                            ),
                            const SizedBox(height: 10),
                          ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EquipmentCard extends StatelessWidget {
  const _EquipmentCard({
    required this.item,
    required this.onEdit,
    required this.onToggle,
    required this.onTap,
  });

  final EquipmentItem item;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Builder(
                  builder: (_) {
                    final v = resolveMaterialVisual(
                      referenceName: item.referenceName,
                      family: item.family,
                    );
                    return Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: v.background,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(v.icon, color: v.foreground, size: 22),
                    );
                  },
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.internalName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '${item.referenceName} • ${item.currentState}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: item.active,
                  onChanged: onToggle,
                  activeThumbColor: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _EquipmentPill(
                  '${_fmt(item.hourlyCostWithoutFuel)} MAD/h hors carburant',
                ),
                _EquipmentPill('${_fmt(item.annualHours)} h/an'),
                if (item.consumesFuel && item.fuelType != null)
                  _EquipmentPill(item.fuelType!),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Amortissement ${_fmt(item.hourlyDepreciation)} MAD/h • Entretien ${_fmt(item.hourlyMaintenance)} MAD/h',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Modifier',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  color: scheme.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentFormSheet extends StatefulWidget {
  const _EquipmentFormSheet({
    required this.api,
    required this.exploitationId,
    required this.references,
    required this.initial,
  });

  final EquipementApi api;
  final int exploitationId;
  final List<MaterialReference> references;
  final EquipmentItem? initial;

  @override
  State<_EquipmentFormSheet> createState() => _EquipmentFormSheetState();
}

class _EquipmentFormSheetState extends State<_EquipmentFormSheet> {
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _purchasePriceController = TextEditingController();
  final _maintenanceController = TextEditingController();
  final _lifeController = TextEditingController();
  final _annualHoursController = TextEditingController();
  final _residualRateController = TextEditingController();
  final _acquisitionYearController = TextEditingController();
  final _manufacturingYearController = TextEditingController();
  final _usedHoursBeforePurchaseController = TextEditingController();
  final _usedRepairIncreaseController = TextEditingController();
  final _reconditioningCostController = TextEditingController();
  final _powerController = TextEditingController();
  final _consumptionController = TextEditingController();
  final _remarkController = TextEditingController();
  final _customTypeController = TextEditingController();

  MaterialReference? _reference;
  var _acquisitionState = 'neuf';
  var _currentState = 'bon';
  var _active = true;
  String? _fuelType;
  var _isSaving = false;
  var _maintenanceEditedByUser = false;
  var _usedRepairIncreaseEditedByUser = false;
  var _lifeEditedByUser = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      for (final ref in widget.references) {
        if (ref.id == initial.referenceId) {
          _reference = ref;
          break;
        }
      }
      _nameController.text = initial.internalName;
      _purchasePriceController.text = _fmt(initial.purchasePrice);
      _maintenanceController.text = _fmt(initial.annualMaintenance);
      _lifeController.text = _fmt(initial.lifeYears);
      _lifeEditedByUser = true;
      _annualHoursController.text = _fmt(initial.annualHours);
      _residualRateController.text = _fmt(initial.residualRate);
      _acquisitionYearController.text =
          '${initial.acquisitionYear ?? DateTime.now().year}';
      _acquisitionState = initial.acquisitionState;
      if (initial.manufacturingYear != null) {
        _manufacturingYearController.text = '${initial.manufacturingYear}';
      }
      if (initial.usedHoursBeforePurchase != null) {
        _usedHoursBeforePurchaseController.text = _fmt(
          initial.usedHoursBeforePurchase!,
        );
      }
      if (initial.usedRepairIncreasePct != null) {
        _usedRepairIncreaseController.text = _fmt(
          initial.usedRepairIncreasePct!,
        );
        _usedRepairIncreaseEditedByUser = true;
      }
      _reconditioningCostController.text = _fmt(initial.reconditioningCost);
      _currentState = initial.currentState;
      _active = initial.active;
      _fuelType = initial.fuelType;
      _customTypeController.text = initial.customType ?? '';
      _maintenanceEditedByUser = !_isClose(
        initial.annualMaintenance,
        _suggestedAnnualMaintenance,
      );
      if (initial.consumptionLH != null) {
        _consumptionController.text = _fmt(initial.consumptionLH!);
      }
    } else if (widget.references.isNotEmpty) {
      _selectReference(widget.references.first);
      _acquisitionYearController.text = '${DateTime.now().year}';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _purchasePriceController.dispose();
    _maintenanceController.dispose();
    _lifeController.dispose();
    _annualHoursController.dispose();
    _residualRateController.dispose();
    _acquisitionYearController.dispose();
    _manufacturingYearController.dispose();
    _usedHoursBeforePurchaseController.dispose();
    _usedRepairIncreaseController.dispose();
    _reconditioningCostController.dispose();
    _powerController.dispose();
    _consumptionController.dispose();
    _remarkController.dispose();
    _customTypeController.dispose();
    super.dispose();
  }

  /// Applique les valeurs catalogue du materiel choisi.
  ///
  /// Strategie : quand l'utilisateur change explicitement de type de materiel,
  /// on force les valeurs proposees (nom interne, duree de vie, heures/an,
  /// valeur residuelle, carburant, consommation). C'est volontaire :
  /// changer de matériel = vouloir les defaults du nouveau matériel. Si
  /// l'utilisateur veut personnaliser, il modifie APRES la selection.
  ///
  /// Exception : on ne touche pas au nom interne en mode edition tant que
  /// la reference reste la meme que celle d'origine, pour ne pas detruire un
  /// nom personnalise au premier rendu.
  void _selectReference(MaterialReference reference) {
    final previousReferenceId = _reference?.id;
    final isExplicitChange =
        previousReferenceId != null && previousReferenceId != reference.id;
    final isFirstSelection = previousReferenceId == null;

    setState(() {
      _reference = reference;

      // Nom interne : ecrasement uniquement si premiere selection (champ vide)
      // OU si l'utilisateur change EXPLICITEMENT de materiel. En mode edition
      // sans changement, on respecte le nom personnalise existant.
      final currentName = _nameController.text.trim();
      if (currentName.isEmpty || isExplicitChange) {
        _nameController.text = reference.name;
      } else if (isFirstSelection && currentName.isEmpty) {
        _nameController.text = reference.name;
      }
      if (!_isOtherReference(reference) && isExplicitChange) {
        _customTypeController.clear();
      }

      // Valeurs catalogue toujours rafraichies (l'utilisateur peut surcharger
      // ensuite en editant le champ).
      _lifeController.text = _fmt(reference.defaultLifeYears);
      _annualHoursController.text = _fmt(reference.suggestedAnnualHours);
      _residualRateController.text = _fmt(reference.defaultResidualRate);
      _fuelType = reference.energyType;
      if (isExplicitChange) {
        _maintenanceEditedByUser = false;
        _usedRepairIncreaseEditedByUser = false;
        _lifeEditedByUser = false;
      }
      _syncUsedRepairIncreaseFromMachineState();
      _syncLifeFromMachineState();
      _syncMaintenanceFromReference();

      // Consommation : on rafraichit aussi sur changement explicite, et on
      // initialise quand le champ est vide. On ne vide PAS si la nouvelle
      // reference n'a pas de conso (le materiel n'est plus motorise).
      if (reference.referenceConsumption != null) {
        if (_consumptionController.text.trim().isEmpty || isExplicitChange) {
          _consumptionController.text = _fmt(reference.referenceConsumption!);
        }
      } else if (isExplicitChange) {
        _consumptionController.clear();
      }
    });
  }

  double get _purchasePrice => _num(_purchasePriceController.text) ?? 0;
  double get _maintenance => _num(_maintenanceController.text) ?? 0;
  double get _life => _num(_lifeController.text) ?? 0;
  double get _hours => _num(_annualHoursController.text) ?? 0;
  double get _residualRate => _num(_residualRateController.text) ?? 0;
  bool get _isUsedEquipment => _acquisitionState == 'occasion';
  double get _usedHoursBeforePurchase =>
      _num(_usedHoursBeforePurchaseController.text) ?? 0;
  double get _usedRepairIncreasePct =>
      _num(_usedRepairIncreaseController.text) ?? 0;
  double get _reconditioningCost =>
      _num(_reconditioningCostController.text) ?? 0;
  double get _baseAnnualMaintenance {
    final repairRate = _reference?.repairRatePct;
    if (repairRate == null || _purchasePrice <= 0) return 0;
    return _purchasePrice * repairRate / 100;
  }

  double get _suggestedAnnualMaintenance {
    if (_baseAnnualMaintenance <= 0) return 0;
    return _isUsedEquipment
        ? _baseAnnualMaintenance * (1 + _usedRepairIncreasePct / 100) +
              _firstYearReconditioningCost
        : _baseAnnualMaintenance;
  }

  int get _machineAgeYears {
    final currentYear = DateTime.now().year;
    final manufacturingYear = int.tryParse(
      _manufacturingYearController.text.trim(),
    );
    final acquisitionYear =
        int.tryParse(_acquisitionYearController.text.trim()) ?? currentYear;
    final year = manufacturingYear ?? acquisitionYear;
    return (currentYear - year).clamp(0, 1000);
  }

  double get _suggestedUsedRepairIncreasePct {
    if (!_isUsedEquipment) return 0;
    final refLife = (_reference?.defaultLifeYears ?? _life).clamp(1, 1000);
    final refHours = (_reference?.suggestedAnnualHours ?? _hours).clamp(
      1,
      100000,
    );
    final ageRatio = (_machineAgeYears / refLife).clamp(0, 1);
    final hourRatio = (_usedHoursBeforePurchase / (refLife * refHours)).clamp(
      0,
      1,
    );
    final wearRatio = [
      ageRatio,
      hourRatio,
      0.2,
    ].reduce((a, b) => a > b ? a : b);
    var suggested = 15 + wearRatio * 60;
    if (_currentState == 'moyen') suggested += 10;
    if (_currentState == 'a_reparer') suggested += 25;
    if (_currentState == 'tres_bon') suggested -= 5;
    return suggested.clamp(10, 100).toDouble();
  }

  double get _suggestedUsefulLifeYears {
    final refLife = (_reference?.defaultLifeYears ?? _life).clamp(1, 1000);
    if (!_isUsedEquipment) return refLife.toDouble();
    final refHours = (_reference?.suggestedAnnualHours ?? _hours).clamp(
      1,
      100000,
    );
    final acquisitionYear =
        int.tryParse(_acquisitionYearController.text.trim()) ??
        DateTime.now().year;
    final manufacturingYear = int.tryParse(
      _manufacturingYearController.text.trim(),
    );
    final ageAtPurchase = manufacturingYear == null
        ? 0.0
        : (acquisitionYear - manufacturingYear).clamp(0, 1000).toDouble();
    final hoursEquivalentYears = _usedHoursBeforePurchase / refHours;
    final consumedLife = [
      ageAtPurchase,
      hoursEquivalentYears,
    ].reduce((a, b) => a > b ? a : b);
    return (refLife - consumedLife).clamp(1, refLife).toDouble();
  }

  double get _firstYearReconditioningCost {
    if (!_isUsedEquipment) return 0;
    final acquisitionYear =
        int.tryParse(_acquisitionYearController.text.trim()) ??
        DateTime.now().year;
    final ageSincePurchase = DateTime.now().year - acquisitionYear;
    return ageSincePurchase <= 1 ? _reconditioningCost : 0;
  }

  double get _residualValue => _purchasePrice * _residualRate;
  double get _annualDepreciation {
    if (_life <= 0) return 0;
    final acquisitionYear =
        int.tryParse(_acquisitionYearController.text.trim()) ??
        DateTime.now().year;
    final age = DateTime.now().year - acquisitionYear;
    if (age > _life) return 0;
    return (_purchasePrice - _residualValue) / _life;
  }

  double get _hourlyDepreciation =>
      _hours <= 0 ? 0 : _annualDepreciation / _hours;
  double get _hourlyMaintenance => _hours <= 0 ? 0 : _maintenance / _hours;
  double get _hourlyCost => _hourlyDepreciation + _hourlyMaintenance;

  bool _isOtherReference([MaterialReference? reference]) {
    final current = reference ?? _reference;
    if (current == null) return false;
    final name = current.name.toLowerCase();
    final type = current.materialType?.toLowerCase() ?? '';
    return name.contains('autre') || type.contains('autre');
  }

  void _syncMaintenanceFromReference() {
    final repairRate = _reference?.repairRatePct;
    if (_maintenanceEditedByUser || repairRate == null || _purchasePrice <= 0) {
      return;
    }
    _maintenanceController.text = _fmt(_suggestedAnnualMaintenance);
  }

  void _syncUsedRepairIncreaseFromMachineState() {
    if (!_isUsedEquipment || _usedRepairIncreaseEditedByUser) return;
    _usedRepairIncreaseController.text = _fmt(_suggestedUsedRepairIncreasePct);
  }

  void _syncLifeFromMachineState() {
    if (_lifeEditedByUser) return;
    _lifeController.text = _fmt(_suggestedUsefulLifeYears);
  }

  Future<void> _openReferenceSelector() async {
    final selected = await showModalBottomSheet<MaterialReference>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      useSafeArea: true,
      builder: (_) => _MaterialReferenceSelectorSheet(
        references: widget.references,
        selectedId: _reference?.id,
      ),
    );
    if (selected != null) {
      _selectReference(selected);
    }
  }

  Future<void> _save() async {
    final ref = _reference;
    if (ref == null) return;
    if (_nameController.text.trim().isEmpty) {
      _showMessage('Saisissez le nom interne de l’équipement.');
      return;
    }
    if (_isOtherReference(ref) && _customTypeController.text.trim().isEmpty) {
      _showMessage('Précisez le type de matériel.');
      return;
    }
    if (_purchasePrice < 0 || _maintenance < 0 || _life <= 0 || _hours <= 0) {
      _showMessage(
        'Vérifiez le prix, l’entretien, la durée de vie et les heures annuelles.',
      );
      return;
    }
    if (_isUsedEquipment &&
        (_usedHoursBeforePurchase < 0 ||
            _usedRepairIncreasePct < 0 ||
            _reconditioningCost < 0)) {
      _showMessage(
        'Vérifiez les heures déjà effectuées, la majoration et le coût de remise en état.',
      );
      return;
    }
    if (ref.consumesFuel && (_fuelType == null || _fuelType!.isEmpty)) {
      _showMessage('Choisissez le type de carburant.');
      return;
    }
    final payload = <String, dynamic>{
      'id_exploitation': widget.exploitationId,
      'id_materiel_reference': ref.id,
      'type_em': _isOtherReference(ref)
          ? _customTypeController.text.trim()
          : ref.name,
      'nom_interne': _nameController.text.trim(),
      'marque': _blank(_brandController.text),
      'modele': _blank(_modelController.text),
      'etat_acquisition': _acquisitionState,
      'annee_acquisition': int.tryParse(_acquisitionYearController.text.trim()),
      'annee_fabrication': int.tryParse(
        _manufacturingYearController.text.trim(),
      ),
      'heures_utilisation_avant_achat': _isUsedEquipment
          ? _num(_usedHoursBeforePurchaseController.text)
          : null,
      'majoration_reparation_occasion_pct': _isUsedEquipment
          ? _usedRepairIncreasePct
          : null,
      'cout_remise_etat_initiale_mad': _isUsedEquipment
          ? _reconditioningCost
          : 0,
      'etat_actuel': _currentState,
      'actif': _active,
      'prix_achat_mad': _purchasePrice,
      'cout_annuel_entretien_mad': _maintenance,
      'duree_vie_retenue_ans': _life,
      'heures_annuelles_retenues': _hours,
      'taux_valeur_residuelle_applique': _residualRate,
      'type_carburant': _fuelType,
      'puissance_ch': _num(_powerController.text),
      'consommation_moyenne_l_h': _num(_consumptionController.text),
      'remarque': _blank(_remarkController.text),
    };

    setState(() => _isSaving = true);
    try {
      if (widget.initial == null) {
        await widget.api.create(payload);
      } else {
        await widget.api.update(widget.initial!.id, payload);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on EquipementApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    final ref = _reference;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, inset + 22),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BottomSheetHandle(),
            Text(
              widget.initial == null
                  ? 'Ajouter un équipement permanent'
                  : 'Modifier l’équipement',
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            _SheetSectionTitle('Identification'),
            _MaterialReferenceField(
              reference: ref,
              onTap: _openReferenceSelector,
            ),
            if (_isOtherReference())
              _TextInput(
                controller: _customTypeController,
                label: 'Type de matériel personnalisé',
                onChanged: (_) => setState(() {}),
              ),
            _TextInput(controller: _nameController, label: 'Nom interne'),
            Row(
              children: [
                Expanded(
                  child: _TextInput(
                    controller: _brandController,
                    label: 'Marque',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TextInput(
                    controller: _modelController,
                    label: 'Modèle',
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _DropdownField<String>(
                    label: 'État acquisition',
                    value: _acquisitionState,
                    items: const {'neuf': 'Neuf', 'occasion': 'Occasion'},
                    onChanged: (value) {
                      setState(() {
                        _acquisitionState = value ?? 'neuf';
                        _maintenanceEditedByUser = false;
                        _usedRepairIncreaseEditedByUser = false;
                        _lifeEditedByUser = false;
                        _syncUsedRepairIncreaseFromMachineState();
                        _syncLifeFromMachineState();
                        _syncMaintenanceFromReference();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DropdownField<String>(
                    label: 'État actuel',
                    value: _currentState,
                    items: const {
                      'tres_bon': 'Très bon',
                      'bon': 'Bon',
                      'moyen': 'Moyen',
                      'a_reparer': 'À réparer',
                    },
                    onChanged: (value) {
                      setState(() {
                        _currentState = value ?? 'bon';
                        _syncUsedRepairIncreaseFromMachineState();
                        _syncLifeFromMachineState();
                        _syncMaintenanceFromReference();
                      });
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _TextInput(
                    controller: _acquisitionYearController,
                    label: 'Année acquisition',
                    keyboardType: TextInputType.number,
                    onChanged: (_) {
                      _syncLifeFromMachineState();
                      _syncMaintenanceFromReference();
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TextInput(
                    controller: _manufacturingYearController,
                    label: 'Année fabrication',
                    keyboardType: TextInputType.number,
                    onChanged: (_) {
                      _syncUsedRepairIncreaseFromMachineState();
                      _syncLifeFromMachineState();
                      _syncMaintenanceFromReference();
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
            if (_isUsedEquipment) ...[
              _UsedEquipmentHelp(
                machineAgeYears: _machineAgeYears,
                baseAnnualMaintenance: _baseAnnualMaintenance,
                suggestedIncreasePct: _suggestedUsedRepairIncreasePct,
                firstYearReconditioning: _firstYearReconditioningCost,
              ),
              Row(
                children: [
                  Expanded(
                    child: _TextInput(
                      controller: _usedHoursBeforePurchaseController,
                      label: 'Heures déjà effectuées',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) {
                        _usedRepairIncreaseEditedByUser = false;
                        _syncUsedRepairIncreaseFromMachineState();
                        _syncLifeFromMachineState();
                        _syncMaintenanceFromReference();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TextInput(
                      controller: _usedRepairIncreaseController,
                      label: 'Majoration réparations %',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) {
                        _usedRepairIncreaseEditedByUser = true;
                        _syncMaintenanceFromReference();
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
              _TextInput(
                controller: _reconditioningCostController,
                label: 'Remise en état initiale MAD',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  _syncMaintenanceFromReference();
                  setState(() {});
                },
              ),
              const _FormHelp(
                'Pour une machine d’occasion, AgriPilot augmente le budget de réparations selon l’âge ou les heures déjà effectuées. Le coût de remise en état est intégré dans l’entretien de la première année après l’achat.',
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (value) => setState(() => _active = value),
              title: const Text('Équipement actif'),
              activeThumbColor: AppColors.primary,
            ),
            const SizedBox(height: 10),
            _SheetSectionTitle('Données économiques'),
            Row(
              children: [
                Expanded(
                  child: _TextInput(
                    controller: _purchasePriceController,
                    label: "Prix d'achat MAD",
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) {
                      _syncMaintenanceFromReference();
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TextInput(
                    controller: _maintenanceController,
                    label: 'Entretien annuel MAD',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) {
                      _maintenanceEditedByUser = true;
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
            _FormHelp(
              ref?.repairRatePct == null
                  ? 'Indiquez les dépenses liées aux réparations, pièces, vidanges, huiles et contrôles réguliers. Si vous saisissez 0, le coût peut être sous-estimé.'
                  : 'Entretien annuel proposé : ${_fmt(ref!.repairRatePct!)} % du prix d’achat. Vous pouvez corriger ce montant si votre situation est différente.',
            ),
            const SizedBox(height: 10),
            _SheetSectionTitle('Valeurs proposées pour le calcul'),
            Row(
              children: [
                Expanded(
                  child: _TextInput(
                    controller: _lifeController,
                    label: _isUsedEquipment
                        ? 'Durée prévue ici (ans)'
                        : 'Durée de vie (ans)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) {
                      _lifeEditedByUser = true;
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TextInput(
                    controller: _annualHoursController,
                    label: 'Heures/an',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            _TextInput(
              controller: _residualRateController,
              label: 'Taux valeur résiduelle (0,33 = 33 %)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_isUsedEquipment)
              const _FormHelp(
                'Pour une machine d’occasion, la durée retenue correspond à la durée utile prévue dans votre exploitation. Elle peut être corrigée si votre estimation est différente.',
              ),
            _CalculationBox(
              lines: [
                'Valeur de revente estimée : ${_fmt(_residualValue)} MAD',
                'Amortissement horaire : ${_fmt(_hourlyDepreciation)} MAD/h',
                'Entretien horaire : ${_fmt(_hourlyMaintenance)} MAD/h',
                'Coût horaire retenu hors carburant : ${_fmt(_hourlyCost)} MAD/h',
              ],
            ),
            if (ref?.consumesFuel == true) ...[
              const SizedBox(height: 10),
              _SheetSectionTitle('Données techniques'),
              _DropdownField<String>(
                label: 'Type de carburant',
                value: _fuelType,
                items: const {
                  'diesel': 'Diesel / Gasoil',
                  'essence': 'Essence',
                  'autre': 'Autre',
                },
                onChanged: (value) => setState(() => _fuelType = value),
              ),
              Row(
                children: [
                  Expanded(
                    child: _TextInput(
                      controller: _powerController,
                      label: 'Puissance ch',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TextInput(
                      controller: _consumptionController,
                      label: 'Conso. L/h',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                ],
              ),
              const _FormHelp(
                'Cette valeur permet d’estimer le carburant utilisé lorsque vous ne connaissez pas la quantité exacte consommée dans une opération.',
              ),
            ],
            _TextInput(
              controller: _remarkController,
              label: 'Remarque facultative',
              minLines: 2,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_isSaving ? 'Enregistrement...' : 'Enregistrer'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentInfoCard extends StatelessWidget {
  const _EquipmentInfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 34),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

class _EquipmentPill extends StatelessWidget {
  const _EquipmentPill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: scheme.primary,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _SheetSectionTitle extends StatelessWidget {
  const _SheetSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _TextInput extends StatelessWidget {
  const _TextInput({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.minLines = 1,
    this.maxLines = 1,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AgriTextField(
        controller: controller,
        label: label,
        keyboardType: keyboardType,
        minLines: minLines,
        maxLines: maxLines,
        onChanged: onChanged,
        fillColor: const Color(0xFFF8FAF9),
      ),
    );
  }
}

class _DropdownField<T> extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final Map<T, String> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final orderedItems = mapEntriesWithOtherChoicesLast(items);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<T>(
        initialValue: items.containsKey(value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: const Color(0xFFF8FAF9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.fieldBorder),
          ),
        ),
        items: orderedItems
            .map(
              (entry) => DropdownMenuItem<T>(
                value: entry.key,
                child: Text(
                  entry.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        selectedItemBuilder: (context) => orderedItems
            .map(
              (entry) => Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  entry.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: onChanged,
      ),
    );
  }
}

class _MaterialReferenceField extends StatelessWidget {
  const _MaterialReferenceField({required this.reference, required this.onTap});

  final MaterialReference? reference;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ref = reference;
    final visual = ref == null
        ? const MaterialVisual(
            icon: Icons.precision_manufacturing,
            background: AppColors.primary,
            foreground: AppColors.white,
          )
        : resolveMaterialVisual(referenceName: ref.name, family: ref.family);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Type de matériel',
            filled: true,
            fillColor: const Color(0xFFF8FAF9),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.fieldBorder),
            ),
            suffixIcon: const Icon(Icons.expand_more),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(visual.icon, color: visual.foreground, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ref?.name ?? 'Choisir un matériel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ref == null
                          ? 'Liste organisée par famille'
                          : [
                              ref.family,
                              if (ref.materialType != null) ref.materialType!,
                              if (ref.powerReference != null)
                                ref.powerReference!,
                            ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaterialReferenceSelectorSheet extends StatefulWidget {
  const _MaterialReferenceSelectorSheet({
    required this.references,
    required this.selectedId,
  });

  final List<MaterialReference> references;
  final int? selectedId;

  @override
  State<_MaterialReferenceSelectorSheet> createState() =>
      _MaterialReferenceSelectorSheetState();
}

class _MaterialReferenceSelectorSheetState
    extends State<_MaterialReferenceSelectorSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _family;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _families {
    final families = widget.references
        .map((ref) => ref.family)
        .toSet()
        .toList();
    families.sort(_compareFamilies);
    return families;
  }

  List<MaterialReference> get _filteredReferences {
    final query = _normalize(_query);
    return widget.references.where((ref) {
      final familyMatches = _family == null || ref.family == _family;
      if (!familyMatches) return false;
      if (query.isEmpty) return true;
      return _normalize(
        '${ref.name} ${ref.family} ${ref.materialType ?? ''} ${ref.powerReference ?? ''}',
      ).contains(query);
    }).toList()..sort((a, b) {
      final family = _compareFamilies(a.family, b.family);
      return family != 0 ? family : a.name.compareTo(b.name);
    });
  }

  Map<String, List<MaterialReference>> get _groupedReferences {
    final grouped = <String, List<MaterialReference>>{};
    for (final ref in _filteredReferences) {
      grouped.putIfAbsent(ref.family, () => <MaterialReference>[]).add(ref);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.86;
    final grouped = _groupedReferences;
    final families = grouped.keys.toList()..sort(_compareFamilies);
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: BottomSheetHandle()),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Choisir un matériel',
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Rechercher un tracteur, pulvérisateur, remorque...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFFF8FAF9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.fieldBorder),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Tous'),
                      selected: _family == null,
                      onSelected: (_) => setState(() => _family = null),
                    ),
                  ),
                  for (final family in _families)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(family),
                        selected: _family == family,
                        onSelected: (_) => setState(() => _family = family),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: families.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucun matériel ne correspond à cette recherche.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: families.length,
                      itemBuilder: (context, familyIndex) {
                        final family = families[familyIndex];
                        final refs =
                            grouped[family] ?? const <MaterialReference>[];
                        return _MaterialFamilyGroup(
                          family: family,
                          references: refs,
                          selectedId: widget.selectedId,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialFamilyGroup extends StatelessWidget {
  const _MaterialFamilyGroup({
    required this.family,
    required this.references,
    required this.selectedId,
  });

  final String family;
  final List<MaterialReference> references;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                family,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${references.length}',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final ref in references)
            _MaterialReferenceOption(
              reference: ref,
              selected: ref.id == selectedId,
              borderColor: scheme.outline.withValues(alpha: 0.22),
            ),
        ],
      ),
    );
  }
}

class _MaterialReferenceOption extends StatelessWidget {
  const _MaterialReferenceOption({
    required this.reference,
    required this.selected,
    required this.borderColor,
  });

  final MaterialReference reference;
  final bool selected;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final visual = resolveMaterialVisual(
      referenceName: reference.name,
      family: reference.family,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(reference),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFF8F3) : AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : borderColor,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: visual.background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(visual.icon, color: visual.foreground, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reference.name,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MiniTag(reference.materialType ?? 'Type non précisé'),
                        if (reference.powerReference != null)
                          _MiniTag(reference.powerReference!),
                        if (reference.referenceConsumptionLabel != null)
                          _MiniTag(reference.referenceConsumptionLabel!),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected ? Icons.check_circle : Icons.chevron_right,
                color: selected ? AppColors.primary : AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F7F4),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _FormHelp extends StatelessWidget {
  const _FormHelp(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
      ),
    );
  }
}

class _UsedEquipmentHelp extends StatelessWidget {
  const _UsedEquipmentHelp({
    required this.machineAgeYears,
    required this.baseAnnualMaintenance,
    required this.suggestedIncreasePct,
    required this.firstYearReconditioning,
  });

  final int machineAgeYears;
  final double baseAnnualMaintenance;
  final double suggestedIncreasePct;
  final double firstYearReconditioning;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9D8A6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Calcul spécifique machine d’occasion',
            style: TextStyle(
              color: Color(0xFF7A4E00),
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Âge estimé : $machineAgeYears an(s). Réparations de base : ${_fmt(baseAnnualMaintenance)} MAD/an. Majoration proposée : ${_fmt(suggestedIncreasePct)} %.',
            style: const TextStyle(
              color: Color(0xFF7A4E00),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          if (firstYearReconditioning > 0) ...[
            const SizedBox(height: 4),
            Text(
              'Remise en état intégrée cette année : ${_fmt(firstYearReconditioning)} MAD.',
              style: const TextStyle(
                color: Color(0xFF7A4E00),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalculationBox extends StatelessWidget {
  const _CalculationBox({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF8F3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCFE8DA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _fmt(double value) {
  if (!value.isFinite) return '0';
  final text = value.abs() >= 100
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  if (!text.contains('.')) return text;
  return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

double? _num(String value) {
  final clean = value.trim().replaceAll(',', '.');
  if (clean.isEmpty) return null;
  return double.tryParse(clean);
}

bool _isClose(double a, double b, {double tolerance = 0.05}) {
  return (a - b).abs() <= tolerance;
}

String? _blank(String value) {
  final clean = value.trim();
  return clean.isEmpty ? null : clean;
}

int _compareFamilies(String a, String b) {
  final orderA = _familyOrder(a);
  final orderB = _familyOrder(b);
  return orderA == orderB ? a.compareTo(b) : orderA.compareTo(orderB);
}

int _familyOrder(String family) {
  final clean = _normalize(family);
  const preferred = [
    'traction',
    'travail du sol',
    'semis',
    'fertilisation amendements',
    'protection des cultures',
    'recolte',
    'fenaison',
    'manutention logistique',
    'divers',
  ];
  for (var index = 0; index < preferred.length; index++) {
    if (clean.contains(preferred[index])) return index;
  }
  return preferred.length;
}

String _normalize(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[àáâãäå]'), 'a')
      .replaceAll(RegExp(r'[ç]'), 'c')
      .replaceAll(RegExp(r'[èéêë]'), 'e')
      .replaceAll(RegExp(r'[ìíîï]'), 'i')
      .replaceAll(RegExp(r'[ñ]'), 'n')
      .replaceAll(RegExp(r'[òóôõö]'), 'o')
      .replaceAll(RegExp(r'[ùúûü]'), 'u')
      .replaceAll(RegExp(r'[ýÿ]'), 'y')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
}
