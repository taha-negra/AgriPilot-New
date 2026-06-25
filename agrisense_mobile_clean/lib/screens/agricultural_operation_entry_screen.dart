import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/equipement_api.dart';
import '../services/intrants_stock_api.dart';
import '../services/operation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/profile_icon_button.dart';
import '../widgets/smart_selection_sheet.dart';

enum AgriculturalOperationsHistoryMode { calendar, list }

const List<String> _harvestUnitOptions = ['kg', 'tonne', 'caisse', 'sac'];
const List<String> _harvestModeOptions = ['Manuelle', 'Mecanisee', 'Mixte'];

class AgriculturalOperationEntryScreen extends StatelessWidget {
  const AgriculturalOperationEntryScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.categoryTitle,
    required this.categoryKey,
    required this.categoryIcon,
    required this.categoryColor,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final String categoryTitle;
  final String categoryKey;
  final IconData categoryIcon;
  final Color categoryColor;

  @override
  Widget build(BuildContext context) {
    return _OperationFormScreen(
      title: 'Nouvelle operation',
      user: user,
      exploitation: exploitation,
      initialCategory: categoryKey,
      initialDetailedType: categoryTitle,
      headerIcon: categoryIcon,
      headerColor: categoryColor,
    );
  }
}

class PlannedOperationRealizationScreen extends StatelessWidget {
  const PlannedOperationRealizationScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.executionContext,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final Map<String, dynamic> executionContext;

  @override
  Widget build(BuildContext context) {
    final category = _firstText(executionContext, const [
      'categorie_operation_reelle',
      'categorie_operation',
      'categorie',
    ], fallback: 'Autre');
    final name = _firstText(executionContext, const [
      'type_operation_planifiee',
      'nom_operation',
      'type_detaille',
      'operation',
      'libelle',
      'operation_planifiee.nom_operation',
    ], fallback: category);
    final plannedId = _firstInt(executionContext, const [
      'id_operation_planifiee',
      'operation_planifiee.id_operation_planifiee',
      'operation.id_operation_planifiee',
    ]);
    final parcelId = _firstInt(executionContext, const [
      'id_parcelle',
      'parcelle.id_parcelle',
      'operation_planifiee.id_parcelle',
      'operation.id_parcelle',
    ]);
    return _OperationFormScreen(
      title: 'Realiser une operation planifiee',
      user: user,
      exploitation: exploitation,
      initialCategory: category,
      initialDetailedType: name,
      plannedOperationId: plannedId,
      lockedParcelId: parcelId,
      executionContext: executionContext,
      headerIcon: Icons.task_alt_outlined,
      headerColor: AppColors.primary,
    );
  }
}

class SavedOperationEditScreen extends StatelessWidget {
  const SavedOperationEditScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.operation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final Map<String, dynamic> operation;

  @override
  Widget build(BuildContext context) {
    return _OperationFormScreen(
      title: 'Modifier la realisation',
      user: user,
      exploitation: exploitation,
      operationToEdit: operation,
      initialCategory: _text(
        operation['categorie_operation'],
        fallback: 'Autre',
      ),
      initialDetailedType: _text(
        operation['type_detaille'] ?? operation['type_operation'],
        fallback: 'Operation',
      ),
      lockedParcelId: _int(operation['id_parcelle']),
      headerIcon: Icons.edit_note_outlined,
      headerColor: AppColors.info,
    );
  }
}

class AgriculturalOperationsHistoryScreen extends StatefulWidget {
  const AgriculturalOperationsHistoryScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.mode,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final AgriculturalOperationsHistoryMode mode;

  @override
  State<AgriculturalOperationsHistoryScreen> createState() =>
      _AgriculturalOperationsHistoryScreenState();
}

class _AgriculturalOperationsHistoryScreenState
    extends State<AgriculturalOperationsHistoryScreen> {
  final _api = OperationApi();
  final _parcelApi = ParcelleApi();
  var _loading = true;
  String? _error;
  List<Map<String, dynamic>> _operations = const [];
  List<_ParcelOption> _parcels = const [];
  int? _selectedParcelId;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.mode == AgriculturalOperationsHistoryMode.calendar
            ? _api.findRealizedByExploitation(widget.exploitation.id)
            : _api.findRealizedHistoryByExploitation(widget.exploitation.id),
        _parcelApi.findByExploitation(widget.exploitation.id),
      ]);
      if (!mounted) return;
      final loadedOperations = results[0];
      var nextVisibleMonth = _visibleMonth;
      if (widget.mode == AgriculturalOperationsHistoryMode.calendar &&
          loadedOperations.isNotEmpty &&
          !_hasOperationInMonth(loadedOperations, _visibleMonth)) {
        final firstDate = _dateFrom(loadedOperations.first['date_operation']);
        if (firstDate != null) {
          nextVisibleMonth = DateTime(firstDate.year, firstDate.month);
        }
      }
      setState(() {
        _operations = loadedOperations;
        _parcels = results[1]
            .map(_ParcelOption.fromJson)
            .where((item) => item.id > 0)
            .toList();
        _visibleMonth = nextVisibleMonth;
        _loading = false;
      });
    } on OperationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des operations impossible.';
        _loading = false;
      });
    }
  }

  bool _hasOperationInMonth(
    List<Map<String, dynamic>> operations,
    DateTime month,
  ) {
    return operations.any((operation) {
      final date = _dateFrom(operation['date_operation']);
      return date != null &&
          date.year == month.year &&
          date.month == month.month;
    });
  }

  List<Map<String, dynamic>> get _filteredOperations {
    if (_selectedParcelId == null) return _operations;
    return _operations
        .where((op) => _int(op['id_parcelle']) == _selectedParcelId)
        .toList();
  }

  Future<void> _editOperation(Map<String, dynamic> operation) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SavedOperationEditScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          operation: operation,
        ),
      ),
    );
    if (changed == true) {
      await _load();
    }
  }

  Future<void> _deleteOperation(Map<String, dynamic> operation) async {
    final id = _int(operation['id_operation']);
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette realisation ?'),
        content: const Text(
          'Cette operation sera retiree de l historique et du calendrier reel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.deleteOperation(id);
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Operation supprimee.',
        type: AgriSnackType.success,
      );
      await _load();
    } on OperationApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCalendar =
        widget.mode == AgriculturalOperationsHistoryMode.calendar;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isCalendar ? 'Calendrier des realisations' : 'Historique'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.text,
        elevation: 0,
        actions: [ProfileIconButton(user: widget.user)],
      ),
      body: SafeArea(
        child: _loading
            ? const _LoadingView()
            : _error != null
            ? _ErrorView(message: _error!, onRetry: _load)
            : Column(
                children: [
                  _ParcelFilterBar(
                    parcels: _parcels,
                    selectedParcelId: _selectedParcelId,
                    onChanged: (value) {
                      setState(() => _selectedParcelId = value);
                    },
                  ),
                  Expanded(
                    child: isCalendar
                        ? _CalendarView(
                            month: _visibleMonth,
                            operations: _filteredOperations,
                            onPrevious: () {
                              setState(() {
                                _visibleMonth = DateTime(
                                  _visibleMonth.year,
                                  _visibleMonth.month - 1,
                                );
                              });
                            },
                            onNext: () {
                              setState(() {
                                _visibleMonth = DateTime(
                                  _visibleMonth.year,
                                  _visibleMonth.month + 1,
                                );
                              });
                            },
                            onEdit: _editOperation,
                            onDelete: _deleteOperation,
                          )
                        : _HistoryListView(
                            operations: _filteredOperations,
                            onEdit: _editOperation,
                            onDelete: _deleteOperation,
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _OperationFormScreen extends StatefulWidget {
  const _OperationFormScreen({
    required this.title,
    required this.user,
    required this.exploitation,
    required this.initialCategory,
    required this.initialDetailedType,
    required this.headerIcon,
    required this.headerColor,
    this.plannedOperationId,
    this.lockedParcelId,
    this.executionContext,
    this.operationToEdit,
  });

  final String title;
  final AppUser user;
  final CreatedExploitation exploitation;
  final String initialCategory;
  final String initialDetailedType;
  final IconData headerIcon;
  final Color headerColor;
  final int? plannedOperationId;
  final int? lockedParcelId;
  final Map<String, dynamic>? executionContext;
  final Map<String, dynamic>? operationToEdit;

  bool get isEdit => operationToEdit != null;
  bool get isFromPlanning => plannedOperationId != null;

  @override
  State<_OperationFormScreen> createState() => _OperationFormScreenState();
}

class _OperationFormScreenState extends State<_OperationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _api = OperationApi();
  final _parcelApi = ParcelleApi();
  final _stockApi = IntrantsStockApi();
  final _equipmentApi = EquipementApi();
  final _dateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _typeController = TextEditingController();
  final _durationController = TextEditingController();
  final _surfaceController = TextEditingController();
  final _remarksController = TextEditingController();
  final _harvestQuantityController = TextEditingController();
  final _harvestUnitController = TextEditingController(text: 'kg');
  final _harvestModeController = TextEditingController(text: 'Manuelle');
  final _harvestCustomUnitController = TextEditingController();

  var _loading = true;
  var _saving = false;
  var _multiDay = false;
  var _harvestUnitOption = 'kg';
  DateTime _operationDate = DateTime.now();
  DateTime? _endDate;
  List<_ParcelOption> _parcels = const [];
  List<IntrantStockItem> _stockItems = const [];
  List<EquipmentItem> _equipmentItems = const [];
  List<MaterialReference> _materialReferences = const [];
  List<_LaborCostLine> _laborLines = const [];
  List<_IntrantCostLine> _intrantLines = const [];
  List<_EquipmentCostLine> _equipmentLines = const [];
  int? _selectedParcelId;
  String _category = 'Autre';

  @override
  void initState() {
    super.initState();
    _category = _normalizeCategory(widget.initialCategory);
    _operationDate =
        _dateFrom(widget.operationToEdit?['date_operation']) ?? DateTime.now();
    _dateController.text = _formatDate(_operationDate);
    _typeController.text = _cleanType(widget.initialDetailedType, _category);
    _durationController.text =
        _numberText(widget.operationToEdit?['duree_heures']) ?? '';
    _surfaceController.text =
        _numberText(widget.operationToEdit?['surface_concernee']) ?? '';
    _remarksController.text = _text(
      widget.operationToEdit?['remarques'],
      fallback: '',
    );
    _multiDay = _bool(widget.operationToEdit?['multi_jours']);
    _endDate = _dateFrom(widget.operationToEdit?['date_fin_reelle']);
    if (_endDate == null && _multiDay) {
      final days = _int(widget.operationToEdit?['nombre_jours']);
      if (days != null && days > 0) {
        _endDate = _operationDate.add(Duration(days: days - 1));
      }
    }
    _endDateController.text = _endDate == null ? '' : _formatDate(_endDate!);
    _selectedParcelId =
        widget.lockedParcelId ?? _int(widget.operationToEdit?['id_parcelle']);
    _hydrateHarvestDetails();
    _hydrateResourceLines();
    _loadParcels();
  }

  @override
  void dispose() {
    _dateController.dispose();
    _endDateController.dispose();
    _typeController.dispose();
    _durationController.dispose();
    _surfaceController.dispose();
    _remarksController.dispose();
    _harvestQuantityController.dispose();
    _harvestUnitController.dispose();
    _harvestModeController.dispose();
    _harvestCustomUnitController.dispose();
    super.dispose();
  }

  void _hydrateHarvestDetails() {
    final raw = widget.operationToEdit?['details_techniques'];
    final details = raw is Map ? Map<String, dynamic>.from(raw) : const {};
    _harvestQuantityController.text =
        _numberText(details['quantite_recoltee']) ?? '';
    final unit = _text(details['unite_recolte'], fallback: 'kg');
    if (_harvestUnitOptions.contains(unit)) {
      _harvestUnitOption = unit;
      _harvestUnitController.text = unit;
      _harvestCustomUnitController.clear();
    } else {
      _harvestUnitOption = 'autre';
      _harvestUnitController.text = unit;
      _harvestCustomUnitController.text = unit;
    }
    _harvestModeController.text = _text(
      details['mode_recolte'],
      fallback: 'Manuelle',
    );
  }

  String get _selectedHarvestUnit {
    if (_harvestUnitOption == 'autre') {
      return _harvestCustomUnitController.text.trim();
    }
    return _harvestUnitOption;
  }

  void _hydrateResourceLines() {
    final op = widget.operationToEdit;
    if (op == null) return;
    final laborRows = op['main_oeuvre_lignes'];
    final intrantRows = op['intrants'];
    final equipmentRows = op['equipements_lignes'];
    if (laborRows is List) {
      _laborLines = laborRows
          .whereType<Map>()
          .map(
            (item) => _LaborCostLine.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.hours > 0 || item.totalPaid > 0)
          .toList();
    }
    if (intrantRows is List) {
      _intrantLines = intrantRows
          .whereType<Map>()
          .map(
            (item) =>
                _IntrantCostLine.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.quantity > 0)
          .toList();
    }
    if (equipmentRows is List) {
      _equipmentLines = equipmentRows
          .whereType<Map>()
          .map(
            (item) =>
                _EquipmentCostLine.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.hours > 0)
          .toList();
    }
  }

  Future<void> _loadParcels() async {
    try {
      final results = await Future.wait([
        _parcelApi.findByExploitation(widget.exploitation.id),
        _stockApi.findByExploitation(widget.exploitation.id),
        _equipmentApi.findByExploitation(widget.exploitation.id),
        _equipmentApi.findReferences(),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final parcels = rows
          .map(_ParcelOption.fromJson)
          .where((item) => item.id > 0)
          .toList();
      if (_selectedParcelId != null &&
          !parcels.any((item) => item.id == _selectedParcelId)) {
        parcels.insert(
          0,
          _ParcelOption(
            id: _selectedParcelId!,
            name: _firstText(
              widget.executionContext ?? widget.operationToEdit ?? const {},
              const ['parcelle.nom_parcelle', 'nom_parcelle'],
              fallback: 'Parcelle liee',
            ),
            area: double.tryParse(_surfaceController.text),
            culture: _firstText(
              widget.executionContext ?? widget.operationToEdit ?? const {},
              const ['culture', 'culture_snapshot', 'parcelle.culture'],
              fallback: null,
            ),
            variety: _firstText(
              widget.executionContext ?? widget.operationToEdit ?? const {},
              const ['variete', 'variete_snapshot', 'parcelle.variete'],
              fallback: null,
            ),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _parcels = parcels;
        _stockItems = (results[1] as List<IntrantStockItem>);
        _equipmentItems = (results[2] as List<EquipmentItem>);
        _materialReferences = (results[3] as List<MaterialReference>);
        _selectedParcelId ??= parcels.isNotEmpty ? parcels.first.id : null;
        final selected = _selectedParcel;
        if (_surfaceController.text.trim().isEmpty && selected?.area != null) {
          _surfaceController.text = _formatNumber(selected!.area!);
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      AgriSnackBar.show(
        context,
        'Chargement des parcelles impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  _ParcelOption? get _selectedParcel {
    for (final parcel in _parcels) {
      if (parcel.id == _selectedParcelId) return parcel;
    }
    return null;
  }

  Future<void> _openParcelSelector(FormFieldState<int> field) async {
    final selected = await showSmartSelectionSheet<int>(
      context,
      title: 'Choisir une parcelle',
      selectedValue: _selectedParcelId,
      searchHint: 'Rechercher par parcelle, culture ou variete',
      emptyMessage: 'Aucune parcelle ne correspond a cette recherche.',
      options: _parcels.map((parcel) {
        final hasCrop = (parcel.culture ?? '').trim().isNotEmpty;
        final areaText = parcel.area == null
            ? 'Surface non renseignee'
            : '${_formatNumber(parcel.area!)} ha';
        return SmartSelectionOption<int>(
          value: parcel.id,
          title: parcel.name,
          subtitle: [parcel.culture, parcel.variety]
              .whereType<String>()
              .where((item) => item.trim().isNotEmpty)
              .join(' - '),
          meta: areaText,
          icon: Icons.landscape_outlined,
          recommended: hasCrop,
          disabled: false,
          warning: hasCrop
              ? null
              : 'Culture non renseignee sur cette parcelle.',
          searchText: parcel.label,
        );
      }).toList(),
    );
    if (selected == null) return;
    setState(() {
      _selectedParcelId = selected;
      field.didChange(selected);
      final current = _selectedParcel;
      if (current?.area != null) {
        _surfaceController.text = _formatNumber(current!.area!);
      }
    });
  }

  bool get _isHarvest => _normalizeCategory(_category) == 'Recolte';

  String? _surfaceValidator(String? value) {
    final positive = _positive(value);
    if (positive != null) return positive;
    final selectedArea = _selectedParcel?.area;
    final surface = double.tryParse((value ?? '').trim());
    if (selectedArea != null &&
        selectedArea > 0 &&
        surface != null &&
        surface > selectedArea + 0.0001) {
      return 'La surface ne peut pas depasser ${_formatNumber(selectedArea)} ha';
    }
    return null;
  }

  String? _endDateValidator(String? value) {
    if (!_multiDay) return null;
    if (_endDate == null) return 'Date de fin obligatoire';
    if (_endDate!.isBefore(_operationDate)) {
      return 'La date de fin doit etre apres la date de debut';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _operationDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      _operationDate = picked;
      _dateController.text = _formatDate(picked);
      if (_endDate != null && _endDate!.isBefore(picked)) {
        _endDate = picked;
        _endDateController.text = _formatDate(picked);
      }
    });
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _operationDate,
      firstDate: _operationDate,
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      _endDate = picked;
      _endDateController.text = _formatDate(picked);
    });
  }

  int? get _effectiveNumberOfDays {
    if (!_multiDay || _endDate == null) return null;
    final days = _endDate!.difference(_operationDate).inDays + 1;
    return days > 0 ? days : null;
  }

  Future<void> _addLaborLine() async {
    final line = await showModalBottomSheet<_LaborCostLine>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _LaborCostSheet(),
    );
    if (line == null) return;
    setState(() => _laborLines = [..._laborLines, line]);
  }

  Future<void> _addIntrantLine() async {
    if (_stockItems.isEmpty) {
      AgriSnackBar.show(
        context,
        'Aucun article disponible en stock.',
        type: AgriSnackType.warning,
      );
      return;
    }
    final line = await showModalBottomSheet<_IntrantCostLine>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _IntrantCostSheet(items: _stockItems, operationCategory: _category),
    );
    if (line == null) return;
    setState(() => _intrantLines = [..._intrantLines, line]);
  }

  Future<void> _addEquipmentLine() async {
    if (_equipmentItems.isEmpty && _materialReferences.isEmpty) {
      AgriSnackBar.show(
        context,
        'Aucun equipement ou materiel disponible.',
        type: AgriSnackType.warning,
      );
      return;
    }
    final line = await showModalBottomSheet<_EquipmentCostLine>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EquipmentCostSheet(
        items: _equipmentItems,
        references: _materialReferences,
        fuelItems: _stockItems
            .where((item) => item.category == StockCategory.fuel)
            .toList(),
        operationCategory: _category,
      ),
    );
    if (line == null) return;
    setState(() => _equipmentLines = [..._equipmentLines, line]);
  }

  void _removeLaborLine(int index) {
    setState(() {
      _laborLines = [
        ..._laborLines.take(index),
        ..._laborLines.skip(index + 1),
      ];
    });
  }

  void _removeIntrantLine(int index) {
    setState(() {
      _intrantLines = [
        ..._intrantLines.take(index),
        ..._intrantLines.skip(index + 1),
      ];
    });
  }

  void _removeEquipmentLine(int index) {
    setState(() {
      _equipmentLines = [
        ..._equipmentLines.take(index),
        ..._equipmentLines.skip(index + 1),
      ];
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final parcelId = _selectedParcelId;
    if (parcelId == null) {
      AgriSnackBar.show(
        context,
        'Selectionnez une parcelle.',
        type: AgriSnackType.warning,
      );
      return;
    }
    final selectedParcel = _selectedParcel;
    if (selectedParcel?.isCampaignClosed == true) {
      final confirmed = await _confirmClosedCampaignOperationChange();
      if (!confirmed || !mounted) return;
    }

    final details = <String, dynamic>{'libelle': _typeController.text.trim()};
    if (_isHarvest) {
      details.addAll({
        'quantite_recoltee': double.tryParse(
          _harvestQuantityController.text.trim(),
        ),
        'unite_recolte': _selectedHarvestUnit,
        'mode_recolte': _harvestModeController.text.trim(),
      });
    }

    setState(() => _saving = true);
    try {
      final common = (
        parcelId: parcelId,
        category: _category,
        detailedType: _typeController.text.trim().isEmpty
            ? _category
            : _typeController.text.trim(),
        operationDate: _operationDate,
        endDate: _multiDay ? _endDate : null,
        durationHours: double.parse(_durationController.text.trim()),
        multiDay: _multiDay,
        numberOfDays: _effectiveNumberOfDays,
        affectedArea: double.parse(_surfaceController.text.trim()),
        remarks: _remarksController.text.trim(),
        technicalDetails: details,
      );

      if (widget.isEdit) {
        await _api.updateRealizedOperation(
          operationId: _int(widget.operationToEdit?['id_operation'])!,
          parcelId: common.parcelId,
          category: common.category,
          detailedType: common.detailedType,
          operationDate: common.operationDate,
          endDate: common.endDate,
          durationHours: common.durationHours,
          multiDay: common.multiDay,
          numberOfDays: common.numberOfDays,
          affectedArea: common.affectedArea,
          remarks: common.remarks,
          technicalDetails: common.technicalDetails,
          laborLines: _laborLines.map((item) => item.toPayload()).toList(),
          intrantLines: _intrantLines.map((item) => item.toPayload()).toList(),
          equipmentLines: _equipmentLines
              .map((item) => item.toPayload())
              .toList(),
          origin: _text(
            widget.operationToEdit?['origine_operation'],
            fallback: 'realisation',
          ),
          plannedOperationId: _int(
            widget.operationToEdit?['id_operation_planifiee'],
          ),
        );
      } else {
        final created = await _api.createRealizedOperation(
          parcelId: common.parcelId,
          category: common.category,
          detailedType: common.detailedType,
          operationDate: common.operationDate,
          endDate: common.endDate,
          durationHours: common.durationHours,
          multiDay: common.multiDay,
          numberOfDays: common.numberOfDays,
          affectedArea: common.affectedArea,
          remarks: common.remarks,
          technicalDetails: common.technicalDetails,
          laborLines: _laborLines.map((item) => item.toPayload()).toList(),
          intrantLines: _intrantLines.map((item) => item.toPayload()).toList(),
          equipmentLines: _equipmentLines
              .map((item) => item.toPayload())
              .toList(),
          plannedOperationId: widget.plannedOperationId,
        );
        await _verifyCreatedOperationIsReadable(created);
      }
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        widget.isEdit ? 'Realisation modifiee.' : 'Operation enregistree.',
        type: AgriSnackType.success,
      );
      Navigator.of(context).pop(true);
    } on OperationApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AgriSnackBar.show(
        context,
        'Enregistrement impossible. Verifiez les champs.',
        type: AgriSnackType.error,
      );
    }
  }

  Future<bool> _confirmClosedCampaignOperationChange() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Campagne cloturee'),
        content: const Text(
          'Cette campagne est cloturee. Toute modification peut changer les resultats finaux de marge, couts et main-d oeuvre permanente. Voulez-vous continuer ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Modifier quand meme'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _verifyCreatedOperationIsReadable(
    Map<String, dynamic> response,
  ) async {
    final operationPayload = response['operation'];
    final createdId =
        _int(response['id_operation']) ??
        (operationPayload is Map
            ? _int(operationPayload['id_operation'])
            : null);
    if (createdId == null || createdId <= 0) {
      throw OperationApiException(
        "L'operation a ete envoyee, mais le serveur n'a pas retourne son identifiant.",
        200,
      );
    }
    await _api.findOne(createdId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.text,
        elevation: 0,
        actions: [ProfileIconButton(user: widget.user)],
      ),
      body: SafeArea(
        child: _loading
            ? const _LoadingView()
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 110),
                  children: [
                    _FormHeader(
                      icon: widget.headerIcon,
                      color: widget.headerColor,
                      title: _typeController.text.trim().isEmpty
                          ? _category
                          : _typeController.text.trim(),
                      subtitle: widget.isFromPlanning
                          ? 'Issue du calendrier de planification'
                          : 'Saisie directe dans les operations realisees',
                    ),
                    const SizedBox(height: 14),
                    if (widget.executionContext != null) ...[
                      _InfoCard(
                        title: 'Contexte de planification',
                        lines: [
                          _InfoLine(
                            'Operation prevue',
                            _firstText(
                              widget.executionContext!,
                              const [
                                'nom_operation',
                                'operation.nom_operation',
                              ],
                              fallback: _typeController.text,
                            ),
                          ),
                          _InfoLine(
                            'Date planifiee',
                            _firstText(widget.executionContext!, const [
                              'date_planifiee',
                              'date_planifiee_utilisateur',
                              'operation.date_planifiee_utilisateur',
                            ], fallback: 'Non precisee'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_selectedParcel != null) ...[
                      _InfoCard(
                        title: 'Parcelle et culture',
                        lines: [
                          _InfoLine('Parcelle', _selectedParcel!.name),
                          _InfoLine(
                            'Culture',
                            _selectedParcel!.culture ?? 'Non renseignee',
                          ),
                          _InfoLine(
                            'Variete',
                            _selectedParcel!.variety ?? 'Non renseignee',
                          ),
                          _InfoLine(
                            'Surface totale',
                            _selectedParcel!.area == null
                                ? 'Non renseignee'
                                : '${_formatNumber(_selectedParcel!.area!)} ha',
                          ),
                          _InfoLine(
                            'Campagne',
                            _selectedParcel!.isCampaignClosed
                                ? 'Cloturee'
                                : 'En cours',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    _SectionCard(
                      title: 'Informations generales',
                      child: Column(
                        children: [
                          FormField<int>(
                            initialValue: _selectedParcelId,
                            validator: (value) => _selectedParcelId == null
                                ? 'Parcelle obligatoire'
                                : null,
                            builder: (field) {
                              final parcel = _selectedParcel;
                              return SmartSelectionField(
                                label: 'Parcelle',
                                value: parcel?.label ?? 'Choisir une parcelle',
                                subtitle: parcel?.area == null
                                    ? null
                                    : 'Surface : ${_formatNumber(parcel!.area!)} ha',
                                enabled: widget.lockedParcelId == null,
                                errorText: field.errorText,
                                onTap: () => _openParcelSelector(field),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _typeController,
                            readOnly: widget.isFromPlanning,
                            decoration: _decoration('Type / nom operation'),
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _dateController,
                            readOnly: true,
                            decoration: _decoration('Date reelle').copyWith(
                              suffixIcon: const Icon(Icons.calendar_today),
                            ),
                            onTap: _pickDate,
                            validator: _required,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _durationController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: _decoration(
                                    'Duree totale (heures)',
                                  ),
                                  validator: _positive,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _surfaceController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: _decoration('Surface (ha)'),
                                  validator: _surfaceValidator,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Operation sur plusieurs jours'),
                            value: _multiDay,
                            onChanged: (value) => setState(() {
                              _multiDay = value;
                              if (value && _endDate == null) {
                                _endDate = _operationDate;
                                _endDateController.text = _formatDate(
                                  _operationDate,
                                );
                              }
                              if (!value) {
                                _endDate = null;
                                _endDateController.clear();
                              }
                            }),
                          ),
                          if (_multiDay)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextFormField(
                                  controller: _endDateController,
                                  readOnly: true,
                                  decoration: _decoration('Date de fin reelle')
                                      .copyWith(
                                        suffixIcon: const Icon(
                                          Icons.calendar_today,
                                        ),
                                      ),
                                  onTap: _pickEndDate,
                                  validator: _endDateValidator,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (_isHarvest) ...[
                      const SizedBox(height: 14),
                      _SectionCard(
                        title: 'Recolte',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _harvestQuantityController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: _decoration('Quantite recoltee'),
                              validator: _positive,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _harvestUnitOption,
                              isExpanded: true,
                              decoration: _decoration('Unite de recolte'),
                              items: const [
                                DropdownMenuItem(
                                  value: 'kg',
                                  child: Text('kg'),
                                ),
                                DropdownMenuItem(
                                  value: 'tonne',
                                  child: Text('tonne'),
                                ),
                                DropdownMenuItem(
                                  value: 'caisse',
                                  child: Text('caisse'),
                                ),
                                DropdownMenuItem(
                                  value: 'sac',
                                  child: Text('sac'),
                                ),
                                DropdownMenuItem(
                                  value: 'autre',
                                  child: Text('Autre unite'),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _harvestUnitOption = value ?? 'kg';
                                  if (_harvestUnitOption != 'autre') {
                                    _harvestUnitController.text =
                                        _harvestUnitOption;
                                    _harvestCustomUnitController.clear();
                                  } else {
                                    _harvestUnitController.text =
                                        _harvestCustomUnitController.text;
                                  }
                                });
                              },
                            ),
                            if (_harvestUnitOption == 'autre') ...[
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _harvestCustomUnitController,
                                decoration: _decoration('Precisez l unite'),
                                validator: _required,
                                onChanged: (value) {
                                  _harvestUnitController.text = value.trim();
                                },
                              ),
                            ],
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue:
                                  _harvestModeOptions.contains(
                                    _harvestModeController.text,
                                  )
                                  ? _harvestModeController.text
                                  : 'Manuelle',
                              isExpanded: true,
                              decoration: _decoration('Mode de recolte'),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Manuelle',
                                  child: Text('Manuelle'),
                                ),
                                DropdownMenuItem(
                                  value: 'Mecanisee',
                                  child: Text('Mecanisee'),
                                ),
                                DropdownMenuItem(
                                  value: 'Mixte',
                                  child: Text('Mixte'),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _harvestModeController.text =
                                      value ?? 'Manuelle';
                                });
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'La quantite recoltee enregistrera automatiquement un lot dans le stock de production.',
                              style: TextStyle(
                                color: AppColors.primaryDark.withValues(
                                  alpha: 0.78,
                                ),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Ressources et coÃ»ts',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ResourceGroup(
                            title: "Main-d'Å“uvre occasionnelle",
                            actionLabel: 'Ajouter',
                            onAdd: _addLaborLine,
                            children: _laborLines
                                .asMap()
                                .entries
                                .map(
                                  (entry) => _ResourceLineTile(
                                    title: 'Main-dâ€™Å“uvre occasionnelle',
                                    subtitle:
                                        '${_formatNumber(entry.value.hours)} h - ${_formatNumber(entry.value.totalPaid)} MAD',
                                    trailing:
                                        '${_formatNumber(entry.value.averageHourlyCost)} MAD/h',
                                    onDelete: () => _removeLaborLine(entry.key),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          _ResourceGroup(
                            title: 'Intrants consommes depuis le stock',
                            actionLabel: 'Ajouter',
                            onAdd: _addIntrantLine,
                            children: _intrantLines
                                .asMap()
                                .entries
                                .map(
                                  (entry) => _ResourceLineTile(
                                    title: entry.value.name,
                                    subtitle:
                                        '${_formatNumber(entry.value.quantity)} ${entry.value.unit} - stock',
                                    trailing:
                                        '${_formatNumber(entry.value.estimatedCost)} MAD',
                                    onDelete: () =>
                                        _removeIntrantLine(entry.key),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          _ResourceGroup(
                            title: 'Equipements utilises',
                            actionLabel: 'Ajouter',
                            onAdd: _addEquipmentLine,
                            children: _equipmentLines.asMap().entries.map((
                              entry,
                            ) {
                              final line = entry.value;
                              String subtitle;
                              if (line.typeUsage == 'permanent') {
                                subtitle =
                                    '${_formatNumber(line.hours)} h @ ${_formatNumber(line.hourlyCost)} MAD/h'
                                    '${line.fuelQuantity > 0 ? ' â€” carburant ${_formatNumber(line.fuelQuantity)} L' : ''}';
                              } else {
                                subtitle =
                                    '${line.billingMode == 'forfait'
                                        ? 'Forfait'
                                        : line.billingMode == 'jour'
                                        ? 'Par jour'
                                        : line.billingMode == 'hectare'
                                        ? 'Par hectare'
                                        : 'Par heure'}'
                                    '${line.fuelQuantity > 0 ? ' â€” carburant ${_formatNumber(line.fuelQuantity)} L' : ''}'
                                    '${line.operatorCostValue > 0 ? ' â€” opÃ©rateur ${_formatNumber(line.operatorCostValue)} MAD' : ''}';
                              }
                              return _ResourceLineTile(
                                title: line.name,
                                subtitle: subtitle,
                                trailing:
                                    '${_formatNumber(line.totalCost)} MAD',
                                onDelete: () => _removeEquipmentLine(entry.key),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          _CostSummary(
                            labor:
                                _laborLines.fold<double>(
                                  0,
                                  (sum, item) => sum + item.totalPaid,
                                ) +
                                _equipmentLines.fold<double>(
                                  0,
                                  (sum, item) => sum + item.operatorCostValue,
                                ),
                            intrants: _intrantLines.fold<double>(
                              0,
                              (sum, item) => sum + item.estimatedCost,
                            ),
                            equipment: _equipmentLines.fold<double>(
                              0,
                              (sum, item) => sum + item.equipmentCost,
                            ),
                            fuel: _equipmentLines.fold<double>(
                              0,
                              (sum, item) => sum + item.fuelCost,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Remarque',
                      child: TextFormField(
                        controller: _remarksController,
                        minLines: 3,
                        maxLines: 5,
                        decoration: _decoration('Note facultative'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              widget.isEdit ? 'Enregistrer les changements' : 'Enregistrer',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResourceGroup extends StatelessWidget {
  const _ResourceGroup({
    required this.title,
    required this.actionLabel,
    required this.onAdd,
    required this.children,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAdd;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: Text(actionLabel),
            ),
          ],
        ),
        if (children.isEmpty)
          const Text(
            'Aucune ligne ajoutee.',
            style: TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          ...children,
      ],
    );
  }
}

class _ResourceLineTile extends StatelessWidget {
  const _ResourceLineTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onDelete,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            trailing,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.close, size: 18),
            color: AppColors.error,
          ),
        ],
      ),
    );
  }
}

class _CostSummary extends StatelessWidget {
  const _CostSummary({
    required this.labor,
    required this.intrants,
    required this.equipment,
    required this.fuel,
  });

  final double labor;
  final double intrants;
  final double equipment;
  final double fuel;

  @override
  Widget build(BuildContext context) {
    final total = labor + intrants + equipment + fuel;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _SummaryRow(label: "Main-d'Å“uvre occasionnelle", value: labor),
          _SummaryRow(label: 'Intrants', value: intrants),
          _SummaryRow(label: 'Equipements et materiels', value: equipment),
          _SummaryRow(label: 'Carburant', value: fuel),
          const Divider(),
          _SummaryRow(label: 'Total indicatif', value: total, strong: true),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final double value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.text,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${_formatNumber(value)} MAD',
            style: TextStyle(
              color: AppColors.primaryDark,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _LaborCostSheet extends StatefulWidget {
  const _LaborCostSheet();

  @override
  State<_LaborCostSheet> createState() => _LaborCostSheetState();
}

class _LaborCostSheetState extends State<_LaborCostSheet> {
  final _hours = TextEditingController();
  final _amount = TextEditingController();
  final _people = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _hours.dispose();
    _amount.dispose();
    _people.dispose();
    _note.dispose();
    super.dispose();
  }

  double? _decimalValue(TextEditingController controller) {
    final raw = controller.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  int? _peopleValue() {
    final raw = _people.text.trim();
    if (raw.isEmpty) return null;
    final value = int.tryParse(raw);
    if (value == null || value <= 0) return null;
    return value;
  }

  void _submit() {
    final hours = _decimalValue(_hours) ?? 0;
    final amount = _decimalValue(_amount);
    final people = _peopleValue();
    final hasInvalidPeople = _people.text.trim().isNotEmpty && people == null;
    if (hours <= 0 || amount == null || amount < 0 || hasInvalidPeople) {
      return;
    }
    Navigator.pop(
      context,
      _LaborCostLine(
        hours: hours,
        totalPaid: amount,
        people: people,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hoursInput = _decimalValue(_hours);
    final amountInput = _decimalValue(_amount);
    final hours = hoursInput ?? 0;
    final amount = amountInput ?? 0;
    final people = _peopleValue();
    final hasInvalidPeople = _people.text.trim().isNotEmpty && people == null;
    final canSubmit =
        hoursInput != null &&
        hoursInput > 0 &&
        amountInput != null &&
        amountInput >= 0 &&
        !hasInvalidPeople;
    final hourlyCost = hours > 0 ? amount / hours : 0.0;
    final costPerPerson = people == null ? null : amount / people;
    final hoursPerPerson = people == null ? null : hours / people;
    return _SheetShell(
      title: "Main-d'oeuvre occasionnelle",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _WarningText(
            "Saisissez uniquement la main-d'oeuvre payee pour cette operation. "
            "La main-d'oeuvre permanente est imputee separement dans le bilan.",
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hours,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration(
              'Heures totales travaillees',
            ).copyWith(hintText: 'Ex. 3 ouvriers x 8 h = 24'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration('Montant total paye MAD'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _people,
            keyboardType: TextInputType.number,
            decoration: _decoration(
              'Nombre de personnes',
            ).copyWith(hintText: 'Facultatif'),
            onChanged: (_) => setState(() {}),
          ),
          if (hasInvalidPeople) ...[
            const SizedBox(height: 8),
            const _WarningText('Le nombre de personnes doit etre positif.'),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            decoration: _decoration('Remarque facultative'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              children: [
                _LaborMetricRow(
                  label: 'Cout horaire moyen',
                  value: '${_formatNumber(hourlyCost)} MAD/heure',
                  strong: true,
                ),
                if (people != null) ...[
                  const SizedBox(height: 8),
                  _LaborMetricRow(
                    label: 'Cout par personne',
                    value: '${_formatNumber(costPerPerson ?? 0)} MAD',
                  ),
                  _LaborMetricRow(
                    label: 'Heures par personne',
                    value: '${_formatNumber(hoursPerPerson ?? 0)} h',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSubmit ? _submit : null,
            child: const Text("Ajouter cette main-d'oeuvre"),
          ),
        ],
      ),
    );
  }
}

class _LaborMetricRow extends StatelessWidget {
  const _LaborMetricRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: AppColors.primaryDark,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntrantCostSheet extends StatefulWidget {
  const _IntrantCostSheet({
    required this.items,
    required this.operationCategory,
  });

  final List<IntrantStockItem> items;
  final String operationCategory;

  @override
  State<_IntrantCostSheet> createState() => _IntrantCostSheetState();
}

class _IntrantCostSheetState extends State<_IntrantCostSheet> {
  final _quantity = TextEditingController();
  IntrantStockItem? _selected;

  @override
  void initState() {
    super.initState();
    _selected =
        widget.items.where((item) => item.stockQuantity > 0).firstOrNull ??
        widget.items.firstOrNull;
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _submit() {
    final item = _selected;
    final quantity = double.tryParse(_quantity.text.trim()) ?? 0;
    if (item == null || quantity <= 0 || quantity > item.stockQuantity) return;
    Navigator.pop(context, _IntrantCostLine.fromItem(item, quantity));
  }

  bool _isRecommended(IntrantStockItem item) {
    final category = _normalizeSearchText(widget.operationCategory);
    final text = [
      item.typeIntrant,
      item.categoryLabel,
      item.name,
      item.subType,
      item.composition,
      item.associatedCulture,
    ].whereType<String>().join(' ');
    final normalizedText = _normalizeSearchText(text);

    if (category.contains('semis') || category.contains('plant')) {
      return item.category == StockCategory.seedPlant ||
          normalizedText.contains('semence') ||
          normalizedText.contains('plant') ||
          normalizedText.contains('tubercule');
    }
    if (category.contains('fertil')) {
      return item.category == StockCategory.fertilizer ||
          normalizedText.contains('engrais') ||
          normalizedText.contains('npk') ||
          normalizedText.contains('uree') ||
          normalizedText.contains('dap');
    }
    if (category.contains('phyto') || category.contains('traitement')) {
      return item.category == StockCategory.phyto ||
          normalizedText.contains('fongicide') ||
          normalizedText.contains('insecticide') ||
          normalizedText.contains('herbicide');
    }
    if (category.contains('irrig')) {
      return item.category == StockCategory.fuel ||
          normalizedText.contains('eau') ||
          normalizedText.contains('gasoil') ||
          normalizedText.contains('diesel');
    }
    if (category.contains('recolte')) {
      return normalizedText.contains('caisse') ||
          normalizedText.contains('sac') ||
          normalizedText.contains('emballage') ||
          normalizedText.contains('ficelle');
    }
    return false;
  }

  Future<void> _pickItem() async {
    final selected = await showSmartSelectionSheet<IntrantStockItem>(
      context,
      title: 'Choisir un intrant du stock',
      selectedValue: _selected,
      searchHint: 'Rechercher par nom, categorie, culture ou lot',
      emptyMessage: 'Aucun article trouve.',
      options: widget.items.map((item) {
        final unavailable = item.stockQuantity <= 0;
        return SmartSelectionOption<IntrantStockItem>(
          value: item,
          title: item.name,
          subtitle:
              [
                    item.categoryLabel,
                    item.subType,
                    item.variety,
                    item.associatedCulture,
                  ]
                  .whereType<String>()
                  .where((value) => value.trim().isNotEmpty)
                  .join(' - '),
          meta:
              'Stock : ${_formatNumber(item.stockQuantity)} ${item.unit} | Prix : ${_formatNumber(item.weightedUnitPrice)} MAD/${item.unit}',
          icon: Icons.inventory_2_outlined,
          recommended: _isRecommended(item),
          disabled: unavailable,
          warning: unavailable
              ? 'Stock nul : ajoutez une entree en stock avant consommation.'
              : item.alert
              ? 'Stock proche du seuil d alerte.'
              : null,
          searchText: [
            item.typeIntrant,
            item.categoryLabel,
            item.composition,
            item.activeMatter,
            item.brand,
            item.conditionnement,
          ].whereType<String>().join(' '),
        );
      }).toList(),
    );
    if (selected == null) return;
    setState(() => _selected = selected);
  }

  void _showOtherIntrantMessage() {
    AgriSnackBar.show(
      context,
      'Pour consommer un autre intrant, ajoutez d abord cet article dans le stock afin de garder la sortie de stock juste.',
      type: AgriSnackType.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _selected;
    final quantity = double.tryParse(_quantity.text.trim()) ?? 0;
    final cost = item == null ? 0.0 : quantity * item.weightedUnitPrice;
    final exceedsStock = item != null && quantity > item.stockQuantity;
    final canSubmit = item != null && quantity > 0 && !exceedsStock;
    return _SheetShell(
      title: 'Intrant consomme',
      child: Column(
        children: [
          SmartSelectionField(
            label: 'Article du stock',
            value: item?.name ?? 'Choisir un article',
            subtitle: item == null
                ? 'RecommandÃ©s en haut, tous les articles restent disponibles'
                : '${item.categoryLabel} - ${_formatNumber(item.stockQuantity)} ${item.unit} disponibles',
            onTap: _pickItem,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _showOtherIntrantMessage,
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Autre intrant'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration('Quantite utilisee'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Text(
            item == null
                ? 'Choisissez un article.'
                : 'Disponible : ${_formatNumber(item.stockQuantity)} ${item.unit} | Cout : ${_formatNumber(cost)} MAD',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (exceedsStock) ...[
            const SizedBox(height: 8),
            const _WarningText(
              'Stock insuffisant : reduisez la quantite ou ajoutez un achat au stock avant de valider.',
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSubmit ? _submit : null,
            child: const Text('Ajouter cet intrant'),
          ),
        ],
      ),
    );
  }
}

class _EquipmentCostSheet extends StatefulWidget {
  const _EquipmentCostSheet({
    required this.items,
    required this.references,
    required this.fuelItems,
    required this.operationCategory,
  });

  final List<EquipmentItem> items;
  final List<MaterialReference> references;
  final List<IntrantStockItem> fuelItems;
  final String operationCategory;

  @override
  State<_EquipmentCostSheet> createState() => _EquipmentCostSheetState();
}

class _EquipmentCostSheetState extends State<_EquipmentCostSheet> {
  String _typeUsage = 'permanent';

  // Permanent
  EquipmentItem? _selectedItem;

  // Loue
  MaterialReference? _selectedReference;
  final _rentedName = TextEditingController();
  final _supplier = TextEditingController();
  final _tariff = TextEditingController();
  final _billedQty = TextEditingController();
  final _rentedHours = TextEditingController();
  final _rentedRemarks = TextEditingController();
  final _operatorTariff = TextEditingController();
  final _operatorQty = TextEditingController();
  String _billingMode = 'heure';
  bool _rentedFuelIncluded = true;
  String _fuelManagementMode = 'stock';
  final _outOfStockFuelAmount = TextEditingController();
  bool _operatorIncluded = true;
  String _operatorBillingMode = 'heure';

  // Commun
  final _hours = TextEditingController();
  final _fuel = TextEditingController();
  bool _useFuel = false;
  bool _fuelRealQuantity = true;
  IntrantStockItem? _selectedFuelStock;

  @override
  void initState() {
    super.initState();
    _selectedItem =
        widget.items.where((item) => item.active).firstOrNull ??
        widget.items.firstOrNull;
  }

  @override
  void dispose() {
    _hours.dispose();
    _fuel.dispose();
    _rentedName.dispose();
    _supplier.dispose();
    _tariff.dispose();
    _billedQty.dispose();
    _rentedHours.dispose();
    _rentedRemarks.dispose();
    _operatorTariff.dispose();
    _operatorQty.dispose();
    _outOfStockFuelAmount.dispose();
    super.dispose();
  }

  bool _categoryMatches(List<String> categories, String fallbackText) {
    final operation = _normalizeSearchText(
      _normalizeCategory(widget.operationCategory),
    );
    final terms = [
      ...categories,
      fallbackText,
    ].map(_normalizeSearchText).where((item) => item.trim().isNotEmpty);
    for (final term in terms) {
      if (term.contains(operation) || operation.contains(term)) return true;
      if (operation.contains('preparation') &&
          (term.contains('sol') ||
              term.contains('charrue') ||
              term.contains('herse') ||
              term.contains('tracteur'))) {
        return true;
      }
      if ((operation.contains('semis') || operation.contains('plant')) &&
          (term.contains('semoir') ||
              term.contains('planteuse') ||
              term.contains('tracteur'))) {
        return true;
      }
      if (operation.contains('fertil') &&
          (term.contains('epandeur') || term.contains('tracteur'))) {
        return true;
      }
      if ((operation.contains('phyto') || operation.contains('traitement')) &&
          (term.contains('pulverisateur') ||
              term.contains('atomiseur') ||
              term.contains('tracteur'))) {
        return true;
      }
      if (operation.contains('irrig') && term.contains('motopompe')) {
        return true;
      }
      if (operation.contains('recolte') &&
          (term.contains('arracheuse') ||
              term.contains('remorque') ||
              term.contains('recolte') ||
              term.contains('tracteur'))) {
        return true;
      }
    }
    return false;
  }

  bool _isEquipmentRecommended(EquipmentItem item) {
    return item.active &&
        _categoryMatches(
          item.categories,
          '${item.family} ${item.referenceName}',
        );
  }

  bool _isReferenceRecommended(MaterialReference reference) {
    return _categoryMatches(
      reference.categories,
      '${reference.family} ${reference.name}',
    );
  }

  bool _isFuelRecommended(IntrantStockItem item) {
    final fuelType = _typeUsage == 'permanent'
        ? (_selectedItem?.fuelType ?? '')
        : (_selectedReference?.energyType ?? '');
    final expected = fuelType.toLowerCase();
    final name = item.name.toLowerCase();
    if (expected.isEmpty) return item.stockQuantity > 0;
    if (expected.contains('essence')) {
      return item.stockQuantity > 0 && name.contains('essence');
    }
    if (expected.contains('diesel') || expected.contains('gasoil')) {
      return item.stockQuantity > 0 &&
          (name.contains('diesel') || name.contains('gasoil'));
    }
    return item.stockQuantity > 0;
  }

  Future<void> _pickPermanentEquipment() async {
    final selected = await showSmartSelectionSheet<EquipmentItem>(
      context,
      title: 'Choisir un equipement permanent',
      selectedValue: _selectedItem,
      searchHint: 'Rechercher par nom, famille ou type',
      emptyMessage: 'Aucun equipement trouve.',
      options: widget.items.map((item) {
        final disabled = !item.active;
        final costWarning = item.hourlyCostWithoutFuel <= 0
            ? 'CoÃ»t horaire nul ou incomplet : le coÃ»t peut Ãªtre sous-estimÃ©.'
            : null;
        return SmartSelectionOption<EquipmentItem>(
          value: item,
          title: item.internalName,
          subtitle: '${item.referenceName} - ${item.family}',
          meta:
              'CoÃ»t : ${_formatNumber(item.hourlyCostWithoutFuel)} MAD/h${item.consumesFuel ? ' | Carburant : ${item.fuelType ?? 'Ã  prÃ©ciser'}' : ''}',
          icon: Icons.precision_manufacturing_outlined,
          recommended: _isEquipmentRecommended(item),
          disabled: disabled,
          warning: disabled ? 'Equipement inactif.' : costWarning,
          searchText: [
            item.customType,
            item.currentState,
            item.fuelType,
            ...item.categories,
          ].whereType<String>().join(' '),
        );
      }).toList(),
    );
    if (selected == null) return;
    setState(() {
      _selectedItem = selected;
      _selectedFuelStock = null;
    });
  }

  Future<void> _pickRentedReference() async {
    final selected = await showSmartSelectionSheet<MaterialReference>(
      context,
      title: 'Choisir le type de materiel loue',
      selectedValue: _selectedReference,
      searchHint: 'Rechercher par materiel, famille ou operation',
      emptyMessage: 'Aucun materiel trouve.',
      options: widget.references.map((reference) {
        return SmartSelectionOption<MaterialReference>(
          value: reference,
          title: reference.name,
          subtitle: reference.family,
          meta:
              '${reference.materialType ?? 'Materiel'}${reference.consumesFuel ? ' | carburant possible' : ''}',
          icon: Icons.handyman_outlined,
          recommended: _isReferenceRecommended(reference),
          searchText: [
            reference.materialType,
            reference.powerReference,
            reference.referenceConsumptionLabel,
            ...reference.categories,
          ].whereType<String>().join(' '),
        );
      }).toList(),
    );
    if (selected == null) return;
    setState(() {
      _selectedReference = selected;
      _selectedFuelStock = null;
      _rentedFuelIncluded = true;
      _fuelManagementMode = 'stock';
    });
  }

  Future<void> _pickFuelStock() async {
    final selected = await showSmartSelectionSheet<IntrantStockItem>(
      context,
      title: 'Choisir le carburant en stock',
      selectedValue: _selectedFuelStock,
      searchHint: 'Rechercher diesel, gasoil, essence...',
      emptyMessage: 'Aucun carburant trouve.',
      options: widget.fuelItems.map((item) {
        final disabled = item.stockQuantity <= 0;
        return SmartSelectionOption<IntrantStockItem>(
          value: item,
          title: item.name,
          subtitle: item.categoryLabel,
          meta:
              'Stock : ${_formatNumber(item.stockQuantity)} ${item.unit} | Prix : ${_formatNumber(item.weightedUnitPrice)} MAD/${item.unit}',
          icon: Icons.local_gas_station_outlined,
          recommended: _isFuelRecommended(item),
          disabled: disabled,
          warning: disabled
              ? 'Stock carburant nul : ajoutez une entree en stock.'
              : null,
          searchText: [
            item.typeIntrant,
            item.subType,
            item.brand,
            item.conditionnement,
          ].whereType<String>().join(' '),
        );
      }).toList(),
    );
    if (selected == null) return;
    setState(() => _selectedFuelStock = selected);
  }

  void _showOtherMaterialMessage() {
    AgriSnackBar.show(
      context,
      'Si le materiel n existe pas dans le referentiel, ajoutez-le d abord au referentiel ou choisissez le type le plus proche.',
      type: AgriSnackType.info,
    );
  }

  double? get _estimatedFuelQuantity {
    final h = _typeUsage == 'loue'
        ? (double.tryParse(_rentedHours.text.trim()) ??
              (_billingMode == 'heure'
                  ? double.tryParse(_billedQty.text.trim())
                  : null) ??
              0)
        : (double.tryParse(_hours.text.trim()) ?? 0);
    double? consumption;
    if (_typeUsage == 'permanent' && _selectedItem != null) {
      consumption = _selectedItem!.consumptionLH;
    } else if (_typeUsage == 'loue' && _selectedReference != null) {
      consumption = _selectedReference!.referenceConsumption;
    }
    if (h <= 0 || consumption == null || consumption <= 0) return null;
    return h * consumption;
  }

  double get _rentedOperatorQuantity {
    if (_operatorIncluded) return 0;
    if (_operatorBillingMode == 'forfait') return 1;
    if (_operatorBillingMode == 'jour') {
      return double.tryParse(_operatorQty.text.trim()) ?? 0;
    }
    return double.tryParse(_rentedHours.text.trim()) ??
        (_billingMode == 'heure'
            ? double.tryParse(_billedQty.text.trim())
            : null) ??
        0;
  }

  double get _rentedOperatorCost {
    if (_operatorIncluded) return 0;
    final tariff = double.tryParse(_operatorTariff.text.trim()) ?? 0;
    final quantity = _rentedOperatorQuantity;
    return tariff > 0 && quantity > 0 ? tariff * quantity : 0;
  }

  void _submit() {
    if (_typeUsage == 'permanent') {
      final item = _selectedItem;
      final hours = double.tryParse(_hours.text.trim()) ?? 0;
      final double fuelQty = _useFuel
          ? (_fuelRealQuantity
                ? (double.tryParse(_fuel.text.trim()) ?? 0)
                : (_estimatedFuelQuantity ?? 0))
          : 0;
      final fuelMode = _useFuel
          ? (_fuelRealQuantity ? 'reelle' : 'estimee')
          : 'non_integree';
      if (item == null || hours <= 0) {
        AgriSnackBar.show(
          context,
          'Veuillez sÃ©lectionner un Ã©quipement.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (_useFuel) {
        if (!_fuelRealQuantity && _estimatedFuelQuantity == null) {
          AgriSnackBar.show(
            context,
            'Impossible d\'estimer le carburant : renseignez la durÃ©e et la consommation horaire.',
            type: AgriSnackType.warning,
          );
          return;
        }
        if (fuelQty <= 0) {
          AgriSnackBar.show(
            context,
            'La quantitÃ© de carburant doit Ãªtre supÃ©rieure Ã  0.',
            type: AgriSnackType.warning,
          );
          return;
        }
        if (_selectedFuelStock == null) {
          AgriSnackBar.show(
            context,
            'Veuillez sÃ©lectionner un carburant.',
            type: AgriSnackType.warning,
          );
          return;
        }
        if (_selectedFuelStock!.stockQuantity <= 0) {
          AgriSnackBar.show(
            context,
            'Carburant indisponible : stock nul.',
            type: AgriSnackType.warning,
          );
          return;
        }
        if (fuelQty > _selectedFuelStock!.stockQuantity) {
          AgriSnackBar.show(
            context,
            'Stock carburant insuffisant.',
            type: AgriSnackType.warning,
          );
          return;
        }
      }
      final fuelCost = ((_selectedFuelStock?.weightedUnitPrice ?? 0) * fuelQty)
          .toDouble();
      Navigator.pop(
        context,
        _EquipmentCostLine.fromPermanentItem(
          item,
          hours,
          fuelQty,
          fuelCost,
          _selectedFuelStock?.idIntrant,
          fuelMode,
        ),
      );
      return;
    }

    // Loue
    final ref = _selectedReference;
    final tariff = double.tryParse(_tariff.text.trim()) ?? 0;
    if (ref == null || tariff <= 0) {
      AgriSnackBar.show(
        context,
        'Veuillez choisir un materiel et saisir un tarif.',
        type: AgriSnackType.warning,
      );
      return;
    }
    double billedQty;
    double hours;
    if (_billingMode == 'forfait') {
      billedQty = 1;
      hours = double.tryParse(_rentedHours.text.trim()) ?? 0;
    } else if (_billingMode == 'jour') {
      billedQty = double.tryParse(_billedQty.text.trim()) ?? 0;
      hours = double.tryParse(_rentedHours.text.trim()) ?? 0;
    } else if (_billingMode == 'hectare') {
      billedQty = double.tryParse(_billedQty.text.trim()) ?? 0;
      hours = double.tryParse(_rentedHours.text.trim()) ?? 0;
    } else {
      billedQty = double.tryParse(_billedQty.text.trim()) ?? 0;
      hours = billedQty;
    }
    if (billedQty <= 0) {
      AgriSnackBar.show(
        context,
        'La quantite facturee doit etre superieure a 0.',
        type: AgriSnackType.warning,
      );
      return;
    }
    final rentalCost = tariff * billedQty;
    final fuelFromStock =
        ref.consumesFuel &&
        !_rentedFuelIncluded &&
        _fuelManagementMode == 'stock';
    final fuelOutOfStock =
        ref.consumesFuel &&
        !_rentedFuelIncluded &&
        _fuelManagementMode == 'hors_stock';

    double fuelQty = 0;
    String fuelMode = 'non_integree';
    double fuelCost = 0;

    if (fuelFromStock) {
      fuelQty = _fuelRealQuantity
          ? (double.tryParse(_fuel.text.trim()) ?? 0)
          : (_estimatedFuelQuantity ?? 0);
      fuelMode = _fuelRealQuantity ? 'reelle' : 'estimee';
      if (!_fuelRealQuantity && _estimatedFuelQuantity == null) {
        AgriSnackBar.show(
          context,
          'Impossible d\'estimer le carburant : renseignez la durÃ©e et vÃ©rifiez la consommation de rÃ©fÃ©rence.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (fuelQty <= 0) {
        AgriSnackBar.show(
          context,
          'La quantitÃ© de carburant doit Ãªtre supÃ©rieure Ã  0.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (_selectedFuelStock == null) {
        AgriSnackBar.show(
          context,
          'Veuillez sÃ©lectionner un carburant.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (_selectedFuelStock!.stockQuantity <= 0) {
        AgriSnackBar.show(
          context,
          'Carburant indisponible : stock nul.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (fuelQty > _selectedFuelStock!.stockQuantity) {
        AgriSnackBar.show(
          context,
          'Stock carburant insuffisant.',
          type: AgriSnackType.warning,
        );
        return;
      }
      fuelCost = ((_selectedFuelStock?.weightedUnitPrice ?? 0) * fuelQty)
          .toDouble();
    } else if (fuelOutOfStock) {
      fuelCost = double.tryParse(_outOfStockFuelAmount.text.trim()) ?? 0;
      if (fuelCost <= 0) {
        AgriSnackBar.show(
          context,
          'Le montant carburant payÃ© sÃ©parÃ©ment doit Ãªtre supÃ©rieur Ã  0.',
          type: AgriSnackType.warning,
        );
        return;
      }
    }
    double? operatorTariff;
    double? operatorQuantity;
    if (!_operatorIncluded) {
      operatorTariff = double.tryParse(_operatorTariff.text.trim()) ?? 0;
      operatorQuantity = _rentedOperatorQuantity;
      if (operatorTariff <= 0) {
        AgriSnackBar.show(
          context,
          'Saisissez le tarif de l\'opÃ©rateur.',
          type: AgriSnackType.warning,
        );
        return;
      }
      if (operatorQuantity <= 0) {
        AgriSnackBar.show(
          context,
          _operatorBillingMode == 'jour'
              ? 'Saisissez le nombre de jours de l\'opÃ©rateur.'
              : 'Saisissez la durÃ©e rÃ©elle pour calculer l\'opÃ©rateur.',
          type: AgriSnackType.warning,
        );
        return;
      }
    }
    Navigator.pop(
      context,
      _EquipmentCostLine.fromRentedItem(
        referenceId: ref.id,
        name: _rentedName.text.trim().isEmpty
            ? ref.name
            : _rentedName.text.trim(),
        categorySnapshot: ref.family,
        supplier: _supplier.text.trim().isEmpty ? null : _supplier.text.trim(),
        billingMode: _billingMode,
        tariff: tariff,
        billedQuantity: billedQty,
        rentalCost: rentalCost,
        hours: hours,
        fuelQuantity: fuelQty.toDouble(),
        fuelCost: fuelCost,
        fuelStockId: fuelFromStock ? _selectedFuelStock?.idIntrant : null,
        fuelMode: fuelMode,
        fuelIncludedInRental: _rentedFuelIncluded,
        fuelProvidedByExploitation: fuelFromStock,
        operatorIncluded: _operatorIncluded,
        operatorBillingMode: _operatorIncluded ? null : _operatorBillingMode,
        operatorTariff: operatorTariff,
        operatorQuantity: operatorQuantity,
        operatorCost: _rentedOperatorCost,
        remarks: _rentedRemarks.text.trim().isEmpty
            ? null
            : _rentedRemarks.text.trim(),
      ),
    );
  }

  Widget _buildPermanentForm() {
    final item = _selectedItem;
    final hours = double.tryParse(_hours.text.trim()) ?? 0;
    final cost = item == null ? 0.0 : hours * item.hourlyCostWithoutFuel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SmartSelectionField(
          label: 'Equipement permanent',
          value: item?.internalName ?? 'Choisir un equipement',
          subtitle: item == null
              ? 'RecommandÃ©s en haut, tous les Ã©quipements restent visibles'
              : '${item.referenceName} - ${item.family}',
          onTap: _pickPermanentEquipment,
        ),
        if (item != null) ...[
          const SizedBox(height: 8),
          Text(
            'Categorie : ${item.family}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          Text(
            'Statut : ${item.active ? 'Actif' : 'Inactif'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          Text(
            'Cout horaire : ${_formatNumber(item.hourlyCostWithoutFuel)} MAD/h',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: _hours,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoration("Duree d'utilisation (heures)"),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Text(
          'Cout equipement estime : ${_formatNumber(cost)} MAD',
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (item?.consumesFuel == true) ...[
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Carburant utilise'),
            value: _useFuel,
            onChanged: (v) => setState(() {
              _useFuel = v;
              if (!v) {
                _fuel.clear();
                _selectedFuelStock = null;
              }
            }),
          ),
          if (_useFuel) ..._buildFuelSection(),
        ],
      ],
    );
  }

  Widget _buildRentedForm() {
    final ref = _selectedReference;
    final tariff = double.tryParse(_tariff.text.trim()) ?? 0;
    double billedQty;
    if (_billingMode == 'forfait') {
      billedQty = 1;
    } else {
      billedQty = double.tryParse(_billedQty.text.trim()) ?? 0;
    }
    final rentalCost = tariff * billedQty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SmartSelectionField(
          label: 'Type de materiel',
          value: ref?.name ?? 'Choisir un type de materiel',
          subtitle: ref == null
              ? 'RecommandÃ©s en haut, catalogue complet accessible'
              : ref.family,
          onTap: _pickRentedReference,
        ),
        const SizedBox(height: 8),
        const _WarningText(
          'Ajoutez un seul materiel loue par validation. Pour tracteur + remorque, validez le tracteur puis ajoutez la remorque.',
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _showOtherMaterialMessage,
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Autre materiel'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _rentedName,
          decoration: _decoration('Nom du materiel loue'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _supplier,
          decoration: _decoration('Fournisseur / proprietaire (facultatif)'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _billingMode,
          decoration: _decoration('Mode de facturation'),
          items: const [
            DropdownMenuItem(value: 'heure', child: Text('Par heure')),
            DropdownMenuItem(value: 'jour', child: Text('Par jour')),
            DropdownMenuItem(value: 'hectare', child: Text('Par hectare')),
            DropdownMenuItem(value: 'forfait', child: Text('Forfait')),
          ],
          onChanged: (v) => setState(() => _billingMode = v ?? 'heure'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _tariff,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoration('Tarif MAD'),
          onChanged: (_) => setState(() {}),
        ),
        if (_billingMode != 'forfait') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _billedQty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration(
              _billingMode == 'hectare'
                  ? 'Surface facturee (ha)'
                  : _billingMode == 'jour'
                  ? 'Nombre de jours factures'
                  : 'Nombre d\'heures facturees',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (_billingMode != 'heure') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _rentedHours,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration("Duree d'utilisation reelle (heures)"),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          'Cout location estime : ${_formatNumber(rentalCost)} MAD',
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (ref?.consumesFuel == true) ...[
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Carburant inclus dans le prix'),
            subtitle: const Text(
              'Si non inclus, le carburant doit etre choisi depuis le stock de l exploitation.',
            ),
            value: _rentedFuelIncluded,
            onChanged: (v) => setState(() {
              _rentedFuelIncluded = v;
              _useFuel = !v;
              _fuelManagementMode = 'stock';
              if (v) {
                _fuel.clear();
                _selectedFuelStock = null;
                _outOfStockFuelAmount.clear();
              }
            }),
          ),
          if (!_rentedFuelIncluded) ...[
            const SizedBox(height: 8),
            const _WarningText(
              'Selectionnez le carburant dans le stock. Si le carburant n existe pas encore, ajoutez d abord une entree carburant au stock.',
            ),
            ..._buildFuelSection(),
          ],
        ],
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('OpÃ©rateur inclus dans le prix'),
          subtitle: const Text(
            'Si non inclus, saisissez son tarif pour l\'ajouter au coÃ»t de main-d\'Å“uvre occasionnelle.',
          ),
          value: _operatorIncluded,
          onChanged: (v) => setState(() => _operatorIncluded = v),
        ),
        if (!_operatorIncluded) ..._buildOperatorSection(),
        const SizedBox(height: 10),
        TextField(
          controller: _rentedRemarks,
          minLines: 2,
          maxLines: 3,
          decoration: _decoration('Remarque (facultatif)'),
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }

  List<Widget> _buildOperatorSection() {
    return [
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _operatorBillingMode,
        decoration: _decoration('Mode de tarif opÃ©rateur'),
        items: const [
          DropdownMenuItem(value: 'heure', child: Text('Par heure')),
          DropdownMenuItem(value: 'jour', child: Text('Par jour')),
          DropdownMenuItem(value: 'forfait', child: Text('Forfait')),
        ],
        onChanged: (v) => setState(() => _operatorBillingMode = v ?? 'heure'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _operatorTariff,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: _decoration(
          _operatorBillingMode == 'jour'
              ? 'Tarif opÃ©rateur MAD/jour'
              : _operatorBillingMode == 'forfait'
              ? 'Forfait opÃ©rateur MAD'
              : 'Tarif opÃ©rateur MAD/h',
        ),
        onChanged: (_) => setState(() {}),
      ),
      if (_operatorBillingMode == 'jour') ...[
        const SizedBox(height: 10),
        TextField(
          controller: _operatorQty,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoration('Nombre de jours opÃ©rateur'),
          onChanged: (_) => setState(() {}),
        ),
      ] else if (_operatorBillingMode == 'heure') ...[
        const SizedBox(height: 8),
        const _WarningText(
          'Le coÃ»t de l\'opÃ©rateur sera calculÃ© avec la durÃ©e rÃ©elle d\'utilisation du matÃ©riel.',
        ),
      ],
      const SizedBox(height: 8),
      Text(
        'CoÃ»t opÃ©rateur estimÃ© : ${_formatNumber(_rentedOperatorCost)} MAD',
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontWeight: FontWeight.w900,
        ),
      ),
    ];
  }

  // ignore: unused_element
  List<Widget> _buildOutOfStockFuelSection() {
    final amount = double.tryParse(_outOfStockFuelAmount.text.trim()) ?? 0;
    return [
      const SizedBox(height: 10),
      TextField(
        controller: _outOfStockFuelAmount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: _decoration('Montant carburant payÃ© sÃ©parÃ©ment (MAD)'),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      const _WarningText('Carburant payÃ© sÃ©parÃ©ment, sans sortie de stock.'),
      if (amount > 0) ...[
        const SizedBox(height: 8),
        Text(
          'CoÃ»t carburant : ${_formatNumber(amount)} MAD',
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildFuelSection() {
    final estimated = _estimatedFuelQuantity;
    final fuelQty = _fuelRealQuantity
        ? (double.tryParse(_fuel.text.trim()) ?? 0)
        : (estimated ?? 0);
    final stock = _selectedFuelStock;
    final stockAvailable = stock?.stockQuantity ?? 0;
    final fuelMissing = stock == null || stockAvailable <= 0;
    final fuelExceeds = stock != null && fuelQty > stockAvailable;
    return [
      const SizedBox(height: 8),
      SmartSelectionField(
        label: 'Carburant depuis le stock',
        value: stock?.name ?? 'Choisir un carburant',
        subtitle: stock == null
            ? 'Le carburant doit exister dans le stock'
            : '${_formatNumber(stock.stockQuantity)} ${stock.unit} disponibles',
        onTap: _pickFuelStock,
      ),
      if (widget.fuelItems.isEmpty) ...[
        const SizedBox(height: 8),
        const _WarningText('Aucun carburant disponible dans le stock.'),
      ] else if (stock != null) ...[
        const SizedBox(height: 8),
        Text(
          'Stock actuel : ${_formatNumber(stock.stockQuantity)} L',
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
      const SizedBox(height: 10),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Quantite reelle')),
          ButtonSegment(value: false, label: Text('Estimer')),
        ],
        selected: {_fuelRealQuantity},
        onSelectionChanged: (values) {
          setState(() {
            _fuelRealQuantity = values.first;
            if (!_fuelRealQuantity) _fuel.clear();
          });
        },
      ),
      const SizedBox(height: 10),
      if (_fuelRealQuantity) ...[
        TextField(
          controller: _fuel,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoration('Quantite consommee (L)'),
          onChanged: (_) => setState(() {}),
        ),
      ] else ...[
        if (estimated != null) ...[
          Text(
            'Carburant estime : ${_formatNumber(estimated)} L',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ] else ...[
          const _WarningText(
            'Impossible d\'estimer : saisissez les heures et verifiez la consommation horaire du materiel.',
          ),
        ],
      ],
      if (fuelMissing && widget.fuelItems.isNotEmpty) ...[
        const SizedBox(height: 8),
        const _WarningText('Carburant indisponible : stock nul.'),
      ],
      if (fuelExceeds) ...[
        const SizedBox(height: 8),
        const _WarningText('Stock carburant insuffisant.'),
      ],
      if (fuelQty > 0 && stock != null) ...[
        const SizedBox(height: 8),
        Text(
          'Cout carburant estime : ${_formatNumber(fuelQty * stock.weightedUnitPrice)} MAD',
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _typeUsage == 'permanent'
        ? _selectedItem != null &&
              (double.tryParse(_hours.text.trim()) ?? 0) > 0 &&
              (!_useFuel ||
                  !_fuelRealQuantity ||
                  (double.tryParse(_fuel.text.trim()) ?? 0) >= 0)
        : _selectedReference != null &&
              (double.tryParse(_tariff.text.trim()) ?? 0) > 0 &&
              (_billingMode == 'forfait' ||
                  (double.tryParse(_billedQty.text.trim()) ?? 0) > 0);
    return _SheetShell(
      title: 'Equipements et materiels',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'permanent',
                label: Text('Permanent'),
                icon: Icon(Icons.precision_manufacturing_outlined),
              ),
              ButtonSegment(
                value: 'loue',
                label: Text('Loue'),
                icon: Icon(Icons.handyman_outlined),
              ),
            ],
            selected: {_typeUsage},
            onSelectionChanged: (values) {
              setState(() {
                _typeUsage = values.first;
                _useFuel = false;
                _rentedFuelIncluded = true;
                _fuel.clear();
                _selectedFuelStock = null;
              });
            },
          ),
          const SizedBox(height: 14),
          if (_typeUsage == 'permanent')
            _buildPermanentForm()
          else
            _buildRentedForm(),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSubmit ? _submit : null,
            child: Text(
              _typeUsage == 'loue'
                  ? 'Ajouter ce materiel loue'
                  : 'Ajouter cet equipement',
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _WarningText extends StatelessWidget {
  const _WarningText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          color: Color(0xFFB45309),
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF92400E),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _LaborCostLine {
  const _LaborCostLine({
    required this.hours,
    required this.totalPaid,
    this.people,
    this.note,
  });

  final double hours;
  final double totalPaid;
  final int? people;
  final String? note;

  double get averageHourlyCost => hours > 0 ? totalPaid / hours : 0;

  factory _LaborCostLine.fromJson(Map<String, dynamic> json) {
    return _LaborCostLine(
      hours:
          _double(json['duree_heures_imputee']) ??
          _double(json['heures_totales_travaillees']) ??
          0,
      totalPaid:
          _double(json['cout_total']) ??
          _double(json['montant_total_paye']) ??
          0,
      people: _int(json['nombre_ouvriers'] ?? json['nombre_personnes']),
      note: _optionalText(json['remarque']),
    );
  }

  Map<String, dynamic> toPayload() {
    return {
      'type_intervenant': 'occasionnelle_globale',
      'heures_totales_travaillees': hours,
      'montant_total_paye': totalPaid,
      'nombre_ouvriers': people,
      'remarque': note,
    };
  }
}

class _IntrantCostLine {
  const _IntrantCostLine({
    required this.typeIntrant,
    required this.idIntrant,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  final String typeIntrant;
  final int idIntrant;
  final String name;
  final double quantity;
  final String unit;
  final double unitPrice;

  double get estimatedCost => quantity * unitPrice;

  factory _IntrantCostLine.fromItem(IntrantStockItem item, double quantity) {
    return _IntrantCostLine(
      typeIntrant: item.typeIntrant,
      idIntrant: item.idIntrant,
      name: item.name,
      quantity: quantity,
      unit: item.unit,
      unitPrice: item.weightedUnitPrice,
    );
  }

  factory _IntrantCostLine.fromJson(Map<String, dynamic> json) {
    final type = _text(json['type_intrant'], fallback: 'autre');
    return _IntrantCostLine(
      typeIntrant: type,
      idIntrant:
          _int(
            json['id_semence'] ??
                json['id_fertilisant'] ??
                json['id_produit_phyto'] ??
                json['id_carburant'] ??
                json['id_article_autre'],
          ) ??
          0,
      name: _text(json['nom_intrant_snapshot'], fallback: 'Intrant'),
      quantity: _double(json['quantite_utilisee']) ?? 0,
      unit: _text(json['unite'], fallback: 'unite'),
      unitPrice: _double(json['prix_unitaire_pondere_snapshot']) ?? 0,
    );
  }

  Map<String, dynamic> toPayload() {
    final normalized = typeIntrant.toLowerCase();
    return {
      'type_intrant': normalized,
      'id_semence': normalized == 'semence' ? idIntrant : null,
      'id_fertilisant': normalized == 'fertilisant' ? idIntrant : null,
      'id_produit_phyto': normalized == 'produit_phyto' ? idIntrant : null,
      'id_carburant': normalized == 'carburant' ? idIntrant : null,
      'id_article_autre': normalized == 'autre' ? idIntrant : null,
      'quantite_utilisee': quantity,
    };
  }
}

class _EquipmentCostLine {
  const _EquipmentCostLine({
    required this.typeUsage,
    required this.id,
    required this.name,
    required this.categorySnapshot,
    required this.hours,
    required this.hourlyCost,
    required this.fuelQuantity,
    required this.fuelCost,
    this.fuelStockId,
    this.billingMode,
    this.tariff,
    this.billedQuantity,
    this.rentalCost,
    this.supplier,
    this.fuelMode,
    this.fuelIncludedInRental,
    this.fuelProvidedByExploitation,
    this.operatorIncluded,
    this.operatorBillingMode,
    this.operatorTariff,
    this.operatorQuantity,
    this.operatorCost,
    this.remarks,
  });

  final String typeUsage;
  final int id;
  final String name;
  final String? categorySnapshot;
  final double hours;
  final double hourlyCost;
  final double fuelQuantity;
  final double fuelCost;
  final int? fuelStockId;
  final String? billingMode;
  final double? tariff;
  final double? billedQuantity;
  final double? rentalCost;
  final String? supplier;
  final String? fuelMode;
  final bool? fuelIncludedInRental;
  final bool? fuelProvidedByExploitation;
  final bool? operatorIncluded;
  final String? operatorBillingMode;
  final double? operatorTariff;
  final double? operatorQuantity;
  final double? operatorCost;
  final String? remarks;

  double get equipmentCost =>
      typeUsage == 'permanent' ? hours * hourlyCost : (rentalCost ?? 0);
  double get operatorCostValue => operatorCost ?? 0;
  double get totalCost => equipmentCost + fuelCost;

  factory _EquipmentCostLine.fromPermanentItem(
    EquipmentItem item,
    double hours,
    double fuelQuantity,
    double fuelCost,
    int? fuelStockId,
    String fuelMode,
  ) {
    return _EquipmentCostLine(
      typeUsage: 'permanent',
      id: item.id,
      name: item.internalName,
      categorySnapshot: item.family,
      hours: hours,
      hourlyCost: item.hourlyCostWithoutFuel,
      fuelQuantity: fuelQuantity,
      fuelCost: fuelCost,
      fuelStockId: fuelStockId,
      fuelMode: fuelMode,
    );
  }

  factory _EquipmentCostLine.fromRentedItem({
    required int referenceId,
    required String name,
    required String? categorySnapshot,
    required String? supplier,
    required String billingMode,
    required double tariff,
    required double billedQuantity,
    required double rentalCost,
    required double hours,
    required double fuelQuantity,
    required double fuelCost,
    required int? fuelStockId,
    required String fuelMode,
    required bool fuelIncludedInRental,
    required bool fuelProvidedByExploitation,
    required bool operatorIncluded,
    required String? operatorBillingMode,
    required double? operatorTariff,
    required double? operatorQuantity,
    required double operatorCost,
    required String? remarks,
  }) {
    return _EquipmentCostLine(
      typeUsage: 'loue',
      id: referenceId,
      name: name,
      categorySnapshot: categorySnapshot,
      hours: hours,
      hourlyCost: 0,
      fuelQuantity: fuelQuantity,
      fuelCost: fuelCost,
      fuelStockId: fuelStockId,
      fuelMode: fuelMode,
      fuelIncludedInRental: fuelIncludedInRental,
      billingMode: billingMode,
      tariff: tariff,
      billedQuantity: billedQuantity,
      rentalCost: rentalCost,
      supplier: supplier,
      fuelProvidedByExploitation: fuelProvidedByExploitation,
      operatorIncluded: operatorIncluded,
      operatorBillingMode: operatorBillingMode,
      operatorTariff: operatorTariff,
      operatorQuantity: operatorQuantity,
      operatorCost: operatorCost,
      remarks: remarks,
    );
  }

  factory _EquipmentCostLine.fromJson(Map<String, dynamic> json) {
    final typeUsage = _text(json['type_usage'], fallback: 'permanent');
    final hours = _double(json['duree_utilisation_heures']) ?? 0;
    final fuelQuantity = _double(json['quantite_carburant_l']) ?? 0;
    final fuelCost = _double(json['cout_carburant_mad']) ?? 0;
    if (typeUsage == 'loue') {
      return _EquipmentCostLine(
        typeUsage: 'loue',
        id: _int(json['id_materiel_reference']) ?? 0,
        name: _text(json['nom_materiel_snapshot'], fallback: 'Materiel loue'),
        categorySnapshot: _text(
          json['categorie_equipement_snapshot'],
          fallback: '',
        ),
        hours: hours,
        hourlyCost: 0,
        fuelQuantity: fuelQuantity,
        fuelCost: fuelCost,
        fuelStockId: _int(json['id_article_stock_carburant']),
        billingMode: _text(json['mode_facturation'], fallback: ''),
        tariff: _double(json['tarif_unitaire_mad']),
        billedQuantity: _double(json['quantite_facturee']),
        rentalCost: _double(json['cout_location_mad']),
        supplier: _text(json['fournisseur_snapshot'], fallback: ''),
        fuelMode: _text(json['quantite_carburant_mode'], fallback: ''),
        fuelIncludedInRental: json['carburant_inclus_location'] == true,
        fuelProvidedByExploitation: json['origine_carburant'] == 'stock',
        operatorIncluded: json['operateur_inclus'] != false,
        operatorBillingMode: _text(
          json['mode_remuneration_chauffeur'],
          fallback: '',
        ),
        operatorTariff: _double(json['tarif_chauffeur_mad']),
        operatorQuantity:
            _double(json['nombre_jours_chauffeur']) ??
            _double(json['duree_utilisation_heures']),
        operatorCost: _double(json['cout_chauffeur_mad']),
        remarks: _text(json['remarque'], fallback: ''),
      );
    }
    return _EquipmentCostLine(
      typeUsage: 'permanent',
      id: _int(json['id_equipement_permanent'] ?? json['id_em']) ?? 0,
      name: _text(json['nom_materiel_snapshot'], fallback: 'Equipement'),
      categorySnapshot: _text(
        json['categorie_equipement_snapshot'],
        fallback: '',
      ),
      hours: hours,
      hourlyCost:
          (_double(json['cout_hors_carburant']) ?? 0) /
          (hours <= 0 ? 1 : hours),
      fuelQuantity: fuelQuantity,
      fuelCost: fuelCost,
      fuelStockId: _int(json['id_article_stock_carburant']),
      fuelMode: _text(json['quantite_carburant_mode'], fallback: ''),
    );
  }

  Map<String, dynamic> toPayload() {
    if (typeUsage == 'loue') {
      final isFuelIncluded = fuelIncludedInRental ?? false;
      final isStock =
          !isFuelIncluded &&
          (fuelProvidedByExploitation == true) &&
          (fuelQuantity > 0);
      final isHorsStock =
          !isFuelIncluded &&
          (fuelProvidedByExploitation != true) &&
          (fuelCost > 0);

      return {
        'type_usage': 'loue',
        'id_materiel_reference': id,
        'nom_materiel_snapshot': name,
        'categorie_equipement_snapshot': categorySnapshot,
        'fournisseur_snapshot': supplier,
        'mode_facturation': billingMode,
        'tarif_unitaire_mad': tariff,
        'quantite_facturee': billedQuantity,
        'duree_utilisation_heures': hours > 0 ? hours : null,
        'cout_location_mad': rentalCost,
        'carburant_inclus_location': isFuelIncluded,
        'quantite_carburant_mode': isFuelIncluded
            ? 'non_integree'
            : ((fuelMode != null && fuelMode!.isNotEmpty)
                  ? fuelMode
                  : (fuelQuantity > 0 ? 'reelle' : 'non_integree')),
        'quantite_carburant_l': !isFuelIncluded && fuelQuantity > 0
            ? fuelQuantity
            : null,
        'origine_carburant': isStock
            ? 'stock'
            : (isHorsStock ? 'hors_stock' : null),
        'mode_valorisation_hors_stock': isHorsStock ? 'cout_total' : null,
        'cout_total_carburant_hors_stock_mad': isHorsStock ? fuelCost : null,
        'id_article_stock_carburant': isStock ? fuelStockId : null,
        'operateur_inclus': operatorIncluded ?? true,
        'mode_remuneration_chauffeur': operatorIncluded == false
            ? operatorBillingMode
            : null,
        'tarif_chauffeur_mad': operatorIncluded == false
            ? operatorTariff
            : null,
        'nombre_jours_chauffeur':
            operatorIncluded == false && operatorBillingMode == 'jour'
            ? operatorQuantity
            : null,
        'remarque': remarks,
      };
    }
    return {
      'type_usage': 'permanent',
      'id_equipement_permanent': id,
      'nom_materiel_snapshot': name,
      'categorie_equipement_snapshot': categorySnapshot,
      'duree_utilisation_heures': hours,
      'quantite_carburant_mode': (fuelMode != null && fuelMode!.isNotEmpty)
          ? fuelMode
          : (fuelQuantity > 0 ? 'reelle' : 'non_integree'),
      'quantite_carburant_l': fuelQuantity > 0 ? fuelQuantity : null,
      'origine_carburant': fuelQuantity > 0 ? 'stock' : null,
      'id_article_stock_carburant': fuelStockId,
    };
  }
}

class _HistoryListView extends StatelessWidget {
  const _HistoryListView({
    required this.operations,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> operations;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  Widget build(BuildContext context) {
    if (operations.isEmpty) {
      return const _EmptyView(
        title: 'Aucune operation realisee',
        message: 'Les operations enregistrees apparaitront ici.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      itemCount: operations.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return _OperationCard(
          operation: operations[index],
          onEdit: () => onEdit(operations[index]),
          onDelete: () => onDelete(operations[index]),
        );
      },
    );
  }
}

class _CalendarView extends StatefulWidget {
  const _CalendarView({
    required this.month,
    required this.operations,
    required this.onPrevious,
    required this.onNext,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime month;
  final List<Map<String, dynamic>> operations;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onDelete;

  @override
  State<_CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<_CalendarView> {
  int? _selectedDay;

  @override
  void didUpdateWidget(covariant _CalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.month.year != widget.month.year ||
        oldWidget.month.month != widget.month.month ||
        oldWidget.operations != widget.operations) {
      _selectedDay = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = DateTime(widget.month.year, widget.month.month);
    final days = DateUtils.getDaysInMonth(
      widget.month.year,
      widget.month.month,
    );
    final leading = (first.weekday + 6) % 7;
    final cells = leading + days;
    final rows = ((cells + 6) / 7).floor();
    final byDay = <int, List<Map<String, dynamic>>>{};
    final monthOperations = <Map<String, dynamic>>[];
    for (final operation in widget.operations) {
      final date = _dateFrom(operation['date_operation']);
      if (date == null ||
          date.year != widget.month.year ||
          date.month != widget.month.month) {
        continue;
      }
      monthOperations.add(operation);
      byDay.putIfAbsent(date.day, () => []).add(operation);
    }
    monthOperations.sort((a, b) {
      final left = _dateFrom(a['date_operation']);
      final right = _dateFrom(b['date_operation']);
      if (left == null || right == null) return 0;
      return left.compareTo(right);
    });
    for (final items in byDay.values) {
      items.sort((a, b) {
        final left = _dateFrom(a['date_operation']);
        final right = _dateFrom(b['date_operation']);
        if (left == null || right == null) return 0;
        return left.compareTo(right);
      });
    }
    final selectedDay = _effectiveSelectedDay(byDay, days);
    final selectedDate = selectedDay == null
        ? null
        : DateTime(widget.month.year, widget.month.month, selectedDay);
    final selectedOperations = selectedDay == null
        ? const <Map<String, dynamic>>[]
        : byDay[selectedDay] ?? const <Map<String, dynamic>>[];
    final totalCost = monthOperations.fold<double>(
      0,
      (sum, operation) =>
          sum + (_double(operation['cout_total_operation']) ?? 0),
    );
    final parcelCount = monthOperations
        .map((operation) => _text(operation['nom_parcelle'], fallback: ''))
        .where((name) => name.isNotEmpty)
        .toSet()
        .length;
    final today = DateUtils.dateOnly(DateTime.now());
    final screenWidth = MediaQuery.sizeOf(context).width;
    final gridAspectRatio = screenWidth >= 900
        ? 1.8
        : screenWidth >= 600
        ? 1.25
        : 0.82;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryDark.withValues(alpha: 0.06),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CalendarHeader(
                        month: widget.month,
                        onPrevious: widget.onPrevious,
                        onNext: widget.onNext,
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 760 ? 4 : 2;
                          final width =
                              (constraints.maxWidth - ((columns - 1) * 8)) /
                              columns;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              SizedBox(
                                width: width,
                                child: _CalendarMetric(
                                  icon: Icons.task_alt_outlined,
                                  label: 'Realisations',
                                  value: '${monthOperations.length}',
                                  color: AppColors.primary,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _CalendarMetric(
                                  icon: Icons.event_available_outlined,
                                  label: 'Jours actifs',
                                  value: '${byDay.length}',
                                  color: AppColors.info,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _CalendarMetric(
                                  icon: Icons.grass_outlined,
                                  label: 'Parcelles',
                                  value: '$parcelCount',
                                  color: AppColors.leaf,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _CalendarMetric(
                                  icon: Icons.payments_outlined,
                                  label: 'Cout du mois',
                                  value: '${_formatNumber(totalCost)} MAD',
                                  color: AppColors.earth,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      _WeekHeader(),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: rows * 7,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          childAspectRatio: gridAspectRatio,
                        ),
                        itemBuilder: (context, index) {
                          final day = index - leading + 1;
                          if (day < 1 || day > days) {
                            return const SizedBox.shrink();
                          }
                          final items =
                              byDay[day] ?? const <Map<String, dynamic>>[];
                          final date = DateTime(
                            widget.month.year,
                            widget.month.month,
                            day,
                          );
                          return _CalendarDayCell(
                            day: day,
                            operations: items,
                            isSelected: selectedDay == day,
                            isToday: DateUtils.isSameDay(date, today),
                            onTap: () => setState(() => _selectedDay = day),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: const [
                          _CalendarLegendDot(color: AppColors.primary),
                          SizedBox(width: 6),
                          Text(
                            'Jour avec realisation',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          SizedBox(width: 14),
                          _CalendarLegendDot(color: AppColors.info),
                          SizedBox(width: 6),
                          Text(
                            'Aujourd hui',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.fact_check_outlined,
                        color: AppColors.primaryDark,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedDate == null
                                ? 'Details du mois'
                                : 'Realisations du ${_formatDate(selectedDate)}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.text,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedDate == null
                                ? '${monthOperations.length} operation(s) enregistree(s)'
                                : '${selectedOperations.length} operation(s) ce jour',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (monthOperations.isEmpty)
                  const _EmptyView(
                    title: 'Aucune realisation ce mois',
                    message:
                        'Changez de mois ou de parcelle pour afficher les donnees.',
                  )
                else if (selectedOperations.isEmpty)
                  const _EmptyView(
                    title: 'Aucune realisation ce jour',
                    message:
                        'Selectionnez un jour marque pour voir ses operations.',
                  )
                else
                  ...selectedOperations.map(
                    (op) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CalendarOperationTile(
                        operation: op,
                        onEdit: () => widget.onEdit(op),
                        onDelete: () => widget.onDelete(op),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  int? _effectiveSelectedDay(
    Map<int, List<Map<String, dynamic>>> byDay,
    int daysInMonth,
  ) {
    if (_selectedDay != null &&
        _selectedDay! >= 1 &&
        _selectedDay! <= daysInMonth) {
      return _selectedDay;
    }
    if (byDay.isNotEmpty) {
      final activeDays = byDay.keys.toList()..sort();
      return activeDays.first;
    }
    final today = DateTime.now();
    if (today.year == widget.month.year && today.month == widget.month.month) {
      return today.day;
    }
    return null;
  }
}

class _CalendarMetric extends StatelessWidget {
  const _CalendarMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ParcelFilterBar extends StatelessWidget {
  const _ParcelFilterBar({
    required this.parcels,
    required this.selectedParcelId,
    required this.onChanged,
  });

  final List<_ParcelOption> parcels;
  final int? selectedParcelId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChipButton(
              label: 'Tous',
              selected: selectedParcelId == null,
              onTap: () => onChanged(null),
            ),
            const SizedBox(width: 8),
            ...parcels.map(
              (parcel) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _FilterChipButton(
                  label: parcel.name,
                  selected: selectedParcelId == parcel.id,
                  onTap: () => onChanged(parcel.id),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.white : AppColors.primaryDark,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _OperationCard extends StatelessWidget {
  const _OperationCard({
    required this.operation,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> operation;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = _text(
      operation['type_operation'] ?? operation['type_detaille'],
      fallback: 'Operation',
    );
    final date = _formatDisplayDate(operation['date_operation']);
    final total = _double(operation['cout_total_operation']);
    return _SectionCard(
      title: name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InlineMeta(icon: Icons.calendar_today_outlined, text: date),
          _InlineMeta(
            icon: Icons.grass_outlined,
            text: _text(operation['nom_parcelle'], fallback: 'Parcelle'),
          ),
          if (total != null)
            _InlineMeta(
              icon: Icons.payments_outlined,
              text: '${_formatNumber(total)} MAD',
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Modifier'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                color: AppColors.error,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormHeader extends StatelessWidget {
  const _FormHeader({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.lines});

  final String title;
  final List<_InfoLine> lines;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: title,
      child: Column(
        children: lines
            .map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 128,
                      child: Text(
                        line.label,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line.value,
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _InfoLine {
  const _InfoLine(this.label, this.value);
  final String label;
  final String value;
}

class _InlineMeta extends StatelessWidget {
  const _InlineMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppColors.primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.primary),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 38),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(onPressed: onRetry, child: const Text('RÃ©essayer')),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, color: AppColors.muted, size: 40),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 42,
          height: 42,
          child: IconButton.filledTonal(
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Mois precedent',
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                '${_monthName(month.month)} ${month.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Calendrier reel des operations',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 42,
          height: 42,
          child: IconButton.filledTonal(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Mois suivant',
          ),
        ),
      ],
    );
  }
}

class _WeekHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: days
            .map(
              (day) => Expanded(
                child: Text(
                  day,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _CalendarLegendDot extends StatelessWidget {
  const _CalendarLegendDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.operations,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final int day;
  final List<Map<String, dynamic>> operations;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasOps = operations.isNotEmpty;
    final background = isSelected
        ? AppColors.primary
        : hasOps
        ? AppColors.primaryLight
        : isToday
        ? AppColors.infoLight
        : AppColors.white;
    final borderColor = isSelected
        ? AppColors.primaryDark
        : isToday
        ? AppColors.info
        : hasOps
        ? AppColors.primary.withValues(alpha: 0.35)
        : AppColors.border;
    final textColor = isSelected ? AppColors.white : AppColors.text;
    final countColor = isSelected ? AppColors.white : AppColors.primaryDark;
    final dotColors = operations.take(3).map(_operationColor).toList();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: isSelected ? 1.4 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                if (isToday)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.white : AppColors.info,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            if (hasOps) ...[
              Row(
                children: dotColors
                    .map(
                      (color) => Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.white : color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 4),
              Container(
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.white.withValues(alpha: 0.18)
                      : AppColors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.white.withValues(alpha: 0.32)
                        : AppColors.border,
                  ),
                ),
                child: Text(
                  '${operations.length}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: countColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CalendarOperationTile extends StatelessWidget {
  const _CalendarOperationTile({
    required this.operation,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> operation;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = _text(
      operation['type_operation'] ?? operation['type_detaille'],
      fallback: 'Operation',
    );
    final parcel = _text(operation['nom_parcelle'], fallback: 'Parcelle');
    final total = _double(operation['cout_total_operation']);
    final color = _operationColor(operation);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_operationIcon(operation), color: color, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _CalendarMetaChip(icon: Icons.grass_outlined, text: parcel),
                    if (total != null)
                      _CalendarMetaChip(
                        icon: Icons.payments_outlined,
                        text: '${_formatNumber(total)} MAD',
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Modifier',
                color: AppColors.primaryDark,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Supprimer',
                color: AppColors.error,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalendarMetaChip extends StatelessWidget {
  const _CalendarMetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _operationColor(Map<String, dynamic> operation) {
  final label = _normalizeSearchText(
    _text(
      operation['categorie_operation'] ??
          operation['type_operation'] ??
          operation['type_detaille'],
      fallback: '',
    ),
  );
  if (label.contains('recolte') || label.contains('arrachage')) {
    return AppColors.wheat;
  }
  if (label.contains('traitement') || label.contains('phyto')) {
    return AppColors.info;
  }
  if (label.contains('irrigation') || label.contains('eau')) {
    return AppColors.sky;
  }
  if (label.contains('fertil') || label.contains('engrais')) {
    return AppColors.leaf;
  }
  if (label.contains('semis') ||
      label.contains('plantation') ||
      label.contains('plant')) {
    return AppColors.primary;
  }
  if (label.contains('sol') ||
      label.contains('labour') ||
      label.contains('buttage')) {
    return AppColors.earth;
  }
  return AppColors.primaryDark;
}

IconData _operationIcon(Map<String, dynamic> operation) {
  final label = _normalizeSearchText(
    _text(
      operation['categorie_operation'] ??
          operation['type_operation'] ??
          operation['type_detaille'],
      fallback: '',
    ),
  );
  if (label.contains('recolte') || label.contains('arrachage')) {
    return Icons.agriculture_outlined;
  }
  if (label.contains('traitement') || label.contains('phyto')) {
    return Icons.science_outlined;
  }
  if (label.contains('irrigation') || label.contains('eau')) {
    return Icons.water_drop_outlined;
  }
  if (label.contains('fertil') || label.contains('engrais')) {
    return Icons.eco_outlined;
  }
  if (label.contains('semis') ||
      label.contains('plantation') ||
      label.contains('plant')) {
    return Icons.spa_outlined;
  }
  if (label.contains('sol') ||
      label.contains('labour') ||
      label.contains('buttage')) {
    return Icons.terrain_outlined;
  }
  return Icons.task_alt_outlined;
}

class _ParcelOption {
  const _ParcelOption({
    required this.id,
    required this.name,
    this.area,
    this.culture,
    this.variety,
    this.campaignStatus,
  });

  final int id;
  final String name;
  final double? area;
  final String? culture;
  final String? variety;
  final String? campaignStatus;

  bool get isCampaignClosed => campaignStatus == 'CLOTUREE';

  String get label {
    final crop = [
      culture,
      variety,
    ].where((item) => item != null && item.trim().isNotEmpty).join(' - ');
    return crop.isEmpty ? name : '$name ($crop)';
  }

  factory _ParcelOption.fromJson(Map<String, dynamic> json) {
    return _ParcelOption(
      id: _int(json['id_parcelle']) ?? 0,
      name: _text(json['nom_parcelle'], fallback: 'Parcelle'),
      area: _double(json['superficie_parcelle']),
      culture: _optionalText(json['culture'] ?? json['nom_culture']),
      variety: _optionalText(json['variete']),
      campaignStatus: _optionalText(json['statut_campagne']),
    );
  }
}

InputDecoration _decoration(String label) {
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.surface,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}

String? _required(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? 'Champ obligatoire' : null;
}

String? _positive(String? value) {
  final number = double.tryParse((value ?? '').trim());
  if (number == null || number <= 0) return 'Valeur superieure a 0 requise';
  return null;
}

String _normalizeCategory(String value) {
  final clean = value.trim();
  final normalized = _normalizeSearchText(clean);
  if (normalized.contains('recolte') || normalized.contains('arrachage')) {
    return 'Recolte';
  }
  if (normalized.contains('phyto') || normalized.contains('traitement')) {
    return 'Traitement phytosanitaire';
  }
  if (clean.isEmpty) return 'Autre';
  return clean;
}

String _normalizeSearchText(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[Ã Ã¡Ã¢Ã£Ã¤Ã¥]'), 'a')
      .replaceAll(RegExp(r'[Ã§]'), 'c')
      .replaceAll(RegExp(r'[Ã¨Ã©ÃªÃ«]'), 'e')
      .replaceAll(RegExp(r'[Ã¬Ã­Ã®Ã¯]'), 'i')
      .replaceAll(RegExp(r'[Ã²Ã³Ã´ÃµÃ¶]'), 'o')
      .replaceAll(RegExp(r'[Ã¹ÃºÃ»Ã¼]'), 'u')
      .replaceAll(RegExp(r'[Ã¿]'), 'y')
      .replaceAll(RegExp(r'[Å“]'), 'oe')
      .replaceAll(RegExp(r'[Ã¦]'), 'ae');
}

String _cleanType(String value, String category) {
  final clean = value.trim();
  if (clean.isEmpty) return category;
  return clean;
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

String _formatDisplayDate(dynamic value) {
  final date = _dateFrom(value);
  if (date == null) return 'Date non precisee';
  return _formatDate(date);
}

DateTime? _dateFrom(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return DateTime.tryParse(text);
}

String _monthName(int month) {
  const names = [
    'Janvier',
    'Fevrier',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Aout',
    'Septembre',
    'Octobre',
    'Novembre',
    'Decembre',
  ];
  return names[month - 1];
}

String _text(dynamic value, {required String fallback}) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return fallback;
  return text;
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

String? _numberText(dynamic value) {
  final number = _double(value);
  if (number == null) return null;
  return _formatNumber(number);
}

String _formatNumber(double number) {
  if (number == number.roundToDouble()) return number.round().toString();
  return number.toStringAsFixed(2);
}

int? _int(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

double? _double(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

bool _bool(dynamic value) {
  if (value is bool) return value;
  final text = '${value ?? ''}'.trim().toLowerCase();
  return text == 'true' || text == '1' || text == 'oui';
}

String _firstText(
  Map<String, dynamic> data,
  List<String> paths, {
  String? fallback,
}) {
  for (final path in paths) {
    final value = _pathValue(data, path);
    final text = _optionalText(value);
    if (text != null) return text;
  }
  return fallback ?? '';
}

int? _firstInt(Map<String, dynamic> data, List<String> paths) {
  for (final path in paths) {
    final value = _int(_pathValue(data, path));
    if (value != null && value > 0) return value;
  }
  return null;
}

dynamic _pathValue(Map<String, dynamic> data, String path) {
  dynamic current = data;
  for (final part in path.split('.')) {
    if (current is Map && current.containsKey(part)) {
      current = current[part];
    } else {
      return null;
    }
  }
  return current;
}
