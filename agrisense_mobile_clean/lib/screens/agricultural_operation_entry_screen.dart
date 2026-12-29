import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/operation_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_spacing.dart';
import '../utils/json_read.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/live_server_data.dart';
import '../widgets/operations/operation_form.dart';
import '../widgets/operations/realized_operations.dart';
import '../widgets/parcel_chip.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';

enum AgriculturalOperationsHistoryMode { calendar, list }

/// Nouvelle opération, choisie dans la liste des catégories.
class AgriculturalOperationEntryScreen extends StatelessWidget {
  const AgriculturalOperationEntryScreen({
    super.key,
    required this.exploitation,
    required this.categoryTitle,
    required this.categoryKey,
  });

  final CreatedExploitation exploitation;
  final String categoryTitle;
  final String categoryKey;

  @override
  Widget build(BuildContext context) => OperationForm(
    title: 'Nouvelle opération',
    exploitation: exploitation,
    category: categoryKey,
    name: categoryTitle,
  );
}

/// Opération du planning, à enregistrer maintenant qu'elle est faite.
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
    final category =
        firstText(executionContext, const [
          'categorie_operation_reelle',
          'categorie_operation',
          'categorie',
        ]) ??
        'Autre';
    final date = readDate(
      firstText(executionContext, const [
        'date_planifiee',
        'date_planifiee_utilisateur',
        'operation.date_planifiee_utilisateur',
      ]),
    );
    return OperationForm(
      title: 'Opération réalisée',
      plannedDate: date,
      exploitation: exploitation,
      category: category,
      name:
          firstText(executionContext, const [
            'type_operation_planifiee',
            'nom_operation',
            'type_detaille',
            'operation',
            'libelle',
            'operation_planifiee.nom_operation',
          ]) ??
          category,
      plannedOperationId: firstId(executionContext, const [
        'id_operation_planifiee',
        'operation_planifiee.id_operation_planifiee',
        'operation.id_operation_planifiee',
      ]),
      parcelId: firstId(executionContext, const [
        'id_parcelle',
        'parcelle.id_parcelle',
        'operation_planifiee.id_parcelle',
        'operation.id_parcelle',
      ]),
      parcelSource: executionContext,
    );
  }
}

/// Correction d'une opération déjà enregistrée.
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
  Widget build(BuildContext context) => OperationForm(
    title: 'Modifier l’opération',
    exploitation: exploitation,
    category: readText(operation['categorie_operation']) ?? 'Autre',
    name:
        firstText(operation, const ['type_detaille', 'type_operation']) ??
        'Opération',
    parcelId: readInt(operation['id_parcelle']),
    parcelSource: operation,
    operation: operation,
  );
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
    extends State<AgriculturalOperationsHistoryScreen>
    with LiveServerData {
  final _api = OperationApi();
  final _parcelApi = ParcelleApi();
  var _loading = true;
  String? _error;
  List<Map<String, dynamic>> _operations = const [];
  List<OperationParcel> _parcels = const [];
  int? _selectedParcelId;
  late DateTime _visibleMonth;

  @override
  List<String> get serverData => const ['/operations/exploitation/'];

  @override
  Future<void> reloadQuietly() => _load();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _load();
  }

  Future<void> _load() async {
    final isFirstLoad = _operations.isEmpty;
    setState(() {
      _loading = isFirstLoad;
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
      if (isFirstLoad &&
          widget.mode == AgriculturalOperationsHistoryMode.calendar &&
          loadedOperations.isNotEmpty &&
          !_hasOperationInMonth(loadedOperations, _visibleMonth)) {
        final firstDate = readDate(loadedOperations.first['date_operation']);
        if (firstDate != null) {
          nextVisibleMonth = DateTime(firstDate.year, firstDate.month);
        }
      }
      setState(() {
        _operations = loadedOperations;
        _parcels = results[1]
            .map(OperationParcel.fromJson)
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
        _error = 'Chargement des opérations impossible.';
        _loading = false;
      });
    }
  }

  bool _hasOperationInMonth(
    List<Map<String, dynamic>> operations,
    DateTime month,
  ) {
    return operations.any((operation) {
      final date = readDate(operation['date_operation']);
      return date != null &&
          date.year == month.year &&
          date.month == month.month;
    });
  }

  List<Map<String, dynamic>> get _filteredOperations {
    if (_selectedParcelId == null) return _operations;
    return _operations
        .where((op) => readInt(op['id_parcelle']) == _selectedParcelId)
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
    final id = readInt(operation['id_operation']);
    if (id == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer cette opération ?',
      message:
          'Elle disparaîtra de l’historique et ses coûts ne seront plus comptés. Les intrants utilisés reviennent dans le stock.',
      confirmLabel: 'Supprimer',
    );
    if (confirmed != true) return;
    try {
      await _api.deleteOperation(id);
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Opération supprimée.',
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
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: isCalendar ? 'Calendrier des réalisations' : 'Historique',
            ),
            Expanded(
              child: _loading
                  ? const Padding(
                      padding: AppSpacing.page,
                      child: AgriListSkeleton(rows: 6),
                    )
                  : _error != null
                  ? AgriErrorState(message: _error!, onRetry: _load)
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
                          child: _operations.isEmpty
                              ? const EmptyState(
                                  icon: Icons.event_note_outlined,
                                  title: 'Aucune opération réalisée',
                                  subtitle:
                                      'Les opérations enregistrées apparaîtront ici.',
                                )
                              : isCalendar
                              ? OperationCalendar(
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
                              : _filteredOperations.isEmpty
                              ? const EmptyState(
                                  icon: Icons.event_note_outlined,
                                  title: 'Aucune opération sur cette parcelle',
                                  subtitle:
                                      'Choisissez une autre parcelle pour voir son historique.',
                                )
                              : OperationHistoryList(
                                  operations: _filteredOperations,
                                  onEdit: _editOperation,
                                  onDelete: _deleteOperation,
                                ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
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

  final List<OperationParcel> parcels;
  final int? selectedParcelId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Row(
        children: [
          ParcelChip.all(
            selected: selectedParcelId == null,
            onTap: () => onChanged(null),
          ),
          for (final parcel in parcels) ...[
            const SizedBox(width: 8),
            ParcelChip(
              leading: ParcelThumbnail(
                parcelId: parcel.id,
                parcelName: parcel.name,
                size: 26,
              ),
              label: parcel.name,
              selected: selectedParcelId == parcel.id,
              onTap: () => onChanged(parcel.id),
            ),
          ],
        ],
      ),
    );
  }
}
