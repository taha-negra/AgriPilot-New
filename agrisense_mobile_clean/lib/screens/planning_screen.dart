import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../domain/planning_operation_advisory.dart';
import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../services/parcelle_api.dart';
import '../services/planning_api.dart';
import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/planning/planning_summary_line.dart';
import '../widgets/planning/saved_calendar_loading_card.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/bottom_sheet_handle.dart';
import '../widgets/profile_icon_button.dart';
import '../widgets/smart_selection_sheet.dart';
import 'agricultural_operation_entry_screen.dart';
import 'profile_screen.dart';

enum _PlanningCancelChoice { postpone, remove }

class PlanningScreen extends StatefulWidget {
  const PlanningScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.initialParcelId,
    this.initialPlannedOperationId,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final int? initialParcelId;
  final int? initialPlannedOperationId;

  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen> {
  final _parcelleApi = ParcelleApi();
  final _planningApi = PlanningApi();

  late AppUser _currentUser;
  var _isLoading = true;
  var _isCheckingSavedCalendar = false;
  var _isDeletingSavedCalendar = false;
  String? _error;
  var _parcels = <_PlanningParcel>[];
  final _savedOperationCounts = <int, int>{};
  final _nextSavedOperations = <int, _PlanningOperation?>{};
  final _activeGeneratedPlans = <int, Map<String, dynamic>>{};
  var _selectedParcelIndex = 0;
  var _startDate = DateTime.now();

  _PlanningParcel? get _selectedParcel {
    if (_parcels.isEmpty) return null;
    final index = _selectedParcelIndex.clamp(0, _parcels.length - 1);
    return _parcels[index];
  }

  _PlanningTemplate? get _selectedTemplate {
    final culture = _selectedParcel?.culture;
    if (culture == null || culture.trim().isEmpty) return null;
    return _templateForCulture(culture);
  }

  bool get _hasSavedCalendar {
    final parcel = _selectedParcel;
    if (parcel == null) return false;
    return _activeGeneratedPlans.containsKey(parcel.id);
  }

  _PlanningOperation? get _nextSavedOperation {
    final parcel = _selectedParcel;
    if (parcel == null) return null;
    return _nextSavedOperations[parcel.id];
  }

  int get _savedOperationCount {
    final parcel = _selectedParcel;
    if (parcel == null) return 0;
    return _savedOperationCounts[parcel.id] ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadParcels();
  }

  Future<void> _loadParcels() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final rows = await _parcelleApi.findByExploitation(
        widget.exploitation.id,
      );
      final parcels = rows.map(_PlanningParcel.fromBackend).toList();
      final requestedParcelId = widget.initialParcelId;
      final initialIndex = requestedParcelId == null
          ? 0
          : parcels.indexWhere((parcel) => parcel.id == requestedParcelId);
      final selectedIndex = initialIndex < 0 ? 0 : initialIndex;
      if (!mounted) return;
      setState(() {
        _parcels = parcels;
        _selectedParcelIndex = selectedIndex;
        _resetStartDate();
        _isLoading = false;
      });
      if (parcels.isNotEmpty) {
        final selectedParcel = parcels[selectedIndex];
        await _loadSavedCalendarState(selectedParcel);
        if (!mounted) return;
        final plannedOperationId = widget.initialPlannedOperationId;
        if (plannedOperationId != null && plannedOperationId > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            unawaited(
              _openSavedCalendar(initialPlannedOperationId: plannedOperationId),
            );
          });
        }
      }
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la planification impossible';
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

  void _resetStartDate() {
    _startDate = _todayDate();
  }

  void _selectParcel(int index) {
    final parcel = _parcels[index];
    setState(() {
      _selectedParcelIndex = index;
      _resetStartDate();
    });
    unawaited(_loadSavedCalendarState(parcel));
  }

  Future<void> _loadSavedCalendarState(_PlanningParcel parcel) async {
    setState(() => _isCheckingSavedCalendar = true);
    try {
      final generatedPlan = await _planningApi.findActiveGeneratedPlanByParcel(
        parcel.id,
      );
      if (generatedPlan != null) {
        final operations = _generatedOperationsFromPlan(generatedPlan, parcel)
          ..sort(_sortOperation);
        final nextOperation = _nearestOperation(operations);
        if (!mounted) return;
        setState(() {
          _activeGeneratedPlans[parcel.id] = generatedPlan;
          _savedOperationCounts[parcel.id] = operations.length;
          _nextSavedOperations[parcel.id] = nextOperation;
          _isCheckingSavedCalendar = false;
        });
        return;
      }
      _activeGeneratedPlans.remove(parcel.id);
      if (!mounted) return;
      setState(() {
        _activeGeneratedPlans.remove(parcel.id);
        _savedOperationCounts[parcel.id] = 0;
        _nextSavedOperations[parcel.id] = null;
        _isCheckingSavedCalendar = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeGeneratedPlans.remove(parcel.id);
        _savedOperationCounts[parcel.id] = 0;
        _nextSavedOperations[parcel.id] = null;
        _isCheckingSavedCalendar = false;
      });
    }
  }

  Future<void> _pickStartDate() async {
    final today = _todayDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(2035),
      helpText: 'Choisir la date de départ',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null || !mounted) return;
    if (_supportsGeneratedPlanning(_selectedParcel?.culture)) {
      setState(() {
        _startDate = picked;
      });
      return;
    }
    final template = _selectedTemplate;
    if (template != null) {
      final resolved = await _resolveStartDateChoice(
        template: template,
        requestedDate: picked,
        option: _mainValidationOptionForTemplate(template),
      );
      if (resolved == null || !mounted) return;
      setState(() {
        _startDate = resolved;
      });
      _showPreStartOperationMessage(
        _preStartOperationSummary(template, resolved),
        template.startLabel,
      );
      return;
    }
    setState(() {
      _startDate = picked;
    });
  }

  _PlanningOperation? _nearestOperation(List<_PlanningOperation> operations) {
    if (operations.isEmpty) return null;
    final today = _todayDate();
    final active = operations.where((operation) {
      final window = _operationExecutionWindow(operation);
      return window != null && window.contains(today);
    }).toList();
    if (active.isNotEmpty) {
      active.sort((a, b) {
        final aWindow = _operationExecutionWindow(a);
        final bWindow = _operationExecutionWindow(b);
        final byEnd = (aWindow?.endDate ?? a.startDate).compareTo(
          bWindow?.endDate ?? b.startDate,
        );
        return byEnd == 0 ? _sortOperation(a, b) : byEnd;
      });
      return active.first;
    }
    final upcoming = operations.where((operation) {
      return !DateUtils.dateOnly(operation.startDate).isBefore(today);
    }).toList();
    if (upcoming.isNotEmpty) return upcoming.first;
    return operations.last;
  }

  bool _ensureStartDateIsNotPast() {
    if (!DateUtils.dateOnly(_startDate).isBefore(_todayDate())) return true;
    _showMessage(
      "Cette date est déjà passée. Choisissez aujourd’hui ou une date future pour obtenir un calendrier exécutable.",
    );
    setState(_resetStartDate);
    return false;
  }

  void _showOptimalDateSuggestion() {
    final template = _selectedTemplate;
    if (template == null) return;

    final suggestedDate = _suggestedStartDate(template);
    final window = _optimalWindowForStart(template, suggestedDate);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Date conseillée',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                _SuggestionLine(
                  icon: Icons.event_available_outlined,
                  label: template.startLabel,
                  value: _formatDate(suggestedDate),
                ),
                const SizedBox(height: 10),
                _SuggestionLine(
                  icon: Icons.date_range_outlined,
                  label: 'Période conseillée',
                  value: window,
                ),
                const SizedBox(height: 10),
                const Text(
                  "Vous pouvez utiliser cette date ou garder votre choix si vous etes sur de votre calendrier.",
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: Navigator.of(sheetContext).pop,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                          side: const BorderSide(color: AppColors.fieldBorder),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: const Text('Garder ma date'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          setState(() => _startDate = suggestedDate);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: const Text('Utiliser'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showGeneratedOptimalDateSuggestion() {
    unawaited(_showGeneratedOptimalDateSuggestionAsync());
  }

  Future<void> _showGeneratedOptimalDateSuggestionAsync() async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    final squashSubtype = await _askSquashSubtypeIfNeeded(parcel);
    if (!mounted) return;

    try {
      final suggestion = await _planningApi.suggestOptimalStartDate(
        parcelId: parcel.id,
        j0Date: _apiDate(_startDate),
        squashSubtype: squashSubtype,
      );
      if (!mounted) return;
      final suggestedDate = _parseDate(suggestion['date_optimale_suggeree']);
      final respectsCriteria = suggestion['respecte_criteres'] == true;
      final period = _cleanText(suggestion['periode_conseillee']);
      final message = _cleanText(suggestion['message']);

      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Date optimale proposée',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SuggestionLine(
                    icon: Icons.event_available_outlined,
                    label: _j0LabelForCulture(parcel.culture),
                    value: _formatDate(suggestedDate),
                  ),
                  const SizedBox(height: 10),
                  _SuggestionLine(
                    icon: Icons.verified_outlined,
                    label: 'Critères',
                    value: respectsCriteria
                        ? 'Période optimale et préparations faisables'
                        : 'Meilleure date calculée avec les données disponibles',
                  ),
                  if (period.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _SuggestionLine(
                      icon: Icons.date_range_outlined,
                      label: 'Période conseillée',
                      value: period,
                    ),
                  ],
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      message,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: Navigator.of(sheetContext).pop,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(
                              color: AppColors.fieldBorder,
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text('Garder ma date'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            setState(() => _startDate = suggestedDate);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text('Utiliser'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    } on PlanningApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Calcul de la date optimale impossible.');
    }
  }

  void _proposeItinerary() {
    unawaited(_proposeItineraryAsync());
  }

  Future<void> _proposeGeneratedItinerary(_PlanningParcel parcel) async {
    final situation = await _askCultureSituation();
    if (situation == null || !mounted) return;
    final squashSubtype = await _askSquashSubtypeIfNeeded(parcel);
    if (!mounted) return;

    try {
      var plan = await _planningApi.generateTechnicalPlan(
        parcelId: parcel.id,
        j0Date: _apiDate(_startDate),
        situationCulture: situation,
        squashSubtype: squashSubtype,
        preview: true,
      );
      plan =
          await _resolveGeneratedDateChoice(
            plan: plan,
            parcel: parcel,
            situation: situation,
            squashSubtype: squashSubtype,
          ) ??
          <String, dynamic>{};
      if (plan.isEmpty || !mounted) return;

      final operations = _generatedOperationsFromPlan(plan, parcel)
        ..sort(_sortOperation);
      final stages = _generatedStagesFromPlan(plan);
      await _openCalendarEditor(
        initialOperations: operations,
        customMode: false,
        stages: stages,
        generatedPlanId: null,
        generatedPlan: plan,
        previewMode: true,
      );
    } on PlanningApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Génération du calendrier impossible.');
    }
  }

  Future<String?> _askCultureSituation() {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Situation de la culture',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _ProposalActionTile(
                  icon: Icons.check_circle_outline,
                  title: 'Oui, elle est déjà au champ',
                  subtitle:
                      'La date J0 correspond à la mise en place réelle déjà faite.',
                  onTap: () =>
                      Navigator.of(sheetContext).pop('deja_mise_en_place'),
                ),
                const SizedBox(height: 10),
                _ProposalActionTile(
                  icon: Icons.event_available_outlined,
                  title: 'Non, je planifie une future mise en place',
                  subtitle:
                      'AgriPilot préparera le calendrier à partir de la date choisie.',
                  onTap: () => Navigator.of(sheetContext).pop('a_planifier'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<String?> _askSquashSubtypeIfNeeded(_PlanningParcel parcel) {
    if (!_isSquashCulture(parcel.culture)) return Future.value(null);
    final variety = _normalize(parcel.variety ?? '');
    if (variety.contains('courgette')) return Future.value('courgette');
    if (variety.contains('potiron') || variety.contains('citrouille')) {
      return Future.value('potiron_citrouille');
    }

    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Type de courge',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                _ProposalActionTile(
                  icon: Icons.eco_outlined,
                  title: 'Courgette',
                  subtitle: 'Cycle plus court, récoltes rapprochées.',
                  onTap: () => Navigator.of(sheetContext).pop('courgette'),
                ),
                const SizedBox(height: 10),
                _ProposalActionTile(
                  icon: Icons.agriculture_outlined,
                  title: 'Potiron / citrouille',
                  subtitle: 'Cycle plus long, récolte à pleine maturité.',
                  onTap: () =>
                      Navigator.of(sheetContext).pop('potiron_citrouille'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _resolveGeneratedDateChoice({
    required Map<String, dynamic> plan,
    required _PlanningParcel parcel,
    required String situation,
    required String? squashSubtype,
  }) async {
    var resolvedPlan = plan;

    if (resolvedPlan['j0_dans_fenetre_optimale'] == true) {
      if (!_hasPastGeneratedTasks(resolvedPlan)) {
        _showMessage(
          resolvedPlan['message_validation'] as String? ??
              'Cette date se situe dans une période recommandée.',
        );
      }
    } else {
      final suggested = _parseDate(resolvedPlan['date_optimale_suggeree']);
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Date hors période recommandée'),
            content: Text(
              "${resolvedPlan['message_validation'] ?? 'La date choisie est hors fenêtre recommandée.'}\n\nDate optimale acceptable : ${_formatDate(suggested)}. Cette date respecte la période agronomique et laisse le temps aux tâches préparatoires.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('edit'),
                child: const Text('Modifier ma date'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('continue'),
                child: const Text('Continuer avec ma date'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop('suggested'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                ),
                child: const Text('Utiliser la date optimale'),
              ),
            ],
          );
        },
      );

      final planId = int.tryParse('${resolvedPlan['id_plan'] ?? ''}');
      if (choice == 'edit') {
        if (planId != null) {
          await _planningApi.deletePlan(planId);
        }
        _showMessage('Choisissez une autre date, puis relancez la suggestion.');
        return null;
      }

      if (choice == 'suggested') {
        final generated = await _planningApi.generateTechnicalPlan(
          parcelId: parcel.id,
          j0Date: _apiDate(suggested),
          situationCulture: situation,
          squashSubtype: squashSubtype,
          preview: true,
        );
        if (planId != null) {
          await _planningApi.deletePlan(planId);
        }
        setState(() => _startDate = suggested);
        resolvedPlan = generated;
      } else if (choice != 'continue') {
        if (planId != null) {
          await _planningApi.deletePlan(planId);
        }
        return null;
      }
    }

    return _resolvePastGeneratedTaskChoice(
      plan: resolvedPlan,
      parcel: parcel,
      situation: situation,
      squashSubtype: squashSubtype,
    );
  }

  bool _hasPastGeneratedTasks(Map<String, dynamic> plan) {
    final count =
        int.tryParse('${plan['taches_avant_aujourdhui_count'] ?? 0}') ?? 0;
    return count > 0;
  }

  Future<Map<String, dynamic>?> _resolvePastGeneratedTaskChoice({
    required Map<String, dynamic> plan,
    required _PlanningParcel parcel,
    required String situation,
    required String? squashSubtype,
  }) async {
    final count =
        int.tryParse('${plan['taches_avant_aujourdhui_count'] ?? 0}') ?? 0;
    final suggestedText = _cleanText(
      plan['date_suggeree_taches_avant_aujourdhui'],
    );
    if (count <= 0 || suggestedText.isEmpty) return plan;

    final optimalText = _cleanText(plan['date_optimale_acceptable_suggeree']);
    final hasOptimalDate = optimalText.isNotEmpty;
    final suggested = _parseDate(hasOptimalDate ? optimalText : suggestedText);
    final examplesValue = plan['exemples_taches_avant_aujourdhui'];
    // On liste TOUTES les taches concernees (pas seulement 3) pour donner
    // a l'utilisateur une visibilite complete sur ce qu'il a manque.
    final overdueTasks = examplesValue is List
        ? examplesValue
              .map((value) => _cleanText(value))
              .where((value) => value.isNotEmpty)
              .toList()
        : <String>[];

    final pluralS = count > 1 ? 's' : '';
    final verb = count > 1 ? 'ont dépassé' : 'a dépassé';
    final headline =
        '$count tâche$pluralS planifiée$pluralS $verb leur date prévue.';

    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Tâches déjà dépassées'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(headline),
                if (overdueTasks.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Tâches concernées :',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  for (final task in overdueTasks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '• ',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                          Expanded(child: Text(task)),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Vous pouvez continuer si ces tâches ont déjà été réalisée${count > 1 ? 's' : ''}, utiliser une date optimale acceptable, ou modifier votre date.',
                ),
                const SizedBox(height: 8),
                Text(
                  'Date optimale acceptable : ${_formatDate(suggested)}.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('edit'),
              child: const Text('Modifier ma date'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('continue'),
              child: const Text('Continuer avec ma date'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('suggested'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              child: Text(
                hasOptimalDate
                    ? 'Utiliser la date optimale'
                    : 'Utiliser la date suggérée',
              ),
            ),
          ],
        );
      },
    );

    final planId = int.tryParse('${plan['id_plan'] ?? ''}');
    if (choice == 'continue') return plan;

    if (choice == 'edit') {
      if (planId != null) {
        await _planningApi.deletePlan(planId);
      }
      _showMessage('Choisissez une autre date, puis relancez la suggestion.');
      return null;
    }

    if (choice == 'suggested') {
      final generated = await _planningApi.generateTechnicalPlan(
        parcelId: parcel.id,
        j0Date: _apiDate(suggested),
        situationCulture: situation,
        squashSubtype: squashSubtype,
        preview: true,
      );
      if (planId != null) {
        await _planningApi.deletePlan(planId);
      }
      setState(() => _startDate = suggested);
      return generated;
    }

    if (planId != null) {
      await _planningApi.deletePlan(planId);
    }
    return null;
  }

  // ignore: unused_element
  Future<Map<String, dynamic>?> _resolveGeneratedDateChoiceLegacy({
    required Map<String, dynamic> plan,
    required _PlanningParcel parcel,
    required String situation,
    required String? squashSubtype,
  }) async {
    if (plan['j0_dans_fenetre_optimale'] == true) {
      _showMessage(
        plan['message_validation'] as String? ??
            'Cette date se situe dans une période recommandée.',
      );
      return plan;
    }

    final suggested = _parseDate(plan['date_optimale_suggeree']);
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Date hors période recommandée'),
          content: Text(
            '${plan['message_validation'] ?? 'La date choisie est hors fenêtre recommandée.'}\n\nSuggestion : une date plus favorable serait le ${_formatDate(suggested)}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('edit'),
              child: const Text('Modifier ma date'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('continue'),
              child: const Text('Continuer avec ma date'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('suggested'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              child: const Text('Utiliser la date suggérée'),
            ),
          ],
        );
      },
    );

    if (choice == 'continue') return plan;

    final planId = int.tryParse('${plan['id_plan'] ?? ''}');
    if (choice == 'edit') {
      if (planId != null) {
        await _planningApi.deletePlan(planId);
      }
      _showMessage('Choisissez une autre date, puis relancez la suggestion.');
      return null;
    }

    if (choice == 'suggested') {
      final generated = await _planningApi.generateTechnicalPlan(
        parcelId: parcel.id,
        j0Date: _apiDate(suggested),
        situationCulture: situation,
        squashSubtype: squashSubtype,
        preview: true,
      );
      if (planId != null) {
        await _planningApi.deletePlan(planId);
      }
      setState(() => _startDate = suggested);
      return generated;
    }

    if (planId != null) {
      await _planningApi.deletePlan(planId);
    }
    return null;
  }

  Future<void> _proposeItineraryAsync() async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    final culture = parcel.culture?.trim();
    if (culture == null || culture.isEmpty) {
      _showMessage(
        'Ajoutez d’abord la culture de cette parcelle dans ses détails.',
      );
      return;
    }

    if (_supportsGeneratedPlanning(culture)) {
      await _proposeGeneratedItinerary(parcel);
      return;
    }

    final template = _selectedTemplate;
    if (template == null) {
      _showMessage(
        "Désolé, l’itinéraire de cette culture sera ajouté prochainement.",
      );
      return;
    }
    if (!_ensureStartDateIsNotPast()) return;

    final extraChoice = await _showProposalOptions(parcel, template);
    if (extraChoice == null || !mounted) return;
    final resolvedStartDate = await _resolveStartDateChoice(
      template: template,
      requestedDate: _startDate,
      option: extraChoice,
    );
    if (resolvedStartDate == null || !mounted) return;
    if (!DateUtils.isSameDay(resolvedStartDate, _startDate)) {
      setState(() => _startDate = resolvedStartDate);
    }

    final operations = template.build(resolvedStartDate);
    final preStartSummary = _preStartOperationSummary(
      template,
      resolvedStartDate,
      operations: operations,
    );
    _showPreStartOperationMessage(preStartSummary, template.startLabel);
    unawaited(
      _openCalendarEditor(
        initialOperations: operations,
        customMode: false,
        stages: template.buildStages(resolvedStartDate),
      ),
    );
  }

  Future<String?> _showProposalOptions(
    _PlanningParcel parcel,
    _PlanningTemplate template,
  ) async {
    var extraChoice = template.defaultExtraChoice;
    final preStartSummary = _preStartOperationSummary(template, _startDate);
    if (template.extraQuestion == null) {
      final option = extraChoice ?? '';
      final validation = _validateStartDate(
        template: template,
        startDate: _startDate,
        option: option,
      );
      if (!validation.isValid) {
        final resolved = await _resolveStartDateChoice(
          template: template,
          requestedDate: _startDate,
          option: option,
        );
        if (resolved == null || !mounted) return null;
        setState(() => _startDate = resolved);
      }
      return option;
    }

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final validation = _validateStartDate(
              template: template,
              startDate: _startDate,
              option: extraChoice,
            );
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  18 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const BottomSheetHandle(),
                      Text(
                        'Proposer un itinéraire',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ProposalParcelSummary(parcel: parcel),
                      const SizedBox(height: 14),
                      _ProposalChoiceCard(
                        title: 'Date choisie',
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.event_available_outlined,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${template.startLabel} : ${_formatDate(_startDate)}',
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (preStartSummary.hasOperations)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              child: _PreStartOperationNoticeCard(
                                summary: preStartSummary,
                                startLabel: template.startLabel,
                                compact: true,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _ProposalChoiceCard(
                        title: template.extraQuestion!,
                        children: [
                          for (final option in template.extraOptions)
                            _ProposalOptionTile<String>(
                              value: option,
                              selectedValue: extraChoice,
                              label: option,
                              onSelected: (value) {
                                setSheetState(() => extraChoice = value);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _StartDateValidationNoticeCard(validation: validation),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop(extraChoice ?? '');
                        },
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: const Text('Créer le calendrier'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size.fromHeight(50),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _createCustomItinerary() {
    unawaited(_createCustomItineraryAsync());
  }

  Future<void> _createCustomItineraryAsync() async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    if (_supportsGeneratedPlanning(parcel.culture)) {
      try {
        final plan = await _planningApi.createManualPlanning(
          parcelId: parcel.id,
        );
        if (!mounted) return;
        await _openCalendarEditor(
          initialOperations: const <_PlanningOperation>[],
          customMode: true,
          generatedPlanId: int.tryParse('${plan['id_plan'] ?? ''}'),
          generatedPlan: plan,
        );
      } on PlanningApiException catch (error) {
        _showMessage(error.message);
      } catch (_) {
        _showMessage('Création du planning manuel impossible.');
      }
      return;
    }
    final template = _selectedTemplate;
    if (template != null) {
      final resolvedStartDate = await _resolveStartDateChoice(
        template: template,
        requestedDate: _startDate,
        option: _mainValidationOptionForTemplate(template),
      );
      if (resolvedStartDate == null || !mounted) return;
      if (!DateUtils.isSameDay(resolvedStartDate, _startDate)) {
        setState(() => _startDate = resolvedStartDate);
      }
    }
    unawaited(
      _openCalendarEditor(
        initialOperations: const <_PlanningOperation>[],
        customMode: true,
      ),
    );
  }

  Future<void> _deleteSavedCalendar() async {
    final parcel = _selectedParcel;
    if (parcel == null || _isDeletingSavedCalendar) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Supprimer le calendrier ?'),
          content: Text(
            "Toutes les opérations enregistrées pour ${parcel.name} seront supprimées. Cette action ne modifie pas les détails de la parcelle.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.white,
              ),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingSavedCalendar = true);
    try {
      final generatedPlan = _activeGeneratedPlans[parcel.id];
      final generatedPlanId = int.tryParse(
        '${generatedPlan?['id_plan'] ?? ''}',
      );
      if (generatedPlanId != null) {
        await _planningApi.deletePlan(generatedPlanId);
        if (!mounted) return;
        setState(() {
          _activeGeneratedPlans.remove(parcel.id);
          _savedOperationCounts[parcel.id] = 0;
          _nextSavedOperations[parcel.id] = null;
          _isDeletingSavedCalendar = false;
        });
        _showMessage('Calendrier supprimé.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _savedOperationCounts[parcel.id] = 0;
        _nextSavedOperations[parcel.id] = null;
        _isDeletingSavedCalendar = false;
      });
      _showMessage('Calendrier supprime.');
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _isDeletingSavedCalendar = false);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDeletingSavedCalendar = false);
      _showMessage('Suppression du calendrier impossible.');
    }
  }

  Future<void> _openSavedCalendar({int? initialPlannedOperationId}) async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    final generatedPlan = _activeGeneratedPlans[parcel.id];
    if (generatedPlan != null) {
      await _openCalendarEditor(
        initialOperations: _generatedOperationsFromPlan(generatedPlan, parcel),
        customMode: false,
        stages: _generatedStagesFromPlan(generatedPlan),
        generatedPlanId: int.tryParse('${generatedPlan['id_plan'] ?? ''}'),
        generatedPlan: generatedPlan,
        initialPlannedOperationId: initialPlannedOperationId,
      );
      return;
    }
    _showMessage(
      'Aucun calendrier de planification actif pour cette parcelle.',
    );
  }

  Future<void> _openCalendarEditor({
    required List<_PlanningOperation> initialOperations,
    required bool customMode,
    bool loadSavedOperations = false,
    List<_CropStage> stages = const [],
    int? generatedPlanId,
    Map<String, dynamic>? generatedPlan,
    bool previewMode = false,
    int? initialPlannedOperationId,
  }) async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PlanningCalendarEditorScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          parcel: parcel,
          startDate: _startDate,
          startLabel: _selectedTemplate?.startLabel ?? 'Date de départ',
          initialOperations: initialOperations,
          customMode: customMode,
          loadSavedOperations: loadSavedOperations,
          generatedPlanId: generatedPlanId,
          generatedPlan: generatedPlan,
          previewMode: previewMode,
          initialPlannedOperationId: initialPlannedOperationId,
          stages: stages.isNotEmpty
              ? stages
              : _stagesForCalendar(
                  parcel: parcel,
                  operations: initialOperations,
                  fallbackStart: _startDate,
                ),
        ),
      ),
    );
    if (saved == true && mounted) {
      unawaited(_loadSavedCalendarState(parcel));
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  void _showPreStartOperationMessage(
    _PreStartOperationSummary summary,
    String startLabel,
  ) {
    if (!summary.hasOperations) return;
    _showMessage(_preStartOperationSnackMessage(summary, startLabel));
  }

  Future<DateTime?> _resolveStartDateChoice({
    required _PlanningTemplate template,
    required DateTime requestedDate,
    required String? option,
  }) async {
    final validation = _validateStartDate(
      template: template,
      startDate: requestedDate,
      option: option,
    );
    if (validation.isValid) return DateUtils.dateOnly(requestedDate);

    final suggested = validation.suggestedDate;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Date à ajuster'),
          content: Text(
            suggested == null
                ? validation.message
                : '${validation.message}\n\nDate proposée la plus proche : ${_formatDate(suggested)}.\nSi vous acceptez, AgriPilot recalculera toutes les opérations et les stades à partir de cette date.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Choisir une autre date'),
            ),
            if (suggested != null)
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                ),
                child: const Text('Utiliser la date proposée'),
              ),
          ],
        );
      },
    );

    if (accepted == true && suggested != null) {
      _showMessage(
        "Date mise à jour : ${_formatDate(suggested)}. Le calendrier sera recalculé avec des dates cohérentes.",
      );
      return suggested;
    }
    _showMessage(
      'Aucun calendrier généré. Choisissez une date compatible avec la période de culture.',
    );
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selectedParcel = _selectedParcel;
    final template = _supportsGeneratedPlanning(selectedParcel?.culture)
        ? null
        : _selectedTemplate;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Planification',
                  fontSize: 24,
                  trailing: IconButton(
                    tooltip: 'Profil',
                    onPressed: _openProfile,
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadParcels,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                      children: [
                        if (_isLoading)
                          const _PlanningLoader()
                        else if (_error != null)
                          _PlanningError(
                            message: _error!,
                            onRetry: _loadParcels,
                          )
                        else if (_parcels.isEmpty)
                          const _EmptyPlanningState()
                        else ...[
                          const Text(
                            'Itinéraire technique',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text('Choix de la parcelle', style: _labelStyle),
                          const SizedBox(height: 7),
                          _ParcelDropdown(
                            parcels: _parcels,
                            selectedIndex: _selectedParcelIndex,
                            onChanged: _selectParcel,
                          ),
                          const SizedBox(height: 14),
                          if (selectedParcel != null)
                            _ParcelCultureSummary(parcel: selectedParcel),
                          const SizedBox(height: 14),
                          if (_isCheckingSavedCalendar)
                            const SavedCalendarLoadingCard()
                          else if (_hasSavedCalendar && selectedParcel != null)
                            _SavedCalendarOverview(
                              parcel: selectedParcel,
                              operationCount: _savedOperationCount,
                              nextOperation: _nextSavedOperation,
                              deleting: _isDeletingSavedCalendar,
                              onOpenCalendar: _openSavedCalendar,
                              onDeleteCalendar: _deleteSavedCalendar,
                            )
                          else ...[
                            _StartDateCard(
                              startLabel:
                                  template?.startLabel ?? 'Date de départ',
                              startDate: _startDate,
                              assessment: _dateSuitability(
                                template,
                                _startDate,
                                option: template == null
                                    ? null
                                    : _mainValidationOptionForTemplate(
                                        template,
                                      ),
                              ),
                              preStartSummary: template == null
                                  ? null
                                  : _preStartOperationSummary(
                                      template,
                                      _startDate,
                                    ),
                              onPick: _pickStartDate,
                              onShowSuggestion: template == null
                                  ? (_supportsGeneratedPlanning(
                                          selectedParcel?.culture,
                                        )
                                        ? _showGeneratedOptimalDateSuggestion
                                        : null)
                                  : _showOptimalDateSuggestion,
                            ),
                            const SizedBox(height: 14),
                            if (template != null)
                              _TemplateSummary(
                                template: template,
                                startDate: _startDate,
                              )
                            else if (_supportsGeneratedPlanning(
                              selectedParcel?.culture,
                            ))
                              _GeneratedPlanningSummary(
                                parcel: selectedParcel!,
                                startDate: _startDate,
                              )
                            else if (selectedParcel?.culture
                                    ?.trim()
                                    .isNotEmpty ??
                                false)
                              _UnsupportedCultureNotice(
                                culture: selectedParcel!.culture!,
                              )
                            else
                              const _MissingCultureNotice(),
                            const SizedBox(height: 16),
                            _ActionButtons(
                              onPropose: _proposeItinerary,
                              onCreate: _createCustomItinerary,
                            ),
                          ],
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

class _PlanningCalendarEditorScreen extends StatefulWidget {
  const _PlanningCalendarEditorScreen({
    required this.user,
    required this.exploitation,
    required this.parcel,
    required this.startDate,
    required this.startLabel,
    required this.initialOperations,
    required this.customMode,
    required this.loadSavedOperations,
    required this.generatedPlanId,
    required this.generatedPlan,
    required this.previewMode,
    required this.initialPlannedOperationId,
    required this.stages,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final _PlanningParcel parcel;
  final DateTime startDate;
  final String startLabel;
  final List<_PlanningOperation> initialOperations;
  final bool customMode;
  final bool loadSavedOperations;
  final int? generatedPlanId;
  final Map<String, dynamic>? generatedPlan;
  final bool previewMode;
  final int? initialPlannedOperationId;
  final List<_CropStage> stages;

  @override
  State<_PlanningCalendarEditorScreen> createState() {
    return _PlanningCalendarEditorScreenState();
  }
}

class _PlanningCalendarEditorScreenState
    extends State<_PlanningCalendarEditorScreen> {
  final _planningApi = PlanningApi();
  final _operationApi = OperationApi();

  late List<_PlanningOperation> _operations;
  late DateTime _calendarMonth;
  late List<_CropStage> _stages;
  var _view = _CalendarView.operations;
  final _isLoading = false;
  var _isDeletingCalendar = false;
  var _isSavingCalendar = false;
  var _savedOnce = false;
  int? _generatedPlanId;
  Map<String, dynamic>? _generatedPlan;

  bool get _isPreviewUnsaved {
    return widget.previewMode && _generatedPlanId == null && !_savedOnce;
  }

  bool get _showJ0OutsideOptimalNotice {
    final value = _generatedPlan?['j0_dans_fenetre_optimale'];
    if (value == false) return true;
    return _cleanText(value).toLowerCase() == 'false';
  }

  String? get _j0SuggestedDateLabel {
    final raw = _cleanText(_generatedPlan?['date_optimale_suggeree']);
    if (raw.isEmpty) return null;
    return _formatDate(_parseDate(raw));
  }

  _PlanningOperation? get _nextOperation {
    final pendingOperations = _operations
        .where((operation) => !operation.isExecuted)
        .toList();
    if (pendingOperations.isEmpty) return null;
    final today = _todayDate();
    final upcoming = pendingOperations.where((operation) {
      return !DateUtils.dateOnly(operation.startDate).isBefore(today);
    }).toList();
    if (upcoming.isNotEmpty) return upcoming.first;
    return pendingOperations.last;
  }

  List<_PlanningOperation> get _activeOptimalOperations {
    final today = _todayDate();
    final active = _operations.where((operation) {
      if (operation.isExecuted) return false;
      final window = _operationExecutionWindow(operation);
      return window != null && window.contains(today);
    }).toList();
    active.sort((a, b) {
      final aWindow = _operationExecutionWindow(a);
      final bWindow = _operationExecutionWindow(b);
      final byEnd = (aWindow?.endDate ?? a.startDate).compareTo(
        bWindow?.endDate ?? b.startDate,
      );
      return byEnd == 0 ? _sortOperation(a, b) : byEnd;
    });
    return active;
  }

  _PlanningOperation? get _nextOperationAfterActiveWindow {
    final today = _todayDate();
    final activeIds = _activeOptimalOperations.map((item) => item.id).toSet();
    final upcoming = _operations.where((operation) {
      return !operation.isExecuted &&
          !activeIds.contains(operation.id) &&
          !DateUtils.dateOnly(operation.startDate).isBefore(today);
    }).toList();
    if (upcoming.isNotEmpty) return upcoming.first;
    return null;
  }

  DateTime get _operationPickerFirstDate {
    final startLeadDate = DateUtils.dateOnly(
      widget.startDate.subtract(const Duration(days: 180)),
    );
    if (_operations.isEmpty) return startLeadDate;
    final earliestOperation = _operations
        .map((operation) => DateUtils.dateOnly(operation.startDate))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return earliestOperation.isBefore(startLeadDate)
        ? earliestOperation
        : startLeadDate;
  }

  @override
  void initState() {
    super.initState();
    _operations = [...widget.initialOperations]..sort(_sortOperation);
    _stages = [...widget.stages]..sort(_sortStage);
    _generatedPlanId = widget.generatedPlanId;
    _generatedPlan = widget.generatedPlan;
    _savedOnce = _generatedPlanId != null;
    final firstDate = _operations.isEmpty
        ? widget.startDate
        : _operations.first.startDate;
    _calendarMonth = DateTime(firstDate.year, firstDate.month);
    final plannedOperationId = widget.initialPlannedOperationId;
    if (plannedOperationId != null && plannedOperationId > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final operation = _operations.cast<_PlanningOperation?>().firstWhere(
          (item) => item?.backendPlannedOperationId == plannedOperationId,
          orElse: () => null,
        );
        if (operation == null) return;
        setState(() {
          _view = _CalendarView.operations;
          _calendarMonth = DateTime(
            operation.startDate.year,
            operation.startDate.month,
          );
        });
        unawaited(_openOperationEditor(existing: operation));
      });
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  bool _dateOutsideRecommendedWindow(
    DateTime date,
    _PlanningOperation operation,
  ) {
    final start = operation.recommendedStartDate;
    final end = operation.recommendedEndDate;
    if (start == null || end == null) return false;
    final day = DateUtils.dateOnly(date);
    return day.isBefore(start) || day.isAfter(end);
  }

  Future<bool?> _confirmOutsideRecommendedWindow(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Date hors fenêtre recommandée'),
          content: const Text(
            'La date choisie est en dehors de la fenêtre recommandée pour cette opération, calculée par rapport à votre date de mise en place de la culture.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Revenir à la date suggérée'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              child: const Text('Conserver cette date'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openOperationEditor({
    _PlanningOperation? existing,
    DateTime? initialDate,
  }) async {
    if (existing?.isExecuted == true) {
      _showMessage(
        "Cette opération est déjà réalisée. Ses dates ne peuvent plus être modifiées.",
      );
      return;
    }
    Map<String, dynamic>? suggestedOperation;
    if (existing == null && _generatedPlanId != null) {
      suggestedOperation = await _selectOperationSuggestion();
      if (suggestedOperation == null || !mounted) return;
    }
    var pickedStart = existing?.startDate ?? initialDate ?? widget.startDate;
    final selectedOperationCode = _cleanText(
      suggestedOperation?['operation_code'],
    );
    final selectedCategory = _cleanText(
      suggestedOperation?['categorie_operation'],
    );
    final selectedIsCustom = selectedOperationCode == 'CUSTOM_OPERATION';
    final existingIsCustom =
        existing?.sourceOperation == 'operation_personnalisee';
    final canEditTechnicalFields =
        selectedIsCustom || existingIsCustom || selectedOperationCode.isEmpty;
    final canEditNote = existing?.sourceOperation != 'suggeree_modele';
    var selectedCategoryValue =
        existing?.category ??
        (selectedCategory.isEmpty ? 'Autre' : selectedCategory);
    final titleController = TextEditingController(
      text: existing?.title ?? _cleanText(suggestedOperation?['nom_operation']),
    );
    final intervalController = TextEditingController(
      text: existing?.intervalLabel ?? '',
    );
    final descriptionController = TextEditingController(
      text: canEditNote ? existing?.userNote ?? '' : '',
    );
    final hoursController = TextEditingController(
      text: existing?.laborUserHoursPerHa == null
          ? ''
          : _formatCompactNumber(existing!.laborUserHoursPerHa!),
    );

    try {
      final saved = await showModalBottomSheet<_PlanningOperation>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              Future<void> pickStartDate() async {
                final firstDate = _operationPickerFirstDate;
                final initialDate = pickedStart.isBefore(firstDate)
                    ? firstDate
                    : pickedStart;
                final selected = await showDatePicker(
                  context: sheetContext,
                  initialDate: initialDate,
                  firstDate: firstDate,
                  lastDate: DateTime(2035),
                  helpText: 'Date de debut',
                  cancelText: 'Annuler',
                  confirmText: 'Valider',
                );
                if (selected == null) return;
                setModalState(() => pickedStart = selected);
              }

              return Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 18,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const BottomSheetHandle(),
                      Text(
                        existing == null
                            ? 'Ajouter une opération'
                            : 'Modifier l’opération',
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (canEditTechnicalFields) ...[
                        Text('Catégorie', style: _labelStyle),
                        const SizedBox(height: 7),
                        DropdownButtonFormField<String>(
                          initialValue:
                              _manualOperationCategories.contains(
                                selectedCategoryValue,
                              )
                              ? selectedCategoryValue
                              : 'Autre',
                          isExpanded: true,
                          decoration: _fieldDecoration(),
                          items: [
                            for (final category in withOtherChoicesLast(
                              _manualOperationCategories,
                              labelOf: (category) => category,
                            ))
                              DropdownMenuItem<String>(
                                value: category,
                                child: Text(category),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setModalState(() {
                                selectedCategoryValue = value;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      _PlanningTextField(
                        controller: titleController,
                        label: 'Opération',
                        hint: 'Exemple : Fertilisation',
                        readOnly: !canEditTechnicalFields,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _DatePickButton(
                              label: 'Date exacte',
                              value: _formatDate(pickedStart),
                              onTap: pickStartDate,
                            ),
                          ),
                        ],
                      ),
                      if (DateUtils.dateOnly(
                        pickedStart,
                      ).isBefore(DateUtils.dateOnly(widget.startDate))) ...[
                        const SizedBox(height: 8),
                        _OperationBeforeStartNotice(
                          startLabel: widget.startLabel,
                        ),
                      ],
                      const SizedBox(height: 12),
                      _PlanningTextField(
                        controller: intervalController,
                        label: 'Intervalle optimal',
                        hint: 'Exemple : 10/06/2026 - 15/06/2026',
                      ),
                      const SizedBox(height: 12),
                      _PlanningTextField(
                        controller: hoursController,
                        label: 'Heures estimees / ha',
                        hint: existing?.laborReferenceHoursPerHa == null
                            ? 'A saisir si connue'
                            : 'Reference : ${_formatCompactNumber(existing!.laborReferenceHoursPerHa!)} h/ha',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        existing?.laborHourSource == 'REFERENCE'
                            ? 'Source utilisee : reference AgriPilot'
                            : existing?.laborHourSource == 'UTILISATEUR'
                            ? 'Source utilisee : estimation utilisateur'
                            : 'Source utilisee : heures manquantes',
                        style: TextStyle(
                          color: AppColors.textSecondary.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (canEditNote) ...[
                        const SizedBox(height: 12),
                        _PlanningTextField(
                          controller: descriptionController,
                          label: 'Note personnelle',
                          hint: 'Remarque facultative pour votre planning',
                          maxLines: 3,
                        ),
                      ],
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: () async {
                          final title = canEditTechnicalFields
                              ? titleController.text.trim()
                              : (existing?.title ??
                                    _cleanText(
                                      suggestedOperation?['nom_operation'],
                                    ));
                          if (title.isEmpty) {
                            _showMessage(
                              'Le nom de l’opération est obligatoire.',
                            );
                            return;
                          }
                          var effectiveStart = pickedStart;
                          if (existing != null &&
                              _dateOutsideRecommendedWindow(
                                effectiveStart,
                                existing,
                              )) {
                            final keepDate =
                                await _confirmOutsideRecommendedWindow(
                                  sheetContext,
                                );
                            if (keepDate == null) return;
                            if (!keepDate) {
                              effectiveStart =
                                  existing.suggestedDate ?? existing.startDate;
                            }
                          }
                          if (!mounted || !sheetContext.mounted) return;
                          final operationCode = canEditTechnicalFields
                              ? _fallbackOperationCode(title)
                              : (existing?.operationCode ??
                                    selectedOperationCode);
                          final category = canEditTechnicalFields
                              ? selectedCategoryValue
                              : (existing?.category ?? selectedCategory);
                          final note = canEditNote
                              ? descriptionController.text.trim()
                              : existing?.userNote;
                          final hoursText = hoursController.text.trim();
                          final userHours = _nullableDouble(hoursText);
                          if (hoursText.isNotEmpty &&
                              (userHours == null || userHours <= 0)) {
                            _showMessage(
                              'Les heures estimees doivent etre superieures a 0.',
                            );
                            return;
                          }
                          Navigator.of(sheetContext).pop(
                            (existing ??
                                    _PlanningOperation(
                                      id: _newOperationId(
                                        title,
                                        effectiveStart,
                                      ),
                                      title: title,
                                      startDate: effectiveStart,
                                      endDate: null,
                                      intervalLabel: intervalController.text
                                          .trim(),
                                      description: note ?? '',
                                      operationCode: operationCode,
                                      category: category,
                                      justification:
                                          'Opération ajoutée manuellement par l’utilisateur.',
                                      certainty: 'à confirmer au champ',
                                      color: _colorForOperation(title),
                                    ))
                                .copyWith(
                                  title: title,
                                  startDate: effectiveStart,
                                  endDate: null,
                                  intervalLabel: intervalController.text.trim(),
                                  description: note ?? existing?.description,
                                  operationCode: operationCode,
                                  category: category,
                                  color: _colorForOperation(title),
                                  userNote: note,
                                  laborUserHoursPerHa: userHours,
                                ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Enregistrer',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

      if (saved == null || !mounted) return;
      if (_generatedPlanId != null) {
        await _persistPlannedOperation(
          saved,
          existing: existing,
          selectedOperationCode: selectedOperationCode,
          selectedCategory: selectedCategory,
        );
        return;
      }
      setState(() {
        final existingIndex = _operations.indexWhere((item) {
          return item.id == saved.id;
        });
        if (existingIndex == -1) {
          _operations = [..._operations, saved]..sort(_sortOperation);
        } else {
          final next = [..._operations];
          next[existingIndex] = saved;
          _operations = next..sort(_sortOperation);
        }
        _calendarMonth = DateTime(saved.startDate.year, saved.startDate.month);
      });
    } finally {
      titleController.dispose();
      intervalController.dispose();
      descriptionController.dispose();
    }
  }

  Future<Map<String, dynamic>?> _selectOperationSuggestion() async {
    final planId = _generatedPlanId;
    if (planId == null) return null;
    try {
      final suggestions = await _planningApi.suggestedOperationsForPlan(planId);
      if (!mounted) return null;
      return showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ajouter une opération',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: suggestions.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final suggestion = suggestions[index];
                        final title = _cleanText(suggestion['nom_operation']);
                        final category = _cleanText(
                          suggestion['categorie_operation'],
                        );
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(
                              color: AppColors.fieldBorder,
                            ),
                          ),
                          leading: Icon(
                            _iconForCategory(category),
                            color: AppColors.primary,
                          ),
                          title: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          subtitle: category.isEmpty
                              ? null
                              : Text('Catégorie : $category'),
                          onTap: () =>
                              Navigator.of(sheetContext).pop(suggestion),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (_) {
      _showMessage('Chargement des opérations proposées impossible.');
      return null;
    }
  }

  Future<void> _persistPlannedOperation(
    _PlanningOperation operation, {
    required _PlanningOperation? existing,
    required String selectedOperationCode,
    required String selectedCategory,
  }) async {
    final planId = _generatedPlanId;
    if (planId == null) return;
    final payload = <String, dynamic>{
      'operation_code': selectedOperationCode.isEmpty
          ? operation.operationCode
          : selectedOperationCode,
      'nom_operation': operation.title,
      'categorie_operation': selectedCategory.isEmpty
          ? operation.category
          : selectedCategory,
      'date_planifiee_utilisateur': _apiDate(operation.startDate),
      'fenetre_planifiee_debut': _apiDate(operation.startDate),
      'fenetre_planifiee_fin': _apiDate(
        operation.endDate ?? operation.startDate,
      ),
      'note_utilisateur': operation.description,
      'instruction_courte': operation.description,
      'importance': 'moyenne',
      'heures_estimees_utilisateur_par_ha': operation.laborUserHoursPerHa,
      'heures_travail_par_ha': operation.laborUserHoursPerHa,
    };
    try {
      final Map<String, dynamic> savedJson;
      final plannedId = existing?.backendPlannedOperationId;
      if (plannedId != null && plannedId > 0) {
        savedJson = await _planningApi.updatePlannedOperation(
          operationId: plannedId,
          payload: payload,
        );
      } else {
        savedJson = await _planningApi.addPlannedOperation(
          planId: planId,
          payload: payload,
        );
      }
      final saved = _PlanningOperation.fromGeneratedBackend(
        savedJson,
        widget.parcel,
      );
      if (!mounted) return;
      setState(() {
        final existingIndex = _operations.indexWhere((item) {
          return item.id == saved.id ||
              item.backendPlannedOperationId == saved.backendPlannedOperationId;
        });
        if (existingIndex == -1) {
          _operations = [..._operations, saved]..sort(_sortOperation);
        } else {
          final next = [..._operations];
          next[existingIndex] = saved;
          _operations = next..sort(_sortOperation);
        }
        _calendarMonth = DateTime(saved.startDate.year, saved.startDate.month);
        _savedOnce = true;
      });
      await _reloadCurrentGeneratedPlan(focusDate: saved.startDate);
      if (saved.isOutsideRecommendedWindow) {
        _showMessage(
          'Date conservée, mais elle est en dehors de la fenêtre recommandée pour cette opération, calculée par rapport à votre date de mise en place de la culture.',
        );
      } else {
        _showMessage('Planning mis à jour.');
      }
      await _showHoursReminderIfNeeded();
    } on PlanningApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Mise à jour du planning impossible.');
    }
  }

  Future<void> _reloadCurrentGeneratedPlan({DateTime? focusDate}) async {
    final planId = _generatedPlanId;
    if (planId == null) return;
    try {
      final refreshedPlan = await _planningApi.findActiveGeneratedPlanByParcel(
        widget.parcel.id,
      );
      if (refreshedPlan == null || !mounted) return;
      final refreshedPlanId = int.tryParse('${refreshedPlan['id_plan'] ?? ''}');
      if (refreshedPlanId != planId) return;
      final operations = _generatedOperationsFromPlan(
        refreshedPlan,
        widget.parcel,
      )..sort(_sortOperation);
      final stages = _generatedStagesFromPlan(refreshedPlan);
      setState(() {
        _generatedPlan = refreshedPlan;
        _operations = operations;
        _stages = stages;
        final focus =
            focusDate ??
            (_operations.isEmpty ? null : _operations.first.startDate);
        if (focus != null) {
          _calendarMonth = DateTime(focus.year, focus.month);
        }
      });
    } catch (_) {
      // La modification locale est déjà appliquée ; le rechargement complet est seulement un confort visuel.
    }
  }

  Future<void> _deleteOperation(_PlanningOperation operation) async {
    if (operation.isExecuted) {
      _showMessage(
        "Cette opération est déjà réalisée. Elle ne peut plus être retirée du planning.",
      );
      return;
    }
    final choice = await _showCancelOperationChoice(operation);
    if (choice == null) return;
    if (choice == _PlanningCancelChoice.postpone) {
      await _postponeOperation(operation);
      return;
    }
    final oldOperations = [..._operations];
    setState(() {
      _operations = _operations
          .where((item) => item.id != operation.id)
          .toList();
    });

    try {
      var touchedBackend = false;
      final plannedId = operation.backendPlannedOperationId;
      if (plannedId != null && plannedId > 0) {
        await _planningApi.retirePlannedOperation(plannedId);
        touchedBackend = true;
      }
      if (!mounted) return;
      if (touchedBackend) {
        setState(() => _savedOnce = true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _operations = oldOperations);
      _showMessage("Suppression de l’opération impossible.");
    }
  }

  Future<_PlanningCancelChoice?> _showCancelOperationChoice(
    _PlanningOperation operation,
  ) {
    return showDialog<_PlanningCancelChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Que souhaitez-vous faire ?'),
        content: Text(
          'Pour « ${operation.title} », vous pouvez recevoir un rappel plus tard ou retirer cette tâche du planning.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Garder'),
          ),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_PlanningCancelChoice.postpone),
            icon: const Icon(Icons.schedule_outlined, size: 18),
            label: const Text('Me rappeler plus tard'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_PlanningCancelChoice.remove),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Retirer du planning'),
          ),
        ],
      ),
    );
  }

  Future<void> _postponeOperation(_PlanningOperation operation) async {
    final today = _todayDate();
    final currentStart = DateUtils.dateOnly(operation.startDate);
    final initial = currentStart.isAfter(today)
        ? DateUtils.dateOnly(currentStart.add(const Duration(days: 1)))
        : today.add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(2035),
      helpText: 'Nouvelle date de rappel',
      cancelText: 'Annuler',
      confirmText: 'Reporter',
    );
    if (picked == null) return;
    final duration = operation.endDate == null
        ? Duration.zero
        : DateUtils.dateOnly(operation.endDate!).difference(currentStart);
    final newStart = DateUtils.dateOnly(picked);
    final newEnd = newStart.add(duration.isNegative ? Duration.zero : duration);
    final updated = operation.copyWith(
      startDate: newStart,
      endDate: newEnd,
      intervalLabel: DateUtils.isSameDay(newStart, newEnd)
          ? _formatDate(newStart)
          : '${_formatDate(newStart)} - ${_formatDate(newEnd)}',
    );
    final oldOperations = [..._operations];
    setState(() {
      _operations = _operations.map((item) {
        return item.id == operation.id ? updated : item;
      }).toList()..sort(_sortOperation);
      _calendarMonth = DateTime(newStart.year, newStart.month);
    });

    try {
      final plannedId = operation.backendPlannedOperationId;
      if (plannedId != null && plannedId > 0) {
        await _planningApi.updatePlannedOperation(
          operationId: plannedId,
          payload: {
            'date_planifiee_utilisateur': _apiDate(newStart),
            'fenetre_planifiee_debut': _apiDate(newStart),
            'fenetre_planifiee_fin': _apiDate(newEnd),
          },
        );
        await _reloadCurrentGeneratedPlan(focusDate: newStart);
      }
      _showMessage('Rappel reporté au ${_formatDate(newStart)}.');
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _operations = oldOperations);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _operations = oldOperations);
      _showMessage('Report du rappel impossible.');
    }
  }

  Future<void> _registerOperationAsRealized(
    _PlanningOperation operation,
  ) async {
    final plannedId = operation.backendPlannedOperationId;
    if (plannedId == null || plannedId <= 0) {
      _showMessage(
        "Enregistrez d'abord le calendrier avant de déclarer cette opération comme réalisée.",
      );
      return;
    }
    try {
      final contextData = await _planningApi
          .executionContextForPlannedOperation(plannedId);
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PlannedOperationRealizationScreen(
            user: widget.user,
            exploitation: widget.exploitation,
            executionContext: contextData,
          ),
        ),
      );
      if (saved == true && mounted) {
        await _reloadCurrentGeneratedPlan(focusDate: operation.startDate);
        _showMessage("Opération réelle enregistrée et liée au planning.");
      }
    } on PlanningApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage("Ouverture du formulaire d'opération réelle impossible.");
    }
  }

  Future<void> _openRealOperationEditor(_PlanningOperation operation) async {
    final realId = operation.realOperationId;
    if (realId == null || realId <= 0) {
      _showMessage("Aucune réalisation liée n'a été trouvée.");
      return;
    }
    try {
      final detail = await _operationApi.findOne(realId);
      if (!mounted) return;
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => SavedOperationEditScreen(
            user: widget.user,
            exploitation: widget.exploitation,
            operation: detail,
          ),
        ),
      );
      if (changed == true && mounted) {
        await _reloadCurrentGeneratedPlan(focusDate: operation.startDate);
        _showMessage('Réalisation mise à jour.');
      }
    } on OperationApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage("Ouverture de la réalisation impossible.");
    }
  }

  Future<void> _showHoursReminderIfNeeded() async {
    final hasMissingHours = _operations.any(
      (op) => !op.isExecuted && op.laborUserHoursPerHa == null,
    );
    if (!hasMissingHours || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Estimation de la main-d\'œuvre'),
        content: const Text(
          'Pour améliorer l\'estimation de l\'effort de main-d\'œuvre et '
          'l\'imputation de la main-d\'œuvre permanente basée sur l\'ABC, '
          'nous vous recommandons de renseigner les heures estimées par '
          'hectare pour chaque opération planifiée.\n\n'
          'Vous pouvez le faire en modifiant chaque opération dans le calendrier.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Compris'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _chooseOperationForEditing();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
            ),
            child: const Text('Voir les opérations'),
          ),
        ],
      ),
    );
  }

  Future<void> _savePreviewCalendar() async {
    if (_isSavingCalendar || _generatedPlanId != null) return;
    final situation = _cleanText(_generatedPlan?['situation_culture']);
    final squashSubtype = _nullableText(_generatedPlan?['sous_type_courge']);
    setState(() => _isSavingCalendar = true);
    try {
      final savedPlan = await _planningApi.generateTechnicalPlan(
        parcelId: widget.parcel.id,
        j0Date: _apiDate(widget.startDate),
        situationCulture: situation.isEmpty ? 'a_planifier' : situation,
        squashSubtype: squashSubtype,
      );
      final operations = _generatedOperationsFromPlan(savedPlan, widget.parcel)
        ..sort(_sortOperation);
      final stages = _generatedStagesFromPlan(savedPlan);
      final planId = int.tryParse('${savedPlan['id_plan'] ?? ''}');
      if (!mounted) return;
      setState(() {
        _generatedPlan = savedPlan;
        _generatedPlanId = planId;
        _operations = operations;
        _stages = stages;
        _savedOnce = true;
        _isSavingCalendar = false;
        if (_operations.isNotEmpty) {
          _calendarMonth = DateTime(
            _operations.first.startDate.year,
            _operations.first.startDate.month,
          );
        }
      });
      _showMessage(
        'Calendrier enregistré. Vous pouvez maintenant le consulter et le modifier.',
      );
      await _showHoursReminderIfNeeded();
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSavingCalendar = false);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingCalendar = false);
      _showMessage('Enregistrement du calendrier impossible.');
    }
  }

  void _focusOperationsForEditing() {
    unawaited(_chooseOperationForEditing());
  }

  Future<void> _chooseOperationForEditing() async {
    if (_operations.isEmpty) {
      _showMessage('Ajoutez au moins une opération avant de modifier.');
      return;
    }
    final operations = [..._operations]..sort(_sortOperation);
    final selected = await showModalBottomSheet<_PlanningOperation>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Choisir une opération à modifier',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sélectionnez l’opération planifiée dont vous voulez ajuster la date.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: operations.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final operation = operations[index];
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: AppColors.fieldBorder),
                        ),
                        leading: Icon(
                          _iconForCategory(operation.category),
                          color: operation.color,
                        ),
                        title: Text(
                          operation.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        subtitle: Text(
                          '${operation.dateLabel} • ${operation.category}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(
                          Icons.edit_calendar_outlined,
                          color: AppColors.primary,
                        ),
                        onTap: () => Navigator.of(sheetContext).pop(operation),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() {
      _view = _CalendarView.operations;
      _calendarMonth = DateTime(
        selected.startDate.year,
        selected.startDate.month,
      );
    });
    await _openOperationEditor(existing: selected);
  }

  Future<void> _deleteCurrentCalendar() async {
    if (_isDeletingCalendar) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Supprimer le calendrier ?'),
          content: Text(
            "Toutes les opérations enregistrées pour ${widget.parcel.name} seront supprimées. La parcelle et ses détails resteront conservés.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.white,
              ),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingCalendar = true);
    try {
      final generatedPlanId = _generatedPlanId;
      if (generatedPlanId != null) {
        await _planningApi.deletePlan(generatedPlanId);
        if (!mounted) return;
        setState(() {
          _operations = const <_PlanningOperation>[];
          _stages = const <_CropStage>[];
          _savedOnce = true;
          _isDeletingCalendar = false;
        });
        Navigator.of(context).pop(true);
        return;
      }
      if (!mounted) return;
      setState(() {
        _operations = const <_PlanningOperation>[];
        _stages = const <_CropStage>[];
        _savedOnce = true;
        _isDeletingCalendar = false;
      });
      Navigator.of(context).pop(true);
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _isDeletingCalendar = false);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDeletingCalendar = false);
      _showMessage('Suppression du calendrier impossible.');
    }
  }

  void _showOperationDetails(_PlanningOperation operation) {
    final advisory = advisoryForOperationCode(operation.operationCode);
    final explanation = operation.objective ?? advisory.operationExplanation;
    final beforeStart =
        operation.detailedInstruction ?? advisory.beforeStartInstruction;
    final checks = operation.checks.isNotEmpty
        ? operation.checks
        : advisory.fieldChecks;
    final vigilance = operation.warning ?? advisory.vigilanceNote;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: operation.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          _iconForOperationAdvisory(advisory),
                          color: operation.color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          operation.title,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailLine(
                    icon: Icons.today_outlined,
                    label: 'Date exacte',
                    value: operation.dateLabel,
                  ),
                  if (operation.intervalLabel.trim().isNotEmpty)
                    _DetailLine(
                      icon: Icons.date_range_outlined,
                      label: 'Intervalle optimal',
                      value: operation.intervalLabel,
                    ),
                  _DetailLine(
                    icon: Icons.category_outlined,
                    label: 'Catégorie',
                    value: operation.category,
                  ),
                  _DetailLine(
                    icon: Icons.bookmark_border,
                    label: 'Source',
                    value: operation.sourceLabel,
                  ),
                  if (operation.suggestedDate != null)
                    _DetailLine(
                      icon: Icons.auto_awesome_outlined,
                      label: 'Date suggérée AgriPilot',
                      value: _formatDate(operation.suggestedDate!),
                    ),
                  if (operation.recommendedStartDate != null &&
                      operation.recommendedEndDate != null)
                    _DetailLine(
                      icon: Icons.date_range_outlined,
                      label: 'Fenêtre recommandée',
                      value:
                          '${_formatDate(operation.recommendedStartDate!)} - ${_formatDate(operation.recommendedEndDate!)}',
                    ),
                  if (operation.isModifiedByUser)
                    const _DetailLine(
                      icon: Icons.edit_calendar_outlined,
                      label: 'Personnalisation',
                      value: 'Date ajustée par l’utilisateur.',
                    ),
                  if (operation.isOutsideRecommendedWindow)
                    const _DetailLine(
                      icon: Icons.warning_amber_rounded,
                      label: 'Avertissement',
                      value:
                          'La date planifiée est en dehors de la fenêtre recommandée pour cette opération, calculée par rapport à votre date de mise en place de la culture.',
                    ),
                  if (operation.isExecuted) ...[
                    _DetailLine(
                      icon: Icons.verified_outlined,
                      label: 'Exécution',
                      value: operation.executionDate == null
                          ? 'Réalisée'
                          : 'Réalisée le ${_formatDate(operation.executionDate!)}',
                    ),
                    if (operation.executionDelayDays != null)
                      _DetailLine(
                        icon: Icons.compare_arrows_outlined,
                        label: 'Écart',
                        value: _executionDelayLabel(
                          operation.executionDelayDays!,
                        ),
                      ),
                  ],
                  if ((operation.userNote ?? '').trim().isNotEmpty)
                    _DetailLine(
                      icon: Icons.sticky_note_2_outlined,
                      label: 'Note personnelle',
                      value: operation.userNote!,
                    ),
                  _DetailLine(
                    icon: Icons.notes_outlined,
                    label: 'Description',
                    value: operation.description.isEmpty
                        ? 'Description non renseignee'
                        : operation.description,
                  ),
                  _DetailLine(
                    icon: Icons.info_outline,
                    label: 'Il s’agit de quoi ?',
                    value: explanation,
                  ),
                  _DetailLine(
                    icon: Icons.playlist_add_check_outlined,
                    label: 'Avant de commencer',
                    value: beforeStart,
                  ),
                  _DetailLine(
                    icon: Icons.visibility_outlined,
                    label: 'Signes à vérifier',
                    value: checks.map((item) => '• $item').join('\n'),
                  ),
                  _DetailLine(
                    icon: Icons.warning_amber_rounded,
                    label: 'Point de vigilance',
                    value: vigilance,
                  ),
                  if (advisory.doNotStartIf.isNotEmpty)
                    _DetailLine(
                      icon: Icons.block_outlined,
                      label: 'Ne pas lancer si',
                      value: advisory.doNotStartIf
                          .map((item) => '• $item')
                          .join('\n'),
                    ),
                  _DetailLine(
                    icon: Icons.psychology_alt_outlined,
                    label: 'Justification technique',
                    value: operation.justification,
                  ),
                  _DetailLine(
                    icon: Icons.verified_outlined,
                    label: 'Niveau de certitude',
                    value: operation.certainty,
                  ),
                  if (!_isPreviewUnsaved) ...[
                    const SizedBox(height: 18),
                    if (operation.isExecuted) ...[
                      const _ExecutedPlanningBadge(),
                      if (operation.realOperationId != null) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _openRealOperationEditor(operation);
                          },
                          icon: const Icon(Icons.edit_note_outlined),
                          label: const Text('Modifier la réalisation'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(
                              color: AppColors.fieldBorder,
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                        ),
                      ],
                    ] else ...[
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _registerOperationAsRealized(operation);
                        },
                        icon: const Icon(Icons.task_alt_outlined),
                        label: const Text('Réaliser'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size.fromHeight(46),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted) {
                                    _openOperationEditor(existing: operation);
                                  }
                                });
                              },
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Modifier'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryDark,
                                side: const BorderSide(
                                  color: AppColors.fieldBorder,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _deleteOperation(operation);
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: Text(
                                operation.backendPlannedOperationId == null
                                    ? 'Supprimer'
                                    : 'Retirer',
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showStageDetails(_CropStage stage) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.timeline_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      stage.name,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _DetailLine(
                icon: Icons.date_range_outlined,
                label: 'Période estimée',
                value:
                    '${_formatDate(stage.startDate)} - ${_formatDate(stage.endDate)}',
              ),
              _DetailLine(
                icon: Icons.notes_outlined,
                label: 'Description',
                value: stage.description,
              ),
              _DetailLine(
                icon: Icons.speed_outlined,
                label: 'Précision',
                value: stage.precision,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _isPreviewUnsaved
        ? 'Aperçu du calendrier'
        : widget.customMode
        ? 'Créer itinéraire'
        : 'Calendrier prévisionnel';
    final nextOperation = _nextOperation;
    final activeOptimalOperations = _activeOptimalOperations;
    final nextAfterActive = activeOptimalOperations.isEmpty
        ? nextOperation
        : _nextOperationAfterActiveWindow;
    final preStartSummary = widget.loadSavedOperations
        ? const _PreStartOperationSummary(
            operations: <_PlanningOperation>[],
            pastCount: 0,
          )
        : _preStartOperationSummaryFromOperations(
            _operations,
            widget.startDate,
          );
    final overdueOperations =
        _operations.where(_isPlannedOperationLate).toList()
          ..sort(_sortOperation);

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Retour',
                        onPressed: () => Navigator.of(context).pop(_savedOnce),
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              widget.parcel.name,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ProfileIconButton(user: widget.user),
                      IconButton.filled(
                        tooltip: 'Ajouter une opération',
                        onPressed: _isPreviewUnsaved
                            ? null
                            : () => _openOperationEditor(
                                initialDate: DateTime(
                                  _calendarMonth.year,
                                  _calendarMonth.month,
                                  1,
                                ),
                              ),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        icon: const Icon(Icons.add, color: AppColors.white),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                              SizedBox(height: 14),
                              Text(
                                'Chargement...',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                          children: [
                            if (_showJ0OutsideOptimalNotice) ...[
                              _J0OutsideOptimalNoticeCard(
                                suggestedDateLabel: _j0SuggestedDateLabel,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (preStartSummary.hasOperations) ...[
                              _PreStartOperationNoticeCard(
                                summary: preStartSummary,
                                startLabel: widget.startLabel,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_isPreviewUnsaved) ...[
                              _PreviewCalendarSaveCard(
                                operationCount: _operations.length,
                                saving: _isSavingCalendar,
                                onSave: _savePreviewCalendar,
                                onCancel: () =>
                                    Navigator.of(context).pop(false),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if ((widget.loadSavedOperations || _savedOnce) &&
                                (activeOptimalOperations.isNotEmpty ||
                                    nextOperation != null)) ...[
                              _PriorityOperationsPanel(
                                activeOperations: activeOptimalOperations,
                                nextOperation: nextAfterActive,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_generatedPlanId != null ||
                                widget.loadSavedOperations ||
                                _savedOnce) ...[
                              _CalendarEditorActionBar(
                                hasOperations: _operations.isNotEmpty,
                                deleting: _isDeletingCalendar,
                                onModify: _focusOperationsForEditing,
                                onDelete: _deleteCurrentCalendar,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_view != _CalendarView.operations &&
                                overdueOperations.isNotEmpty) ...[
                              _OverduePlannedOperationsNotice(
                                operations: overdueOperations,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_operations.isNotEmpty ||
                                _stages.isNotEmpty) ...[
                              _CalendarModeSwitch(
                                value: _view,
                                showStages: _stages.isNotEmpty,
                                onChanged: (value) {
                                  setState(() {
                                    _view = value;
                                    if (value == _CalendarView.calendar &&
                                        _operations.isNotEmpty) {
                                      _calendarMonth = DateTime(
                                        _operations.first.startDate.year,
                                        _operations.first.startDate.month,
                                      );
                                    } else if (value == _CalendarView.stages &&
                                        _stages.isNotEmpty) {
                                      _calendarMonth = DateTime(
                                        _stages.first.startDate.year,
                                        _stages.first.startDate.month,
                                      );
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_view == _CalendarView.operations) ...[
                              _PlannedOperationsListPanel(
                                operations: _operations,
                                onOpenCalendar: () {
                                  setState(() {
                                    _view = _CalendarView.calendar;
                                    if (_operations.isNotEmpty) {
                                      final first = _operations.first.startDate;
                                      _calendarMonth = DateTime(
                                        first.year,
                                        first.month,
                                      );
                                    }
                                  });
                                },
                                onDetails: _showOperationDetails,
                                onModify: (operation) =>
                                    _openOperationEditor(existing: operation),
                                onRealize: _registerOperationAsRealized,
                                onCancel: _deleteOperation,
                              ),
                            ] else if (_view == _CalendarView.calendar) ...[
                              _PlanningCalendar(
                                month: _calendarMonth,
                                operations: _operations,
                                stages: const <_CropStage>[],
                                onMonthChanged: (month) {
                                  setState(() => _calendarMonth = month);
                                },
                                onOperationTap: _showOperationDetails,
                                onStageTap: _showStageDetails,
                                onDayTap: (day) {
                                  if (!_isPreviewUnsaved) {
                                    _openOperationEditor(initialDate: day);
                                  }
                                },
                              ),
                            ] else if (_view == _CalendarView.stages) ...[
                              _CropStageTimeline(
                                stages: _stages,
                                onStageTap: _showStageDetails,
                              ),
                            ],
                            if (_view == _CalendarView.stages) ...[
                              const SizedBox(height: 14),
                            ] else if (_operations.isEmpty) ...[
                              const SizedBox(height: 14),
                              const _EmptyOperationsHint(),
                            ],
                          ],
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

class _ParcelDropdown extends StatelessWidget {
  const _ParcelDropdown({
    required this.parcels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<_PlanningParcel> parcels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  Future<void> _openSelector(BuildContext context) async {
    final selected = await showSmartSelectionSheet<int>(
      context,
      title: 'Choisir une parcelle',
      selectedValue: selectedIndex,
      searchHint: 'Rechercher par parcelle, culture ou variete',
      emptyMessage: 'Aucune parcelle ne correspond a cette recherche.',
      options: parcels.asMap().entries.map((entry) {
        final parcel = entry.value;
        final hasCrop = (parcel.culture ?? '').trim().isNotEmpty;
        return SmartSelectionOption<int>(
          value: entry.key,
          title: parcel.name,
          subtitle: [parcel.culture, parcel.variety]
              .whereType<String>()
              .where((item) => item.trim().isNotEmpty)
              .join(' - '),
          meta: hasCrop ? null : 'Culture non renseignee',
          icon: Icons.landscape_outlined,
          recommended: hasCrop,
          warning: hasCrop
              ? null
              : 'Culture non renseignee sur cette parcelle.',
          searchText: parcel.name,
        );
      }).toList(),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selectedParcel = parcels.elementAtOrNull(selectedIndex);
    return SmartSelectionField(
      label: 'Parcelle',
      value: selectedParcel?.name ?? 'Choisir une parcelle',
      subtitle: selectedParcel == null
          ? 'Recommandees en haut, toutes les parcelles restent disponibles'
          : [selectedParcel.culture, selectedParcel.variety]
                .whereType<String>()
                .where((item) => item.trim().isNotEmpty)
                .join(' - '),
      onTap: () => _openSelector(context),
    );
  }
}

class _ParcelCultureSummary extends StatelessWidget {
  const _ParcelCultureSummary({required this.parcel});

  final _PlanningParcel parcel;

  @override
  Widget build(BuildContext context) {
    final alerts = _rotationAlerts(parcel);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.spa_outlined, color: AppColors.primaryDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parcel.cultureLabel,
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
                      '${parcel.varietyLabel} • ${parcel.irrigationLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Précédent : ${parcel.previousCropLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (final alert in alerts) ...[
            const SizedBox(height: 10),
            _RotationAlertCard(alert: alert),
          ],
        ],
      ),
    );
  }
}

class _RotationAlertCard extends StatelessWidget {
  const _RotationAlertCard({required this.alert});

  final String alert;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_outlined,
            color: AppColors.earth,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              alert,
              style: const TextStyle(
                color: AppColors.soil,
                fontSize: 11.5,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartDateCard extends StatelessWidget {
  const _StartDateCard({
    required this.startLabel,
    required this.startDate,
    required this.assessment,
    required this.preStartSummary,
    required this.onPick,
    required this.onShowSuggestion,
  });

  final String startLabel;
  final DateTime startDate;
  final _DateSuitability? assessment;
  final _PreStartOperationSummary? preStartSummary;
  final VoidCallback onPick;
  final VoidCallback? onShowSuggestion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(startLabel, style: _labelStyle),
                    const SizedBox(height: 5),
                    Text(
                      _formatDate(startDate),
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: 'Modifier la date',
                onPressed: onPick,
                style: IconButton.styleFrom(backgroundColor: AppColors.primary),
                icon: const Icon(Icons.event_outlined, color: AppColors.white),
              ),
            ],
          ),
          if (assessment != null) ...[
            const SizedBox(height: 10),
            _DateSuitabilityMessage(assessment: assessment!),
          ],
          if (preStartSummary?.hasOperations ?? false) ...[
            const SizedBox(height: 10),
            _PreStartOperationNoticeCard(
              summary: preStartSummary!,
              startLabel: startLabel,
            ),
          ],
          if (onShowSuggestion != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onShowSuggestion,
              icon: const Icon(Icons.lightbulb_outline, size: 18),
              label: const Text('Proposer une date optimale'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                minimumSize: const Size.fromHeight(40),
                side: const BorderSide(color: AppColors.fieldBorder),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestionLine extends StatelessWidget {
  const _SuggestionLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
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

class _ProposalActionTile extends StatelessWidget {
  const _ProposalActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.primaryDark),
          ],
        ),
      ),
    );
  }
}

class _DateSuitabilityMessage extends StatelessWidget {
  const _DateSuitabilityMessage({required this.assessment});

  final _DateSuitability assessment;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: assessment.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: assessment.color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(assessment.icon, color: assessment.color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              assessment.message,
              style: TextStyle(
                color: assessment.color,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartDateValidationNoticeCard extends StatelessWidget {
  const _StartDateValidationNoticeCard({required this.validation});

  final _StartDateValidationResult validation;

  @override
  Widget build(BuildContext context) {
    final color = validation.isValid ? AppColors.primary : AppColors.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            validation.isValid
                ? Icons.check_circle_outline
                : Icons.warning_amber_outlined,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              validation.suggestedDate == null || validation.isValid
                  ? validation.message
                  : '${validation.message}\nDate conseillée : ${_formatDate(validation.suggestedDate!)}.',
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreStartOperationNoticeCard extends StatelessWidget {
  const _PreStartOperationNoticeCard({
    required this.summary,
    required this.startLabel,
    this.compact = false,
  });

  final _PreStartOperationSummary summary;
  final String startLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = summary.hasPastOperations
        ? AppColors.warning
        : AppColors.primaryDark;
    final examples = summary.operations
        .take(compact ? 2 : 3)
        .map((operation) => '${operation.title} (${operation.dateLabel})')
        .join(', ');
    final remaining = summary.operations.length - (compact ? 2 : 3);
    final suffix = remaining > 0 ? ' +$remaining autre(s)' : '';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 10,
        vertical: compact ? 8 : 9,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.schedule_outlined, color: color, size: compact ? 17 : 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              summary.hasPastOperations
                  ? 'À vérifier : ${summary.pastCount} tâche(s) avant aujourd’hui. Exemple : $examples$suffix. Décalez la date si ces tâches ne sont pas encore faites.'
                  : 'Avant la ${startLabel.toLowerCase()}, AgriPilot garde aussi les tâches de préparation : $examples$suffix.',
              style: TextStyle(
                color: color,
                fontSize: compact ? 11 : 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _J0OutsideOptimalNoticeCard extends StatelessWidget {
  const _J0OutsideOptimalNoticeCard({required this.suggestedDateLabel});

  final String? suggestedDateLabel;

  @override
  Widget build(BuildContext context) {
    final suggestion = suggestedDateLabel == null
        ? ''
        : '\nSuggestion de mise en place plus favorable : $suggestedDateLabel.';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_outlined,
            color: AppColors.earth,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Attention : la date de mise en place choisie pour cette culture est en dehors de la période généralement recommandée. Le calendrier ci-dessous a tout de même été généré à partir de votre date choisie.$suggestion',
              style: const TextStyle(
                color: AppColors.soil,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateSummary extends StatelessWidget {
  const _TemplateSummary({required this.template, required this.startDate});

  final _PlanningTemplate template;
  final DateTime startDate;

  @override
  Widget build(BuildContext context) {
    final preStartSummary = _preStartOperationSummary(template, startDate);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primaryDark, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlanningSummaryLine(label: 'Culture', value: template.cultureName),
          PlanningSummaryLine(
            label: 'Période conseillée',
            value: _optimalWindowForStart(template, startDate),
          ),
          PlanningSummaryLine(
            label: 'Récolte indicative',
            value: _shiftTemplateDateLabel(
              template.harvestLabel,
              template.modelStart,
              startDate,
            ),
          ),
          PlanningSummaryLine(
            label: 'Opérations',
            value: '${template.actionableOperationCount} opérations à réaliser',
          ),
          if (preStartSummary.hasOperations)
            PlanningSummaryLine(
              label: 'Avant ${template.startLabel.toLowerCase()}',
              value: preStartSummary.countLabel,
            ),
        ],
      ),
    );
  }
}

class _GeneratedPlanningSummary extends StatelessWidget {
  const _GeneratedPlanningSummary({
    required this.parcel,
    required this.startDate,
  });

  final _PlanningParcel parcel;
  final DateTime startDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primaryDark, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlanningSummaryLine(label: 'Culture', value: parcel.cultureLabel),
          PlanningSummaryLine(label: 'Variété', value: parcel.varietyLabel),
          PlanningSummaryLine(
            label: 'Point de départ',
            value:
                '${_j0LabelForCulture(parcel.culture)} : ${_formatDate(startDate)}',
          ),
          const PlanningSummaryLine(
            label: 'Calendrier',
            value: 'Opérations au champ et stades séparés',
          ),
          const PlanningSummaryLine(
            label: 'Règle',
            value: 'Une date hors période recommandée n’est pas bloquante.',
          ),
        ],
      ),
    );
  }
}

class _ProposalParcelSummary extends StatelessWidget {
  const _ProposalParcelSummary({required this.parcel});

  final _PlanningParcel parcel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlanningCompactSummaryLine(label: 'Parcelle', value: parcel.name),
          PlanningCompactSummaryLine(
            label: 'Culture',
            value: parcel.cultureLabel,
          ),
          PlanningCompactSummaryLine(
            label: 'Variété',
            value: parcel.varietyLabel,
          ),
          PlanningCompactSummaryLine(
            label: 'Irrigation',
            value: parcel.irrigationLabel,
          ),
          PlanningCompactSummaryLine(
            label: 'Précédent',
            value: parcel.previousCropLabel,
          ),
        ],
      ),
    );
  }
}

class _ProposalChoiceCard extends StatelessWidget {
  const _ProposalChoiceCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 2),
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _ProposalOptionTile<T> extends StatelessWidget {
  const _ProposalOptionTile({
    required this.value,
    required this.selectedValue,
    required this.label,
    required this.onSelected,
  });

  final T value;
  final T? selectedValue;
  final String label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = value == selectedValue;
    return InkWell(
      onTap: () => onSelected(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.muted,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.primaryDark : AppColors.text,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// _CompactSummaryLine, _SummaryLine, _SavedCalendarLoadingCard extraits dans
// lib/widgets/planning/ (Tier 2).

class _SavedCalendarOverview extends StatelessWidget {
  const _SavedCalendarOverview({
    required this.parcel,
    required this.operationCount,
    required this.nextOperation,
    required this.deleting,
    required this.onOpenCalendar,
    required this.onDeleteCalendar,
  });

  final _PlanningParcel parcel;
  final int operationCount;
  final _PlanningOperation? nextOperation;
  final bool deleting;
  final VoidCallback onOpenCalendar;
  final VoidCallback onDeleteCalendar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.event_available_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Calendrier actif',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${parcel.name} - $operationCount opération${operationCount > 1 ? 's' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
          const SizedBox(height: 12),
          PlanningCompactSummaryLine(
            label: 'Culture',
            value: parcel.cultureLabel,
          ),
          PlanningCompactSummaryLine(
            label: 'Variété',
            value: parcel.varietyLabel,
          ),
          PlanningCompactSummaryLine(
            label: 'Irrigation',
            value: parcel.irrigationLabel,
          ),
          if (nextOperation != null) ...[
            const SizedBox(height: 10),
            const Divider(height: 18, color: Color(0xFFE5EEE9)),
            _NextOperationInline(operation: nextOperation!),
            const SizedBox(height: 10),
            _NextOperationGuidancePreview(operation: nextOperation!),
          ],
          const SizedBox(height: 14),
          AgriPillButton(
            label: 'Consulter et modifier',
            icon: Icons.edit_calendar_outlined,
            onPressed: deleting ? null : onOpenCalendar,
            height: 48,
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: deleting ? null : onDeleteCalendar,
            icon: deleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: Text(
              deleting ? 'Suppression...' : 'Supprimer le calendrier',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              disabledForegroundColor: AppColors.muted,
              minimumSize: const Size.fromHeight(44),
              side: const BorderSide(color: Color(0xFFE8C8C4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextOperationInline extends StatelessWidget {
  const _NextOperationInline({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    final today = _todayDate();
    final window = _operationExecutionWindow(operation);
    final active = window != null && window.contains(today);
    final upcoming = !DateUtils.dateOnly(operation.startDate).isBefore(today);
    final badgeColor = active || upcoming
        ? AppColors.primary
        : AppColors.warning;

    return Row(
      children: [
        Icon(
          active
              ? Icons.task_alt_outlined
              : upcoming
              ? Icons.schedule_outlined
              : Icons.history_outlined,
          color: badgeColor,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                active
                    ? 'À faire maintenant'
                    : upcoming
                    ? 'Opération la plus proche'
                    : 'Dernière opération enregistrée',
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                active
                    ? '${operation.title} - ${_operationWindowStatusLabel(window)}'
                    : '${operation.title} - ${operation.dateLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NextOperationGuidancePreview extends StatelessWidget {
  const _NextOperationGuidancePreview({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    final advisory = advisoryForOperationCode(operation.operationCode);
    final guidance = _compactGuidanceFor(advisory);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReadinessInfoRow(
            icon: guidance.instructionIcon,
            title: guidance.instructionTitle,
            text: guidance.instructionText,
          ),
          const SizedBox(height: 7),
          _ReadinessSignsList(
            icon: guidance.listIcon,
            title: guidance.listTitle,
            intro: guidance.listIntro,
            signs: guidance.listItems,
            maxItems: 2,
          ),
        ],
      ),
    );
  }
}

class _PriorityOperationsPanel extends StatelessWidget {
  const _PriorityOperationsPanel({
    required this.activeOperations,
    required this.nextOperation,
  });

  final List<_PlanningOperation> activeOperations;
  final _PlanningOperation? nextOperation;

  @override
  Widget build(BuildContext context) {
    if (activeOperations.isEmpty && nextOperation != null) {
      return _NextOperationCard(operation: nextOperation!);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.task_alt_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Prochaine tâche',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      activeOperations.length == 1
                          ? '1 opération est entrée dans sa fenêtre optimale.'
                          : '${activeOperations.length} opérations sont entrées dans leur fenêtre optimale.',
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < activeOperations.length; index += 1) ...[
            _ActiveOperationWindowCard(operation: activeOperations[index]),
            if (index != activeOperations.length - 1)
              const SizedBox(height: 10),
          ],
          if (nextOperation != null) ...[
            const SizedBox(height: 12),
            _UpcomingAfterActiveNotice(operation: nextOperation!),
          ],
        ],
      ),
    );
  }
}

class _ActiveOperationWindowCard extends StatelessWidget {
  const _ActiveOperationWindowCard({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    final window = _operationExecutionWindow(operation);
    final advisory = advisoryForOperationCode(operation.operationCode);
    final guidance = _compactGuidanceFor(advisory);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: operation.color.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: operation.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  _iconForOperationAdvisory(advisory),
                  color: operation.color,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operation.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      window == null
                          ? 'Date conseillée : ${operation.dateLabel}'
                          : _operationWindowStatusLabel(window),
                      style: TextStyle(
                        color: operation.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ReadinessInfoRow(
            icon: guidance.instructionIcon,
            title: guidance.instructionTitle,
            text: guidance.instructionText,
          ),
          const SizedBox(height: 8),
          _ReadinessSignsList(
            icon: guidance.listIcon,
            title: guidance.listTitle,
            intro: guidance.listIntro,
            signs: guidance.listItems,
            maxItems: 3,
          ),
        ],
      ),
    );
  }
}

class _UpcomingAfterActiveNotice extends StatelessWidget {
  const _UpcomingAfterActiveNotice({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7F3),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule_outlined, color: operation.color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Ensuite : ${operation.title} le ${operation.dateLabel}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadinessInfoRow extends StatelessWidget {
  const _ReadinessInfoRow({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final separator = title.trim().endsWith('?') ? ' ' : ' : ';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primaryDark, size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
              children: [
                TextSpan(
                  text: '$title$separator',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadinessSignsList extends StatelessWidget {
  const _ReadinessSignsList({
    required this.icon,
    required this.title,
    required this.intro,
    required this.signs,
    required this.maxItems,
  });

  final IconData icon;
  final String title;
  final String intro;
  final List<String> signs;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReadinessInfoRow(icon: icon, title: title, text: intro),
        const SizedBox(height: 7),
        for (final sign in signs.take(maxItems))
          Padding(
            padding: const EdgeInsets.only(left: 25, bottom: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.primary,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    sign,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CompactGuidance {
  const _CompactGuidance({
    required this.instructionIcon,
    required this.instructionTitle,
    required this.instructionText,
    required this.listIcon,
    required this.listTitle,
    required this.listIntro,
    required this.listItems,
  });

  final IconData instructionIcon;
  final String instructionTitle;
  final String instructionText;
  final IconData listIcon;
  final String listTitle;
  final String listIntro;
  final List<String> listItems;
}

_CompactGuidance _compactGuidanceFor(OperationAdvisory advisory) {
  final criticalBlockers =
      advisory.priorityLevel == OperationPriorityLevel.critical &&
      advisory.doNotStartIf.isNotEmpty;

  if (criticalBlockers) {
    return _CompactGuidance(
      instructionIcon: _instructionIconForAdvisory(advisory),
      instructionTitle: _instructionTitleForAdvisory(advisory),
      instructionText: advisory.beforeStartInstruction,
      listIcon: Icons.block_outlined,
      listTitle: 'Ne pas lancer si',
      listIntro: 'reportez l’intervention si l’un de ces cas est présent.',
      listItems: advisory.doNotStartIf,
    );
  }

  return _CompactGuidance(
    instructionIcon: _instructionIconForAdvisory(advisory),
    instructionTitle: _instructionTitleForAdvisory(advisory),
    instructionText: advisory.beforeStartInstruction,
    listIcon: _checkIconForAdvisory(advisory),
    listTitle: _checkTitleForAdvisory(advisory),
    listIntro: _checkIntroForAdvisory(advisory),
    listItems: advisory.fieldChecks,
  );
}

IconData _instructionIconForAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'water_drop' => Icons.water_drop_outlined,
    'water_off' => Icons.do_not_disturb_on_outlined,
    'fertilizer' || 'science' => Icons.science_outlined,
    'planting' || 'seed' || 'seedling' => Icons.spa_outlined,
    'tractor' || 'soil' || 'terrain' || 'compact' => Icons.agriculture_outlined,
    'hoe' || 'maintenance' => Icons.yard_outlined,
    'shield' || 'protection' => Icons.health_and_safety_outlined,
    'harvest' => Icons.agriculture_outlined,
    'drying' ||
    'storage' ||
    'warehouse' ||
    'inventory' => Icons.inventory_2_outlined,
    _ => Icons.playlist_add_check_outlined,
  };
}

String _instructionTitleForAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'water_drop' => 'Décision d’irrigation',
    'water_off' => 'Arrêt à organiser',
    'fertilizer' || 'science' => 'Apport à préparer',
    'planting' || 'seed' || 'seedling' => 'Mise en place',
    'tractor' || 'soil' || 'terrain' || 'compact' => 'Conditions du sol',
    'hoe' || 'maintenance' => 'Entretien à réaliser',
    'shield' || 'protection' => 'Surveillance terrain',
    'harvest' => 'Récolte à préparer',
    'drying' => 'Séchage à organiser',
    'storage' || 'warehouse' || 'inventory' => 'Stockage à préparer',
    _ => 'À préparer',
  };
}

IconData _checkIconForAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'water_drop' || 'water_off' => Icons.opacity_outlined,
    'fertilizer' || 'science' => Icons.eco_outlined,
    'planting' || 'seed' || 'seedling' => Icons.grass_outlined,
    'tractor' || 'soil' || 'terrain' || 'compact' => Icons.terrain_outlined,
    'hoe' || 'maintenance' => Icons.visibility_outlined,
    'shield' || 'protection' => Icons.bug_report_outlined,
    'harvest' => Icons.fact_check_outlined,
    'drying' ||
    'storage' ||
    'warehouse' ||
    'inventory' => Icons.inventory_2_outlined,
    _ => Icons.visibility_outlined,
  };
}

String _checkTitleForAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'water_drop' => 'Humidité à observer',
    'water_off' => 'Fin de cycle à confirmer',
    'fertilizer' || 'science' => 'Conditions d’application',
    'planting' || 'seed' || 'seedling' => 'Parcelle prête ?',
    'tractor' || 'soil' || 'terrain' || 'compact' => 'État du sol',
    'hoe' || 'maintenance' => 'Points à contrôler',
    'shield' || 'protection' => 'Symptômes à rechercher',
    'harvest' => 'Maturité à confirmer',
    'drying' => 'Qualité du séchage',
    'storage' || 'warehouse' || 'inventory' => 'Qualité du lot',
    _ => 'Points à vérifier',
  };
}

String _checkIntroForAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'water_drop' => 'décidez après observation du sol et de la météo.',
    'water_off' => 'vérifiez que la culture approche bien de la récolte.',
    'fertilizer' ||
    'science' => 'appliquez seulement si les conditions valorisent l’apport.',
    'planting' ||
    'seed' ||
    'seedling' => 'confirmez ces points avant d’installer la culture.',
    'tractor' ||
    'soil' ||
    'terrain' ||
    'compact' => 'intervenez seulement si le sol supporte le passage.',
    'hoe' ||
    'maintenance' => 'intervenez si l’état de la parcelle le justifie.',
    'shield' || 'protection' => 'observez plusieurs zones avant de décider.',
    'harvest' => 'lancez la récolte seulement si ces critères sont réunis.',
    'drying' ||
    'storage' ||
    'warehouse' ||
    'inventory' => 'contrôlez le produit avant de poursuivre.',
    _ => 'contrôlez rapidement ces points sur le terrain.',
  };
}

class _NextOperationCard extends StatelessWidget {
  const _NextOperationCard({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    final today = _todayDate();
    final upcoming = !DateUtils.dateOnly(operation.startDate).isBefore(today);
    final badgeColor = upcoming ? AppColors.primary : AppColors.warning;
    final advisory = advisoryForOperationCode(operation.operationCode);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: operation.color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _iconForOperationAdvisory(advisory),
              color: operation.color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      upcoming
                          ? Icons.schedule_outlined
                          : Icons.history_outlined,
                      size: 15,
                      color: badgeColor,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        upcoming
                            ? 'Opération la plus proche'
                            : 'Dernière opération enregistrée',
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  operation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${operation.dateLabel} - ${operation.category}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.onPropose, required this.onCreate});

  final VoidCallback onPropose;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: onPropose,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Proposer un itinéraire'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Créer mon itinéraire'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryDark,
            minimumSize: const Size.fromHeight(50),
            side: const BorderSide(color: AppColors.fieldBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

class _CalendarEditorActionBar extends StatelessWidget {
  const _CalendarEditorActionBar({
    required this.hasOperations,
    required this.deleting,
    required this.onModify,
    required this.onDelete,
  });

  final bool hasOperations;
  final bool deleting;
  final VoidCallback onModify;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FBF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: hasOperations && !deleting ? onModify : null,
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Modifier'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                disabledForegroundColor: AppColors.muted,
                side: const BorderSide(color: AppColors.fieldBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: deleting ? null : onDelete,
              icon: deleting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline, size: 18),
              label: Text(deleting ? 'Suppression...' : 'Supprimer'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                disabledForegroundColor: AppColors.muted,
                side: const BorderSide(color: Color(0xFFE8C8C4)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCalendarSaveCard extends StatelessWidget {
  const _PreviewCalendarSaveCard({
    required this.operationCount,
    required this.saving,
    required this.onSave,
    required this.onCancel,
  });

  final int operationCount;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.visibility_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Proposition de calendrier',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$operationCount opération${operationCount > 1 ? 's' : ''} proposée${operationCount > 1 ? 's' : ''}. Rien n’est enregistré tant que vous ne confirmez pas.',
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AgriPillButton(
            label: saving ? 'Enregistrement…' : 'Enregistrer le calendrier',
            icon: saving ? null : Icons.save_outlined,
            busy: saving,
            onPressed: saving ? null : onSave,
            height: 48,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: saving ? null : onCancel,
            child: const Text('Ne pas enregistrer'),
          ),
        ],
      ),
    );
  }
}

enum _CalendarView { operations, calendar, stages }

class _CalendarModeSwitch extends StatelessWidget {
  const _CalendarModeSwitch({
    required this.value,
    required this.showStages,
    required this.onChanged,
  });

  final _CalendarView value;
  final bool showStages;
  final ValueChanged<_CalendarView> onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveValue = value == _CalendarView.stages && !showStages
        ? _CalendarView.operations
        : value;
    return SegmentedButton<_CalendarView>(
      segments: [
        const ButtonSegment(
          value: _CalendarView.operations,
          icon: Icon(Icons.checklist_outlined),
          label: Text('Tâches'),
        ),
        const ButtonSegment(
          value: _CalendarView.calendar,
          icon: Icon(Icons.calendar_month_outlined),
          label: Text('Calendrier'),
        ),
        if (showStages)
          const ButtonSegment(
            value: _CalendarView.stages,
            icon: Icon(Icons.timeline_outlined),
            label: Text('Stades'),
          ),
      ],
      selected: {effectiveValue},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => onChanged(selection.first),
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.primary.withValues(alpha: 0.12),
        selectedForegroundColor: AppColors.primaryDark,
        foregroundColor: AppColors.muted,
      ),
    );
  }
}

// ignore: unused_element
class _CalendarViewSwitch extends StatelessWidget {
  const _CalendarViewSwitch({required this.value, required this.onChanged});

  final _CalendarView value;
  final ValueChanged<_CalendarView> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<_CalendarView>(
      segments: const [
        ButtonSegment(
          value: _CalendarView.operations,
          icon: Icon(Icons.checklist_outlined),
          label: Text('Opérations'),
        ),
        ButtonSegment(
          value: _CalendarView.stages,
          icon: Icon(Icons.timeline_outlined),
          label: Text('Stades'),
        ),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => onChanged(selection.first),
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.primary.withValues(alpha: 0.12),
        selectedForegroundColor: AppColors.primaryDark,
        foregroundColor: AppColors.muted,
      ),
    );
  }
}

class _CropStageTimeline extends StatelessWidget {
  const _CropStageTimeline({required this.stages, required this.onStageTap});

  final List<_CropStage> stages;
  final ValueChanged<_CropStage> onStageTap;

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) {
      return const _EmptyOperationsHint();
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stades de la culture',
            style: TextStyle(
              color: AppColors.primaryDark,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < stages.length; index += 1)
            _CropStageTile(
              stage: stages[index],
              isLast: index == stages.length - 1,
              onTap: () => onStageTap(stages[index]),
            ),
        ],
      ),
    );
  }
}

class _CropStageTile extends StatelessWidget {
  const _CropStageTile({
    required this.stage,
    required this.isLast,
    required this.onTap,
  });

  final _CropStage stage;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 56,
                  color: AppColors.primary.withValues(alpha: 0.26),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE1ECE8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stage.name,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatDate(stage.startDate)} - ${_formatDate(stage.endDate)}',
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stage.precision,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlannedOperationsListPanel extends StatefulWidget {
  const _PlannedOperationsListPanel({
    required this.operations,
    required this.onOpenCalendar,
    required this.onDetails,
    required this.onModify,
    required this.onRealize,
    required this.onCancel,
  });

  final List<_PlanningOperation> operations;
  final VoidCallback onOpenCalendar;
  final ValueChanged<_PlanningOperation> onDetails;
  final ValueChanged<_PlanningOperation> onModify;
  final ValueChanged<_PlanningOperation> onRealize;
  final ValueChanged<_PlanningOperation> onCancel;

  @override
  State<_PlannedOperationsListPanel> createState() =>
      _PlannedOperationsListPanelState();
}

class _PlannedOperationsListPanelState
    extends State<_PlannedOperationsListPanel> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Normalise une chaine pour la recherche : minuscules + sans accents.
  /// Permet de tapper "fertilisation" et de matcher "Fertilisation" ou
  /// "Fertilisation azote" sans avoir a se soucier de la casse / des accents.
  String _normalize(String input) {
    return _stripAccents(input.toLowerCase().trim());
  }

  String _stripAccents(String input) {
    const accents = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ';
    const plain = 'aaaaaaceeeeiiiinooooouuuuyyoeae';
    final buffer = StringBuffer();
    for (final ch in input.split('')) {
      final idx = accents.indexOf(ch);
      buffer.write(idx >= 0 ? plain[idx] : ch);
    }
    return buffer.toString();
  }

  bool _matchesQuery(_PlanningOperation operation, String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    final haystack = _normalize(
      '${operation.title} ${operation.category} '
      '${operation.operationCode} ${operation.description} '
      '${operation.userNote ?? ''} ${operation.objective ?? ''}',
    );
    return haystack.contains(normalizedQuery);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.operations.isEmpty) return const _EmptyOperationsHint();

    final ordered = [...widget.operations]..sort(_sortOperation);
    final overdue = ordered.where(_isPlannedOperationLate).toList();
    final pendingCount = ordered
        .where((operation) => !operation.isExecuted)
        .length;
    final normalizedQuery = _normalize(_query);
    final filtered = normalizedQuery.isEmpty
        ? ordered
        : ordered
              .where((op) => _matchesQuery(op, normalizedQuery))
              .toList(growable: false);
    final hasActiveSearch = normalizedQuery.isNotEmpty;
    // La barre de recherche n'apparait que si la liste est suffisamment longue
    // pour qu'une recherche soit utile (3+ taches). Sinon elle prend de la
    // place pour rien.
    final showSearchBar = ordered.length >= 3;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.checklist_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tâches planifiées',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasActiveSearch
                          ? '${filtered.length}/${ordered.length} tâche${ordered.length > 1 ? 's' : ''} correspondante${filtered.length > 1 ? 's' : ''} à votre recherche.'
                          : '$pendingCount tâche${pendingCount > 1 ? 's' : ''} à gérer avant la vue calendrier complète.',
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
          // Bouton "Vue calendrier" remonte en tete du panel pour qu'il soit
          // immediatement visible sans avoir a scroller en bas de la longue
          // liste de taches planifiees.
          const SizedBox(height: 12),
          AgriPillButton.outlined(
            label: 'Vue calendrier',
            icon: Icons.calendar_month_outlined,
            onPressed: widget.onOpenCalendar,
            height: 46,
          ),
          if (showSearchBar) ...[
            const SizedBox(height: 12),
            _OperationSearchField(
              controller: _searchController,
              hintText: 'Rechercher une tâche (ex : fertilisation, semis...)',
              onChanged: (value) => setState(() => _query = value),
            ),
          ],
          if (overdue.isNotEmpty && !hasActiveSearch) ...[
            const SizedBox(height: 12),
            _OverduePlannedOperationsNotice(operations: overdue),
          ],
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    color: AppColors.muted.withValues(alpha: 0.6),
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aucune tâche ne correspond à « $_query ».',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            )
          else
            for (var index = 0; index < filtered.length; index += 1) ...[
              _PlannedOperationListCard(
                operation: filtered[index],
                onDetails: () => widget.onDetails(filtered[index]),
                onModify: () => widget.onModify(filtered[index]),
                onRealize: () => widget.onRealize(filtered[index]),
                onCancel: () => widget.onCancel(filtered[index]),
              ),
              if (index != filtered.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

/// Barre de recherche reutilisable pour filtrer des listes d'operations,
/// d'intrants ou d'equipements. Look uniformise (icone loupe + bouton clear).
class _OperationSearchField extends StatelessWidget {
  const _OperationSearchField({
    required this.controller,
    required this.onChanged,
    this.hintText,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.primary,
          size: 20,
        ),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            if (value.text.isEmpty) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Effacer la recherche',
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.muted,
                size: 18,
              ),
              onPressed: () {
                controller.clear();
                onChanged('');
              },
            );
          },
        ),
        hintText: hintText ?? 'Rechercher...',
        hintStyle: const TextStyle(
          color: AppColors.muted,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFDDE9E3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFDDE9E3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
      ),
    );
  }
}

class _OverduePlannedOperationsNotice extends StatelessWidget {
  const _OverduePlannedOperationsNotice({required this.operations});

  final List<_PlanningOperation> operations;

  @override
  Widget build(BuildContext context) {
    final count = operations.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF0C66C)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFB66B00),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$count tâche${count > 1 ? 's' : ''} planifiée${count > 1 ? 's' : ''} ${count > 1 ? 'ont dépassé' : 'a dépassé'} leur date prévue',
                  style: const TextStyle(
                    color: Color(0xFF6E4500),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final operation in operations)
            Padding(
              padding: const EdgeInsets.only(left: 28, bottom: 3),
              child: Text(
                '• ${operation.title}',
                style: const TextStyle(
                  color: Color(0xFF6E4500),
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

class _PlannedOperationListCard extends StatelessWidget {
  const _PlannedOperationListCard({
    required this.operation,
    required this.onDetails,
    required this.onModify,
    required this.onRealize,
    required this.onCancel,
  });

  final _PlanningOperation operation;
  final VoidCallback onDetails;
  final VoidCallback onModify;
  final VoidCallback onRealize;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final status = _operationListStatusLabel(operation);
    final late = _isPlannedOperationLate(operation);
    final borderColor = late
        ? const Color(0xFFE0A23A)
        : operation.color.withValues(alpha: 0.22);
    final advisory = advisoryForOperationCode(operation.operationCode);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: operation.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  operation.isExecuted
                      ? Icons.verified_outlined
                      : _iconForOperationAdvisory(advisory),
                  color: operation.color,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operation.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${operation.category} • ${operation.dateLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: late
                      ? const Color(0xFFFFF1D8)
                      : AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: late ? AppColors.earth : AppColors.primaryDark,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            _operationWindowLine(operation),
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            operation.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          if (operation.isOutsideRecommendedWindow) ...[
            const SizedBox(height: 8),
            const Text(
              'Date personnalisée hors fenêtre technique recommandée.',
              style: TextStyle(
                color: AppColors.error,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onDetails,
            icon: const Icon(Icons.info_outline, size: 17),
            label: const Text('Voir le détail'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryDark,
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(height: 8),
          if (operation.isExecuted)
            const _ExecutedPlanningBadge()
          else
            Row(
              children: [
                Expanded(
                  child: _OperationQuickActionButton(
                    label: 'Réaliser',
                    icon: Icons.task_alt_outlined,
                    onPressed: onRealize,
                    filled: true,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _OperationQuickActionButton(
                    label: 'Modifier',
                    icon: Icons.edit_calendar_outlined,
                    onPressed: onModify,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _OperationQuickActionButton(
                    label: 'Annuler',
                    icon: Icons.close_rounded,
                    onPressed: onCancel,
                    danger: true,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _OperationQuickActionButton extends StatelessWidget {
  const _OperationQuickActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = false,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size.fromHeight(38),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? AppColors.error : AppColors.primaryDark,
        side: BorderSide(
          color: danger ? AppColors.errorLight : AppColors.fieldBorder,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size.fromHeight(38),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _PlanningCalendar extends StatelessWidget {
  const _PlanningCalendar({
    required this.month,
    required this.operations,
    required this.stages,
    required this.onMonthChanged,
    required this.onOperationTap,
    required this.onStageTap,
    required this.onDayTap,
  });

  final DateTime month;
  final List<_PlanningOperation> operations;
  final List<_CropStage> stages;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<_PlanningOperation> onOperationTap;
  final ValueChanged<_CropStage> onStageTap;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingEmptyDays = firstDay.weekday - 1;
    final totalCells = leadingEmptyDays + daysInMonth;
    final cellCount = totalCells <= 35 ? 35 : 42;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Mois precedent',
                onPressed: () {
                  onMonthChanged(DateTime(month.year, month.month - 1));
                },
                icon: const Icon(
                  Icons.chevron_left,
                  color: AppColors.primaryDark,
                ),
              ),
              Expanded(
                child: Text(
                  '${_monthName(month.month)} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Mois suivant',
                onPressed: () {
                  onMonthChanged(DateTime(month.year, month.month + 1));
                },
                icon: const Icon(
                  Icons.chevron_right,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              _WeekDayLabel('Lun'),
              _WeekDayLabel('Mar'),
              _WeekDayLabel('Mer'),
              _WeekDayLabel('Jeu'),
              _WeekDayLabel('Ven'),
              _WeekDayLabel('Sam'),
              _WeekDayLabel('Dim'),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
              childAspectRatio: 0.74,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - leadingEmptyDays + 1;
              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }
              final day = DateTime(month.year, month.month, dayNumber);
              final dayOperations = operations.where((operation) {
                return DateUtils.isSameDay(operation.startDate, day);
              }).toList();
              final dayStages = stages.where((stage) {
                final start = DateUtils.dateOnly(stage.startDate);
                final end = DateUtils.dateOnly(stage.endDate);
                return !day.isBefore(start) && !day.isAfter(end);
              }).toList();
              return _CalendarDayCell(
                day: day,
                operations: dayOperations,
                stages: dayStages,
                onOperationTap: onOperationTap,
                onStageTap: onStageTap,
                onDayTap: onDayTap,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeekDayLabel extends StatelessWidget {
  const _WeekDayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFF4270E8),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.operations,
    required this.stages,
    required this.onOperationTap,
    required this.onStageTap,
    required this.onDayTap,
  });

  final DateTime day;
  final List<_PlanningOperation> operations;
  final List<_CropStage> stages;
  final ValueChanged<_PlanningOperation> onOperationTap;
  final ValueChanged<_CropStage> onStageTap;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final hasOperations = operations.isNotEmpty;
    final hasStages = stages.isNotEmpty;
    final hasItems = hasOperations || hasStages;
    return InkWell(
      onTap: () {
        if (!hasOperations && hasStages) {
          onStageTap(stages.first);
          return;
        }
        onDayTap(day);
      },
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 4, 3, 3),
        decoration: BoxDecoration(
          color: hasItems ? AppColors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          border: hasItems
              ? Border.all(color: AppColors.fieldBorder)
              : Border.all(color: Colors.transparent),
        ),
        child: Column(
          children: [
            Text(
              '${day.day}',
              style: TextStyle(
                color: hasItems ? AppColors.text : const Color(0xFF37423E),
                fontSize: 11,
                fontWeight: hasItems ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            for (final operation in operations.take(2))
              GestureDetector(
                onTap: () => onOperationTap(operation),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: operation.color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: operation.color, width: 0.8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        operation.isExecuted
                            ? Icons.verified_outlined
                            : _iconForOperationAdvisory(
                                advisoryForOperationCode(
                                  operation.operationCode,
                                ),
                              ),
                        color: operation.color,
                        size: 8,
                      ),
                      const SizedBox(width: 1),
                      Flexible(
                        child: Text(
                          operation.shortTitle,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: operation.color,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!hasOperations)
              for (final stage in stages.take(2))
                GestureDetector(
                  onTap: () => onStageTap(stage),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      stage.shortName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 7.8,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            if (operations.length > 2)
              Text(
                '+${operations.length - 2}',
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            if (!hasOperations && stages.length > 2)
              Text(
                '+${stages.length - 2}',
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DatePickButton extends StatelessWidget {
  const _DatePickButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle),
        const SizedBox(height: 7),
        OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.event_outlined, size: 18),
          label: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryDark,
            side: const BorderSide(color: AppColors.fieldBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            minimumSize: const Size.fromHeight(48),
            alignment: Alignment.centerLeft,
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _OperationBeforeStartNotice extends StatelessWidget {
  const _OperationBeforeStartNotice({required this.startLabel});

  final String startLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            color: AppColors.primaryDark,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cette opération est planifiée avant la ${startLabel.toLowerCase()}. C’est normal pour les travaux préparatoires comme la préparation du sol ou la fumure de fond.',
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanningTextField extends StatelessWidget {
  const _PlanningTextField({
    required this.controller,
    required this.label,
    required this.hint,
    this.maxLines = 1,
    this.readOnly = false,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLines;
  final bool readOnly;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          maxLines: maxLines,
          readOnly: readOnly,
          keyboardType: keyboardType,
          decoration: _fieldDecoration(hintText: hint),
        ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: _labelStyle),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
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

class _ExecutedPlanningBadge extends StatelessWidget {
  const _ExecutedPlanningBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_outlined, color: AppColors.primary),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cette tâche est déjà enregistrée dans le calendrier réel.',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanningLoader extends StatelessWidget {
  const _PlanningLoader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 120),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text(
              'Chargement...',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanningError extends StatelessWidget {
  const _PlanningError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 44),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlanningState extends StatelessWidget {
  const _EmptyPlanningState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 90),
      child: EmptyState(
        icon: Icons.map_outlined,
        title: 'Aucune parcelle enregistrée',
        subtitle:
            'Ajoutez une parcelle et ses détails pour créer un itinéraire.',
      ),
    );
  }
}

class _MissingCultureNotice extends StatelessWidget {
  const _MissingCultureNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFF1D28A)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline, color: Color(0xFF9B6B00)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cette parcelle n’a pas encore de culture. Renseignez ses détails avant de proposer un itinéraire.',
              style: TextStyle(
                color: Color(0xFF5C450C),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnsupportedCultureNotice extends StatelessWidget {
  const _UnsupportedCultureNotice({required this.culture});

  final String culture;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_empty, color: AppColors.primaryDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "Désolé, l’itinéraire de $culture sera ajouté prochainement.",
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyOperationsHint extends StatelessWidget {
  const _EmptyOperationsHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Aucune opération pour le moment. Utilisez le bouton + pour construire votre calendrier.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.muted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PlanningParcel {
  const _PlanningParcel({
    required this.id,
    required this.name,
    this.culture,
    this.variety,
    this.irrigationMethod,
    this.previousCrop,
  });

  final int id;
  final String name;
  final String? culture;
  final String? variety;
  final String? irrigationMethod;
  final String? previousCrop;

  String get cultureLabel {
    final text = culture?.trim();
    if (text == null || text.isEmpty) return 'Culture non définie';
    return text;
  }

  String get varietyLabel {
    final text = variety?.trim();
    if (text == null || text.isEmpty) return 'Variété non définie';
    return text;
  }

  String get irrigationLabel {
    final text = irrigationMethod?.trim();
    if (text == null || text.isEmpty) return 'Irrigation non définie';
    return text;
  }

  String get previousCropLabel {
    final text = previousCrop?.trim();
    if (text == null || text.isEmpty) return 'Je ne sais pas';
    return text;
  }

  factory _PlanningParcel.fromBackend(Map<String, dynamic> json) {
    final id = int.tryParse('${json['id_parcelle'] ?? ''}') ?? 0;
    final name = _cleanText(json['nom_parcelle']);
    return _PlanningParcel(
      id: id,
      name: name.isEmpty ? 'Parcelle sans nom' : name,
      culture: _nullableText(json['nom_culture'] ?? json['culture']),
      variety: _nullableText(json['variete'] ?? json['variety']),
      irrigationMethod: _nullableText(json['methode_irrigation']),
      previousCrop: _nullableText(json['precedent_cultural']),
    );
  }
}

class _PlanningTemplate {
  const _PlanningTemplate({
    required this.cultureName,
    required this.startLabel,
    required this.modelStart,
    required this.optimalWindow,
    required this.harvestLabel,
    required this.operations,
    this.setupWindows = const [],
    this.extraQuestion,
    this.extraOptions = const [],
  });

  final String cultureName;
  final String startLabel;
  final DateTime modelStart;
  final String optimalWindow;
  final String harvestLabel;
  final List<_OperationDefinition> operations;
  final List<_SetupWindow> setupWindows;
  final String? extraQuestion;
  final List<String> extraOptions;

  String? get defaultExtraChoice =>
      extraOptions.isEmpty ? null : extraOptions.first;

  bool get hasCampaignChoices {
    final question = extraQuestion;
    return question != null && _normalize(question).contains('campagne');
  }

  List<_PlanningOperation> build(DateTime actualStart) {
    final list = operations
        .where((definition) {
          return _isActionableOperationTitle(definition.title);
        })
        .map((definition) {
          return definition.build(
            actualStart: actualStart,
            modelStart: modelStart,
          );
        })
        .toList();
    return list..sort(_sortOperation);
  }

  int get actionableOperationCount {
    return operations.where((definition) {
      return _isActionableOperationTitle(definition.title);
    }).length;
  }

  List<_CropStage> buildStages(DateTime actualStart) {
    return _defaultStagesForCulture(cultureName).map((definition) {
      return definition.build(actualStart: actualStart, modelStart: modelStart);
    }).toList()..sort(_sortStage);
  }
}

class _OperationDefinition {
  const _OperationDefinition({
    required this.title,
    required this.modelDate,
    required this.description,
    this.operationCode,
    this.modelEndDate,
    this.modelIntervalStart,
    this.modelIntervalEnd,
  });

  final String title;
  final String? operationCode;
  final DateTime modelDate;
  final DateTime? modelEndDate;
  final DateTime? modelIntervalStart;
  final DateTime? modelIntervalEnd;
  final String description;

  _PlanningOperation build({
    required DateTime actualStart,
    required DateTime modelStart,
  }) {
    final exactDate = _shiftDate(actualStart, modelStart, modelDate);
    final intervalStart = modelIntervalStart == null
        ? null
        : _shiftDate(actualStart, modelStart, modelIntervalStart!);
    final intervalEndModel = modelIntervalEnd ?? modelEndDate;
    final intervalEnd = intervalEndModel == null
        ? null
        : _shiftDate(actualStart, modelStart, intervalEndModel);
    final intervalLabel = intervalStart != null && intervalEnd != null
        ? '${_formatDate(intervalStart)} - ${_formatDate(intervalEnd)}'
        : '';

    return _PlanningOperation(
      id: _newOperationId(title, exactDate),
      title: title,
      startDate: exactDate,
      endDate: null,
      intervalLabel: intervalLabel,
      description: description,
      operationCode: operationCode ?? _fallbackOperationCode(title),
      category: _categoryForOperation(title),
      justification: _justificationForOperation(title),
      certainty: _certaintyForOperation(title),
      color: _colorForOperation(title),
    );
  }
}

class _StageDefinition {
  const _StageDefinition({
    required this.name,
    required this.modelStart,
    required this.modelEnd,
    required this.description,
    required this.precision,
  });

  final String name;
  final DateTime modelStart;
  final DateTime modelEnd;
  final String description;
  final String precision;

  _CropStage build({
    required DateTime actualStart,
    required DateTime modelStart,
  }) {
    return _CropStage(
      name: name,
      startDate: _shiftDate(actualStart, modelStart, this.modelStart),
      endDate: _shiftDate(actualStart, modelStart, modelEnd),
      description: description,
      precision: precision,
    );
  }
}

class _CropStage {
  const _CropStage({
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.description,
    required this.precision,
  });

  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String description;
  final String precision;

  String get shortName {
    final compact = name.split('/').first.trim();
    if (compact.length <= 13) return compact;
    final words = compact.split(' ').where((item) => item.trim().isNotEmpty);
    return words.take(1).join(' ');
  }
}

class _PlanningOperation {
  const _PlanningOperation({
    required this.id,
    required this.title,
    required this.startDate,
    required this.description,
    required this.operationCode,
    required this.category,
    required this.justification,
    required this.certainty,
    required this.color,
    this.endDate,
    this.intervalLabel = '',
    this.backendPlanId,
    this.backendPlannedOperationId,
    this.objective,
    this.detailedInstruction,
    this.checks = const [],
    this.warning,
    this.temporalStatus,
    this.parcelName,
    this.sourceOperation,
    this.isModifiedByUser = false,
    this.isOutsideRecommendedWindow = false,
    this.userNote,
    this.suggestedDate,
    this.recommendedStartDate,
    this.recommendedEndDate,
    this.executionStatus,
    this.realOperationId,
    this.executionDate,
    this.executionDelayDays,
    this.laborReferenceHoursPerHa,
    this.laborUserHoursPerHa,
    this.laborUsedHoursPerHa,
    this.laborHourSource,
    this.laborHourStatus,
    this.plannedLaborHoursTotal,
  });

  final String id;
  final String title;
  final DateTime startDate;
  final DateTime? endDate;
  final String intervalLabel;
  final String description;
  final String operationCode;
  final String category;
  final String justification;
  final String certainty;
  final Color color;
  final int? backendPlanId;
  final int? backendPlannedOperationId;
  final String? objective;
  final String? detailedInstruction;
  final List<String> checks;
  final String? warning;
  final String? temporalStatus;
  final String? parcelName;
  final String? sourceOperation;
  final bool isModifiedByUser;
  final bool isOutsideRecommendedWindow;
  final String? userNote;
  final DateTime? suggestedDate;
  final DateTime? recommendedStartDate;
  final DateTime? recommendedEndDate;
  final String? executionStatus;
  final int? realOperationId;
  final DateTime? executionDate;
  final int? executionDelayDays;
  final double? laborReferenceHoursPerHa;
  final double? laborUserHoursPerHa;
  final double? laborUsedHoursPerHa;
  final String? laborHourSource;
  final String? laborHourStatus;
  final double? plannedLaborHoursTotal;

  String get dateLabel => _formatDate(startDate);
  bool get isExecuted =>
      executionStatus == 'executee' || realOperationId != null;

  String get sourceLabel {
    switch (sourceOperation) {
      case 'suggeree_modele':
        return 'Suggestion AgriPilot';
      case 'ajoutee_par_utilisateur':
      case 'ajoutee_manuellement':
        return 'Ajoutée au calendrier';
      case 'operation_personnalisee':
      case 'planification_manuelle':
        return 'Opération personnalisée';
      default:
        return 'Planification';
    }
  }

  String get shortTitle {
    final words = title.split(' ').where((item) => item.trim().isNotEmpty);
    return words.take(2).join(' ');
  }

  _PlanningOperation copyWith({
    String? title,
    DateTime? startDate,
    Object? endDate = _unset,
    String? intervalLabel,
    String? description,
    String? operationCode,
    String? category,
    String? justification,
    String? certainty,
    Color? color,
    Object? backendPlanId = _unset,
    Object? backendPlannedOperationId = _unset,
    Object? objective = _unset,
    Object? detailedInstruction = _unset,
    List<String>? checks,
    Object? warning = _unset,
    Object? temporalStatus = _unset,
    Object? parcelName = _unset,
    Object? sourceOperation = _unset,
    bool? isModifiedByUser,
    bool? isOutsideRecommendedWindow,
    Object? userNote = _unset,
    Object? suggestedDate = _unset,
    Object? recommendedStartDate = _unset,
    Object? recommendedEndDate = _unset,
    Object? executionStatus = _unset,
    Object? realOperationId = _unset,
    Object? executionDate = _unset,
    Object? executionDelayDays = _unset,
    Object? laborReferenceHoursPerHa = _unset,
    Object? laborUserHoursPerHa = _unset,
    Object? laborUsedHoursPerHa = _unset,
    Object? laborHourSource = _unset,
    Object? laborHourStatus = _unset,
    Object? plannedLaborHoursTotal = _unset,
  }) {
    return _PlanningOperation(
      id: id,
      title: title ?? this.title,
      startDate: startDate ?? this.startDate,
      endDate: endDate == _unset ? this.endDate : endDate as DateTime?,
      intervalLabel: intervalLabel ?? this.intervalLabel,
      description: description ?? this.description,
      operationCode: operationCode ?? this.operationCode,
      category: category ?? this.category,
      justification: justification ?? this.justification,
      certainty: certainty ?? this.certainty,
      color: color ?? this.color,
      backendPlanId: backendPlanId == _unset
          ? this.backendPlanId
          : backendPlanId as int?,
      backendPlannedOperationId: backendPlannedOperationId == _unset
          ? this.backendPlannedOperationId
          : backendPlannedOperationId as int?,
      objective: objective == _unset ? this.objective : objective as String?,
      detailedInstruction: detailedInstruction == _unset
          ? this.detailedInstruction
          : detailedInstruction as String?,
      checks: checks ?? this.checks,
      warning: warning == _unset ? this.warning : warning as String?,
      temporalStatus: temporalStatus == _unset
          ? this.temporalStatus
          : temporalStatus as String?,
      parcelName: parcelName == _unset
          ? this.parcelName
          : parcelName as String?,
      sourceOperation: sourceOperation == _unset
          ? this.sourceOperation
          : sourceOperation as String?,
      isModifiedByUser: isModifiedByUser ?? this.isModifiedByUser,
      isOutsideRecommendedWindow:
          isOutsideRecommendedWindow ?? this.isOutsideRecommendedWindow,
      userNote: userNote == _unset ? this.userNote : userNote as String?,
      suggestedDate: suggestedDate == _unset
          ? this.suggestedDate
          : suggestedDate as DateTime?,
      recommendedStartDate: recommendedStartDate == _unset
          ? this.recommendedStartDate
          : recommendedStartDate as DateTime?,
      recommendedEndDate: recommendedEndDate == _unset
          ? this.recommendedEndDate
          : recommendedEndDate as DateTime?,
      executionStatus: executionStatus == _unset
          ? this.executionStatus
          : executionStatus as String?,
      realOperationId: realOperationId == _unset
          ? this.realOperationId
          : realOperationId as int?,
      executionDate: executionDate == _unset
          ? this.executionDate
          : executionDate as DateTime?,
      executionDelayDays: executionDelayDays == _unset
          ? this.executionDelayDays
          : executionDelayDays as int?,
      laborReferenceHoursPerHa: laborReferenceHoursPerHa == _unset
          ? this.laborReferenceHoursPerHa
          : laborReferenceHoursPerHa as double?,
      laborUserHoursPerHa: laborUserHoursPerHa == _unset
          ? this.laborUserHoursPerHa
          : laborUserHoursPerHa as double?,
      laborUsedHoursPerHa: laborUsedHoursPerHa == _unset
          ? this.laborUsedHoursPerHa
          : laborUsedHoursPerHa as double?,
      laborHourSource: laborHourSource == _unset
          ? this.laborHourSource
          : laborHourSource as String?,
      laborHourStatus: laborHourStatus == _unset
          ? this.laborHourStatus
          : laborHourStatus as String?,
      plannedLaborHoursTotal: plannedLaborHoursTotal == _unset
          ? this.plannedLaborHoursTotal
          : plannedLaborHoursTotal as double?,
    );
  }

  factory _PlanningOperation.fromGeneratedBackend(
    Map<String, dynamic> json,
    _PlanningParcel parcel,
  ) {
    final operationId = int.tryParse('${json['id_operation_planifiee'] ?? ''}');
    final planId = int.tryParse('${json['id_plan'] ?? ''}');
    final title = _cleanText(json['nom_operation']);
    final date = _parseDate(
      json['date_planifiee_utilisateur'] ?? json['date_cible_calculee'],
    );
    final start = _parseDate(
      json['fenetre_planifiee_debut'] ?? json['date_debut_calculee'],
    );
    final end = _parseDate(
      json['fenetre_planifiee_fin'] ?? json['date_fin_calculee'],
    );
    final intervalLabel = DateUtils.isSameDay(start, end)
        ? _formatDate(start)
        : '${_formatDate(start)} - ${_formatDate(end)}';
    final code = _cleanText(json['operation_code']).isEmpty
        ? _fallbackOperationCode(title)
        : _cleanText(json['operation_code']);
    final category = _cleanText(json['categorie_operation']).isEmpty
        ? _categoryForOperation(title)
        : _cleanText(json['categorie_operation']);
    final status = _cleanText(json['statut_temporel_dynamique']);
    final shortInstruction = _cleanText(json['instruction_courte']);
    final checks = _stringList(json['signes_a_verifier']);

    return _PlanningOperation(
      id: operationId == null
          ? _newOperationId(title, date)
          : 'planned-$operationId',
      title: title.isEmpty ? 'Opération planifiée' : title,
      startDate: date,
      endDate: end,
      intervalLabel: intervalLabel,
      description: shortInstruction.isEmpty
          ? 'Opération planifiée dans le calendrier technique.'
          : shortInstruction,
      operationCode: code,
      category: category,
      justification: _cleanText(json['objectif']).isEmpty
          ? 'Objectif technique à vérifier dans la fiche détaillée.'
          : _cleanText(json['objectif']),
      certainty: status.isEmpty ? 'Statut à recalculer' : status,
      color: _colorForOperation(title),
      backendPlanId: planId,
      backendPlannedOperationId: operationId,
      objective: _nullableText(json['objectif']),
      detailedInstruction: _nullableText(json['instruction_detaillee']),
      checks: checks,
      warning: _nullableText(json['avertissement_eventuel']),
      temporalStatus: status.isEmpty ? null : status,
      parcelName: _nullableText(json['nom_parcelle']) ?? parcel.name,
      sourceOperation: _nullableText(json['source_operation']),
      isModifiedByUser:
          json['date_modifiee_par_utilisateur'] == true ||
          json['est_modifiee_par_utilisateur'] == true,
      isOutsideRecommendedWindow:
          json['date_hors_fenetre_recommandee'] == true ||
          json['est_hors_fenetre_recommandee'] == true,
      userNote: _nullableText(json['note_utilisateur']),
      suggestedDate: json['date_cible_suggeree'] == null
          ? null
          : _parseDate(json['date_cible_suggeree']),
      recommendedStartDate: json['fenetre_recommandee_debut'] == null
          ? null
          : _parseDate(json['fenetre_recommandee_debut']),
      recommendedEndDate: json['fenetre_recommandee_fin'] == null
          ? null
          : _parseDate(json['fenetre_recommandee_fin']),
      executionStatus: _nullableText(json['statut_execution']),
      realOperationId: int.tryParse('${json['id_operation_reelle'] ?? ''}'),
      executionDate: json['date_execution_reelle'] == null
          ? null
          : _parseDate(json['date_execution_reelle']),
      executionDelayDays: int.tryParse(
        '${json['ecart_jours_execution'] ?? ''}',
      ),
      laborReferenceHoursPerHa: _nullableDouble(
        json['heures_reference_par_ha'] ??
            json['heures_reference_calculee_par_ha'],
      ),
      laborUserHoursPerHa: _nullableDouble(
        json['heures_estimees_utilisateur_par_ha'] ??
            json['heures_travail_par_ha'] ??
            json['heures_main_oeuvre_par_ha'],
      ),
      laborUsedHoursPerHa: _nullableDouble(json['heures_utilisees_par_ha']),
      laborHourSource: _nullableText(json['source_heures']),
      laborHourStatus: _nullableText(json['statut_heures']),
      plannedLaborHoursTotal: _nullableDouble(json['heures_prevues_totales']),
    );
  }
}

class _OperationDateWindow {
  const _OperationDateWindow({required this.startDate, required this.endDate});

  final DateTime startDate;
  final DateTime endDate;

  bool contains(DateTime date) {
    final day = DateUtils.dateOnly(date);
    return !day.isBefore(startDate) && !day.isAfter(endDate);
  }

  bool get isSingleDay => DateUtils.isSameDay(startDate, endDate);

  String get label => isSingleDay
      ? _formatDate(startDate)
      : '${_formatDate(startDate)} - ${_formatDate(endDate)}';
}

class _DateSuitability {
  const _DateSuitability({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;
}

class _PreStartOperationSummary {
  const _PreStartOperationSummary({
    required this.operations,
    required this.pastCount,
  });

  final List<_PlanningOperation> operations;
  final int pastCount;

  bool get hasOperations => operations.isNotEmpty;
  bool get hasPastOperations => pastCount > 0;

  String get countLabel {
    final count = operations.length;
    final noun = count > 1 ? 'tâches de préparation' : 'tâche de préparation';
    return '$count $noun';
  }
}

class _SetupWindow {
  const _SetupWindow({
    required this.label,
    required this.startMonth,
    required this.startDay,
    required this.endMonth,
    required this.endDay,
    this.options = const [],
  });

  final String label;
  final int startMonth;
  final int startDay;
  final int endMonth;
  final int endDay;
  final List<String> options;

  bool appliesTo(String? option) {
    if (options.isEmpty) return true;
    final normalizedOption = _normalize(option ?? '');
    if (normalizedOption.isEmpty ||
        normalizedOption.contains('je ne sais pas')) {
      return true;
    }
    return options.any((item) => _normalize(item) == normalizedOption);
  }

  _ConcreteSetupWindow forYear(int year) {
    final start = DateTime(year, startMonth, startDay);
    var end = DateTime(year, endMonth, endDay);
    if (end.isBefore(start)) {
      end = DateTime(year + 1, endMonth, endDay);
    }
    return _ConcreteSetupWindow(definition: this, start: start, end: end);
  }
}

class _ConcreteSetupWindow {
  const _ConcreteSetupWindow({
    required this.definition,
    required this.start,
    required this.end,
  });

  final _SetupWindow definition;
  final DateTime start;
  final DateTime end;

  String get label => definition.label;

  bool contains(DateTime date) {
    final value = DateUtils.dateOnly(date);
    return !value.isBefore(start) && !value.isAfter(end);
  }

  String get displayLabel => '${_formatDate(start)} - ${_formatDate(end)}';
}

class _StartDateValidationResult {
  const _StartDateValidationResult({
    required this.isValid,
    required this.message,
    required this.windows,
    this.suggestedDate,
  });

  final bool isValid;
  final String message;
  final DateTime? suggestedDate;
  final List<_ConcreteSetupWindow> windows;
}

const _unset = Object();

const _manualOperationCategories = <String>[
  'Préparation du sol',
  'Semis & plantation',
  'Irrigation',
  'Fertilisation',
  'Traitement phytosanitaire',
  'Entretien cultural',
  'Surveillance',
  'Récolte',
  'Autre',
];

final _templates = <_PlanningTemplate>[
  _PlanningTemplate(
    cultureName: 'Pomme de terre',
    startLabel: 'Date de plantation',
    modelStart: _date(2026, 2, 15),
    optimalWindow: '01/02/2026 - 31/03/2026',
    harvestLabel: '15/06/2026',
    setupWindows: [
      _SetupWindow(
        label: 'Culture de saison',
        startMonth: 2,
        startDay: 1,
        endMonth: 3,
        endDay: 31,
        options: ['Culture de saison'],
      ),
      _SetupWindow(
        label: 'Arriere-saison',
        startMonth: 7,
        startDay: 15,
        endMonth: 9,
        endDay: 30,
        options: ['Arriere-saison'],
      ),
      _SetupWindow(
        label: 'Primeur',
        startMonth: 10,
        startDay: 15,
        endMonth: 12,
        endDay: 15,
        options: ['Primeur'],
      ),
    ],
    extraQuestion: 'Type de campagne',
    extraOptions: [
      'Culture de saison',
      'Arriere-saison',
      'Primeur',
      'Je ne sais pas',
    ],
    operations: [
      _OperationDefinition(
        title: 'Travail profond du sol',
        operationCode: 'POTATO_SOIL_PREPARATION_AND_BASE_FERTILIZATION',
        modelDate: _date(2026, 1, 15),
        modelIntervalStart: _date(2026, 1, 10),
        modelIntervalEnd: _date(2026, 2, 5),
        description:
            'Labour profond, ameublissement du sol et préparation d une structure favorable au développement des tubercules.',
      ),
      _OperationDefinition(
        title: 'Fumure de fond',
        operationCode: 'POTATO_SOIL_PREPARATION_AND_BASE_FERTILIZATION',
        modelDate: _date(2026, 2, 1),
        modelIntervalStart: _date(2026, 1, 25),
        modelIntervalEnd: _date(2026, 2, 12),
        description:
            'Apport organique ou mineral avant plantation selon l analyse du sol.',
      ),
      _OperationDefinition(
        title: 'Préparation et tri des tubercules-semences',
        operationCode: 'POTATO_SEED_TUBER_PREPARATION',
        modelDate: _date(2026, 2, 10),
        modelIntervalStart: _date(2026, 2, 1),
        modelIntervalEnd: _date(2026, 2, 14),
        description:
            'Contrôler les tubercules-semences et conserver uniquement les semences saines avant la plantation.',
      ),
      _OperationDefinition(
        title: 'Plantation des tubercules',
        operationCode: 'POTATO_PLANTING',
        modelDate: _date(2026, 2, 15),
        modelIntervalStart: _date(2026, 2, 1),
        modelIntervalEnd: _date(2026, 3, 31),
        description:
            'Installer les tubercules semences à profondeur régulière avec un bon contact sol-tubercule.',
      ),
      _OperationDefinition(
        title: 'Levee et installation',
        modelDate: _date(2026, 3, 1),
        modelEndDate: _date(2026, 3, 15),
        modelIntervalStart: _date(2026, 2, 15),
        modelIntervalEnd: _date(2026, 3, 15),
        description:
            'Surveiller la levee, l humidite du sol et les manques de reprise.',
      ),
      _OperationDefinition(
        title: 'Premier binage',
        operationCode: 'POTATO_FIRST_HOEING',
        modelDate: _date(2026, 3, 25),
        modelIntervalStart: _date(2026, 3, 20),
        modelIntervalEnd: _date(2026, 3, 30),
        description:
            'Eliminer les adventices et casser la croute superficielle.',
      ),
      _OperationDefinition(
        title: 'Premier buttage',
        operationCode: 'POTATO_FIRST_HILLING',
        modelDate: _date(2026, 4, 1),
        modelIntervalStart: _date(2026, 3, 28),
        modelIntervalEnd: _date(2026, 4, 8),
        description:
            'Ramener la terre autour des plants pour proteger les tubercules.',
      ),
      _OperationDefinition(
        title: 'Irrigation mi-croissance',
        operationCode: 'POTATO_MID_GROWTH_IRRIGATION',
        modelDate: _date(2026, 3, 27),
        modelIntervalStart: _date(2026, 3, 20),
        modelIntervalEnd: _date(2026, 4, 5),
        description:
            'Maintenir une humidite reguliere pendant l installation végétative.',
      ),
      _OperationDefinition(
        title: 'Debut tuberisation',
        modelDate: _date(2026, 4, 12),
        description:
            'Phase sensible au stress hydrique. Contrôler l’humidité et l’état sanitaire.',
      ),
      _OperationDefinition(
        title: 'Irrigation tuberisation',
        operationCode: 'POTATO_TUBERIZATION_IRRIGATION',
        modelDate: _date(2026, 4, 15),
        modelIntervalStart: _date(2026, 4, 12),
        modelIntervalEnd: _date(2026, 4, 25),
        description:
            'Apporter l eau necessaire pour accompagner la formation des tubercules.',
      ),
      _OperationDefinition(
        title: 'Deuxieme buttage',
        operationCode: 'POTATO_SECOND_HILLING',
        modelDate: _date(2026, 4, 20),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 4, 25),
        description:
            'Renforcer les buttes et limiter l’exposition des tubercules à la lumière.',
      ),
      _OperationDefinition(
        title: 'Premier apport de couverture N + K',
        operationCode: 'POTATO_FIRST_TOP_DRESSING',
        modelDate: _date(2026, 4, 5),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 4, 12),
        description:
            'Apport fertilisant en cours de culture pour soutenir la croissance active des plants.',
      ),
      _OperationDefinition(
        title: 'Deuxieme binage',
        operationCode: 'POTATO_SECOND_HOEING',
        modelDate: _date(2026, 4, 10),
        modelIntervalStart: _date(2026, 4, 5),
        modelIntervalEnd: _date(2026, 4, 18),
        description:
            'Poursuivre l’entretien du sol et limiter les adventices avant les phases sensibles.',
      ),
      _OperationDefinition(
        title: 'Grossissement tubercules',
        modelDate: _date(2026, 5, 1),
        description:
            'Debut du grossissement actif. Suivre les besoins hydriques et nutritifs.',
      ),
      _OperationDefinition(
        title: 'Irrigation grossissement',
        operationCode: 'POTATO_BULKING_IRRIGATION',
        modelDate: _date(2026, 5, 5),
        modelIntervalStart: _date(2026, 5, 1),
        modelIntervalEnd: _date(2026, 5, 20),
        description:
            'Eviter les alternances secheresse-exces d eau pendant le grossissement.',
      ),
      _OperationDefinition(
        title: 'Apport potassique de couverture',
        operationCode: 'POTATO_POTASSIUM_TOP_DRESSING',
        modelDate: _date(2026, 5, 10),
        modelIntervalStart: _date(2026, 5, 1),
        modelIntervalEnd: _date(2026, 5, 18),
        description:
            'Apporter le potassium prévu pour accompagner le grossissement et la qualité des tubercules.',
      ),
      _OperationDefinition(
        title: 'Surveillance mildiou et pucerons',
        modelDate: _date(2026, 4, 20),
        modelEndDate: _date(2026, 5, 31),
        modelIntervalStart: _date(2026, 3, 15),
        modelIntervalEnd: _date(2026, 5, 31),
        description:
            'Observer les symptômes, la météo favorable aux maladies et la presence de ravageurs.',
      ),
      _OperationDefinition(
        title: 'Arret irrigation',
        operationCode: 'POTATO_STOP_IRRIGATION',
        modelDate: _date(2026, 5, 31),
        description:
            'Arrêter ou réduire fortement les irrigations avant la récolte pour faciliter l’arrachage.',
      ),
      _OperationDefinition(
        title: 'Récolte',
        operationCode: 'POTATO_HARVEST',
        modelDate: _date(2026, 6, 15),
        modelIntervalStart: _date(2026, 6, 10),
        modelIntervalEnd: _date(2026, 6, 25),
        description:
            'Récolter lorsque les tubercules sont formes et que la peau est suffisamment ferme.',
      ),
      _OperationDefinition(
        title: 'Tri et stockage',
        modelDate: _date(2026, 6, 18),
        modelEndDate: _date(2026, 6, 30),
        modelIntervalStart: _date(2026, 6, 15),
        modelIntervalEnd: _date(2026, 6, 30),
        description:
            'Trier, eliminer les tubercules abimes et stocker dans un local propre et aere.',
      ),
    ],
  ),
  _PlanningTemplate(
    cultureName: 'Betterave potagere',
    startLabel: 'Date de semis',
    modelStart: _date(2026, 4, 15),
    optimalWindow: '01/04/2026 - 30/06/2026',
    harvestLabel: '28/08/2026',
    setupWindows: [
      _SetupWindow(
        label: 'Mise en place recommandée',
        startMonth: 4,
        startDay: 1,
        endMonth: 6,
        endDay: 30,
      ),
    ],
    extraQuestion: "Mode d’installation",
    extraOptions: ['Semis direct au champ', 'Plantation de jeunes plants'],
    operations: [
      _OperationDefinition(
        title: 'Préparation du sol',
        operationCode: 'BEET_SOIL_PREPARATION',
        modelDate: _date(2026, 4, 1),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 4, 14),
        description:
            'Préparer un lit de semences fin, profond et bien nivelé pour favoriser une levée homogène.',
      ),
      _OperationDefinition(
        title: 'Fumure de fond',
        operationCode: 'BEET_SOIL_PREPARATION',
        modelDate: _date(2026, 4, 1),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 4, 14),
        description:
            'Apporter la fumure de fond avant semis selon la fertilite du sol.',
      ),
      _OperationDefinition(
        title: 'Trempage des glomérules',
        operationCode: 'BEET_SEED_SOAKING',
        modelDate: _date(2026, 4, 14),
        modelIntervalStart: _date(2026, 4, 13),
        modelIntervalEnd: _date(2026, 4, 15),
        description:
            'Humidifier les glomérules juste avant le semis pour favoriser une levée plus régulière.',
      ),
      _OperationDefinition(
        title: 'Semis direct',
        operationCode: 'BEET_DIRECT_SOWING',
        modelDate: _date(2026, 4, 15),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 6, 30),
        description:
            'Semer en lignes regulieres avec une profondeur adaptee et un bon rappuyage.',
      ),
      _OperationDefinition(
        title: 'Roulage après semis',
        operationCode: 'BEET_ROLLING_AFTER_SOWING',
        modelDate: _date(2026, 4, 16),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 4, 18),
        description:
            'Rappuyer légèrement le sol après le semis pour améliorer le contact sol-semence.',
      ),
      _OperationDefinition(
        title: 'Irrigation de levee',
        modelDate: _date(2026, 4, 15),
        modelEndDate: _date(2026, 4, 30),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 4, 30),
        description:
            'Maintenir le sol humide jusqu’à la levée sans provoquer de battance.',
      ),
      _OperationDefinition(
        title: 'Levee',
        modelDate: _date(2026, 4, 30),
        modelIntervalStart: _date(2026, 4, 25),
        modelIntervalEnd: _date(2026, 5, 5),
        description:
            'Vérifier la densité de levée et identifier les zones à surveiller.',
      ),
      _OperationDefinition(
        title: 'Premier eclaircissage',
        operationCode: 'BEET_FIRST_THINNING',
        modelDate: _date(2026, 5, 10),
        modelIntervalStart: _date(2026, 5, 5),
        modelIntervalEnd: _date(2026, 5, 15),
        description:
            'Reduire la densite pour laisser assez d espace au grossissement des racines.',
      ),
      _OperationDefinition(
        title: 'Deuxieme eclaircissage',
        operationCode: 'BEET_SECOND_THINNING',
        modelDate: _date(2026, 5, 25),
        modelIntervalStart: _date(2026, 5, 20),
        modelIntervalEnd: _date(2026, 5, 30),
        description:
            'Corriger la densite finale et supprimer les plants faibles.',
      ),
      _OperationDefinition(
        title: 'Apport de couverture',
        operationCode: 'BEET_TOP_DRESSING_NK',
        modelDate: _date(2026, 5, 25),
        modelIntervalStart: _date(2026, 5, 20),
        modelIntervalEnd: _date(2026, 6, 5),
        description:
            'Apporter une fertilisation de couverture en fonction de la vigueur de la culture.',
      ),
      _OperationDefinition(
        title: 'Binage et desherbage',
        operationCode: 'BEET_HOEING_OR_HILLING',
        modelDate: _date(2026, 6, 1),
        modelIntervalStart: _date(2026, 5, 25),
        modelIntervalEnd: _date(2026, 6, 5),
        description:
            'Limiter la concurrence des adventices et aerer la surface du sol.',
      ),
      _OperationDefinition(
        title: 'Debut grossissement racines',
        modelDate: _date(2026, 6, 15),
        description:
            'Surveiller l alimentation hydrique et eviter les stress pendant la formation des racines.',
      ),
      _OperationDefinition(
        title: 'Apport potassique',
        operationCode: 'BEET_POTASSIUM_ROOT_ENLARGEMENT',
        modelDate: _date(2026, 6, 25),
        modelIntervalStart: _date(2026, 6, 20),
        modelIntervalEnd: _date(2026, 7, 5),
        description:
            'Soutenir la qualité et le grossissement des racines avec un apport potassique raisonné.',
      ),
      _OperationDefinition(
        title: 'Apport de bore',
        modelDate: _date(2026, 7, 1),
        modelIntervalStart: _date(2026, 6, 25),
        modelIntervalEnd: _date(2026, 7, 10),
        description:
            'Intervenir si le risque de carence en bore est identifie.',
      ),
      _OperationDefinition(
        title: 'Grossissement actif',
        modelDate: _date(2026, 7, 1),
        modelEndDate: _date(2026, 8, 15),
        modelIntervalStart: _date(2026, 7, 1),
        modelIntervalEnd: _date(2026, 8, 15),
        description:
            'Maintenir une irrigation reguliere et suivre le calibre des racines.',
      ),
      _OperationDefinition(
        title: 'Surveillance maladies',
        modelDate: _date(2026, 7, 10),
        modelEndDate: _date(2026, 8, 20),
        modelIntervalStart: _date(2026, 6, 1),
        modelIntervalEnd: _date(2026, 8, 20),
        description:
            'Observer la cercosporiose, le mildiou et les symptômes foliaires.',
      ),
      _OperationDefinition(
        title: 'Contrôle du calibre',
        modelDate: _date(2026, 8, 15),
        description: 'Vérifier la taille commerciale et programmer la récolte.',
      ),
      _OperationDefinition(
        title: 'Récolte',
        operationCode: 'BEET_HARVEST',
        modelDate: _date(2026, 8, 28),
        modelIntervalStart: _date(2026, 8, 20),
        modelIntervalEnd: _date(2026, 9, 5),
        description:
            'Récolter les racines au calibre souhaite en limitant les blessures.',
      ),
      _OperationDefinition(
        title: 'Tri et conservation',
        modelDate: _date(2026, 8, 30),
        modelEndDate: _date(2026, 9, 5),
        modelIntervalStart: _date(2026, 8, 28),
        modelIntervalEnd: _date(2026, 9, 5),
        description:
            'Trier les racines, retirer les produits abimes et stocker dans de bonnes conditions.',
      ),
    ],
  ),
  _PlanningTemplate(
    cultureName: 'Oignon',
    startLabel: 'Date de repiquage',
    modelStart: _date(2026, 11, 1),
    optimalWindow: '15/10/2026 - 30/11/2026',
    harvestLabel: '04/06/2027',
    setupWindows: [
      _SetupWindow(
        label: 'Repiquage d automne',
        startMonth: 10,
        startDay: 15,
        endMonth: 11,
        endDay: 30,
      ),
    ],
    extraQuestion: 'Objectif de production',
    extraOptions: ['Vente en frais', 'Conservation / stockage'],
    operations: [
      _OperationDefinition(
        title: 'Préparation du sol',
        operationCode: 'ONION_SOIL_PREPARATION',
        modelDate: _date(2026, 10, 15),
        modelIntervalStart: _date(2026, 10, 10),
        modelIntervalEnd: _date(2026, 10, 25),
        description:
            'Préparer la parcelle définitive avec un sol bien émietté et drainé.',
      ),
      _OperationDefinition(
        title: 'Fumure de fond',
        operationCode: 'ONION_SOIL_PREPARATION',
        modelDate: _date(2026, 10, 20),
        modelIntervalStart: _date(2026, 10, 15),
        modelIntervalEnd: _date(2026, 10, 30),
        description:
            'Apporter les elements de base avant repiquage selon les besoins de la parcelle.',
      ),
      _OperationDefinition(
        title: 'Repiquage',
        operationCode: 'ONION_TRANSPLANTING',
        modelDate: _date(2026, 11, 1),
        modelIntervalStart: _date(2026, 10, 15),
        modelIntervalEnd: _date(2026, 11, 30),
        description:
            'Repiquer les plants sains avec un espacement regulier et arroser apres plantation.',
      ),
      _OperationDefinition(
        title: 'Irrigation reprise',
        operationCode: 'ONION_ESTABLISHMENT_IRRIGATION',
        modelDate: _date(2026, 11, 1),
        modelEndDate: _date(2026, 11, 20),
        modelIntervalStart: _date(2026, 11, 1),
        modelIntervalEnd: _date(2026, 11, 20),
        description:
            'Assurer la reprise par des irrigations legeres et regulieres.',
      ),
      _OperationDefinition(
        title: 'Premier binage',
        modelDate: _date(2026, 12, 1),
        modelIntervalStart: _date(2026, 11, 25),
        modelIntervalEnd: _date(2026, 12, 10),
        description:
            'Desherber et aerer la surface du sol sans blesser les racines.',
      ),
      _OperationDefinition(
        title: 'Apport azote couverture',
        operationCode: 'ONION_FRACTIONATED_NK_APPLICATION',
        modelDate: _date(2026, 12, 15),
        modelIntervalStart: _date(2026, 12, 10),
        modelIntervalEnd: _date(2026, 12, 25),
        description:
            'Soutenir la croissance végétative avec un apport raisonné.',
      ),
      _OperationDefinition(
        title: 'Deuxieme binage',
        modelDate: _date(2027, 1, 10),
        modelIntervalStart: _date(2027, 1, 5),
        modelIntervalEnd: _date(2027, 1, 20),
        description:
            'Maintenir la parcelle propre et limiter la competition des adventices.',
      ),
      _OperationDefinition(
        title: 'Debut bulbaison',
        modelDate: _date(2027, 3, 1),
        description:
            'Phase sensible : suivre l eau, l azote et l etat sanitaire.',
      ),
      _OperationDefinition(
        title: 'Irrigation bulbaison',
        modelDate: _date(2027, 3, 5),
        modelEndDate: _date(2027, 4, 20),
        modelIntervalStart: _date(2027, 3, 1),
        modelIntervalEnd: _date(2027, 4, 25),
        description:
            'Maintenir une humidite reguliere pour favoriser le grossissement des bulbes.',
      ),
      _OperationDefinition(
        title: 'Surveillance thrips et mildiou',
        modelDate: _date(2027, 3, 10),
        modelEndDate: _date(2027, 5, 15),
        modelIntervalStart: _date(2027, 3, 1),
        modelIntervalEnd: _date(2027, 5, 15),
        description:
            'Observer les attaques de thrips, les tâches foliaires et les conditions favorables au mildiou.',
      ),
      _OperationDefinition(
        title: 'Arret irrigation',
        operationCode: 'ONION_STOP_IRRIGATION_BEFORE_HARVEST',
        modelDate: _date(2027, 5, 20),
        description:
            'Reduire puis arreter l irrigation pour favoriser la maturation et le sechage.',
      ),
      _OperationDefinition(
        title: 'Récolte',
        operationCode: 'ONION_HARVEST',
        modelDate: _date(2027, 6, 4),
        modelIntervalStart: _date(2027, 5, 25),
        modelIntervalEnd: _date(2027, 6, 15),
        description:
            'Récolter lorsque les feuilles sont couchees et que les bulbes sont murs.',
      ),
      _OperationDefinition(
        title: 'Sechage et stockage',
        operationCode: 'ONION_CURING',
        modelDate: _date(2027, 6, 5),
        modelEndDate: _date(2027, 6, 20),
        modelIntervalStart: _date(2027, 6, 4),
        modelIntervalEnd: _date(2027, 6, 20),
        description:
            'Secher les bulbes, trier et stocker dans un endroit sec et aere.',
      ),
      _OperationDefinition(
        title: 'Mise en conservation',
        operationCode: 'ONION_STORAGE',
        modelDate: _date(2027, 6, 20),
        modelIntervalStart: _date(2027, 6, 15),
        modelIntervalEnd: _date(2027, 6, 25),
        description:
            'Stocker les bulbes suffisamment ressuyés dans un local propre, sec et aéré.',
      ),
    ],
  ),
  _PlanningTemplate(
    cultureName: 'Carotte',
    startLabel: 'Date de semis',
    modelStart: _date(2026, 2, 15),
    optimalWindow: '01/02/2026 - 30/11/2026',
    harvestLabel: '16/05/2026',
    setupWindows: [
      _SetupWindow(
        label: 'Semis possible',
        startMonth: 2,
        startDay: 1,
        endMonth: 11,
        endDay: 30,
      ),
    ],
    operations: [
      _OperationDefinition(
        title: 'Préparation du sol',
        operationCode: 'CARROT_DEEP_SOIL_PREPARATION',
        modelDate: _date(2026, 2, 1),
        modelIntervalStart: _date(2026, 1, 25),
        modelIntervalEnd: _date(2026, 2, 14),
        description:
            'Préparer un sol profond, meuble et sans cailloux pour éviter les racines déformées.',
      ),
      _OperationDefinition(
        title: 'Fumure de fond',
        operationCode: 'CARROT_BASE_FERTILIZATION',
        modelDate: _date(2026, 2, 5),
        modelIntervalStart: _date(2026, 1, 25),
        modelIntervalEnd: _date(2026, 2, 14),
        description: 'Apporter une fumure equilibree sans exces d azote.',
      ),
      _OperationDefinition(
        title: 'Humidification du sol avant semis',
        operationCode: 'CARROT_PRE_SOWING_SOIL_WETTING',
        modelDate: _date(2026, 2, 14),
        modelIntervalStart: _date(2026, 2, 10),
        modelIntervalEnd: _date(2026, 2, 15),
        description:
            'Apporter une humidité suffisante au lit de semences lorsque le sol est trop sec.',
      ),
      _OperationDefinition(
        title: 'Semis direct',
        operationCode: 'CARROT_DIRECT_SOWING',
        modelDate: _date(2026, 2, 15),
        modelIntervalStart: _date(2026, 2, 1),
        modelIntervalEnd: _date(2026, 11, 30),
        description:
            'Semer peu profond en lignes regulieres et maintenir le sol humide.',
      ),
      _OperationDefinition(
        title: 'Roulage après semis',
        operationCode: 'CARROT_ROLLING_AFTER_SOWING',
        modelDate: _date(2026, 2, 16),
        modelIntervalStart: _date(2026, 2, 15),
        modelIntervalEnd: _date(2026, 2, 18),
        description:
            'Rappuyer légèrement le sol après le semis pour améliorer le contact graine-terre.',
      ),
      _OperationDefinition(
        title: 'Irrigation de levee',
        modelDate: _date(2026, 2, 15),
        modelEndDate: _date(2026, 3, 5),
        modelIntervalStart: _date(2026, 2, 15),
        modelIntervalEnd: _date(2026, 3, 5),
        description: 'Assurer une humidite constante pendant la germination.',
      ),
      _OperationDefinition(
        title: 'Levee',
        modelDate: _date(2026, 3, 5),
        modelIntervalStart: _date(2026, 3, 1),
        modelIntervalEnd: _date(2026, 3, 10),
        description:
            'Vérifier la levee, la densite et l homogeneite des lignes.',
      ),
      _OperationDefinition(
        title: 'Premier eclaircissage',
        modelDate: _date(2026, 3, 20),
        modelIntervalStart: _date(2026, 3, 15),
        modelIntervalEnd: _date(2026, 3, 25),
        description: 'Eclaircir pour limiter la concurrence entre les racines.',
      ),
      _OperationDefinition(
        title: 'Desherbage',
        modelDate: _date(2026, 3, 25),
        modelIntervalStart: _date(2026, 3, 15),
        modelIntervalEnd: _date(2026, 4, 10),
        description: 'Maintenir la parcelle propre, surtout en debut de cycle.',
      ),
      _OperationDefinition(
        title: 'Deuxieme eclaircissage',
        modelDate: _date(2026, 4, 5),
        modelIntervalStart: _date(2026, 3, 30),
        modelIntervalEnd: _date(2026, 4, 10),
        description:
            'Ajuster la densite finale pour obtenir un calibre regulier.',
      ),
      _OperationDefinition(
        title: 'Apport de couverture N + K',
        operationCode: 'CARROT_TOP_DRESSING_NK',
        modelDate: _date(2026, 4, 1),
        modelIntervalStart: _date(2026, 3, 25),
        modelIntervalEnd: _date(2026, 4, 10),
        description:
            'Apport fertilisant pour accompagner le développement de la culture.',
      ),
      _OperationDefinition(
        title: 'Debut grossissement racines',
        modelDate: _date(2026, 4, 15),
        description:
            'Surveiller l humidite du sol et eviter les stress hydriques.',
      ),
      _OperationDefinition(
        title: 'Apport potassique',
        operationCode: 'CARROT_POTASSIUM_ROOT_ENLARGEMENT',
        modelDate: _date(2026, 4, 18),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 4, 25),
        description:
            'Apporter le potassium prévu lorsque les racines commencent à grossir.',
      ),
      _OperationDefinition(
        title: 'Irrigation grossissement',
        modelDate: _date(2026, 4, 20),
        modelEndDate: _date(2026, 5, 5),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 5, 10),
        description:
            'Arroser regulierement pour un grossissement homogene des racines.',
      ),
      _OperationDefinition(
        title: 'Surveillance alternariose et mouche',
        modelDate: _date(2026, 4, 20),
        modelEndDate: _date(2026, 5, 15),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 5, 15),
        description:
            'Observer le feuillage et les symptômes d attaque de mouche de la carotte.',
      ),
      _OperationDefinition(
        title: 'Contrôle du calibre',
        modelDate: _date(2026, 5, 10),
        description:
            'Vérifier le calibre avant récolte et organiser la main-d’œuvre.',
      ),
      _OperationDefinition(
        title: 'Récolte',
        operationCode: 'CARROT_HARVEST',
        modelDate: _date(2026, 5, 16),
        modelIntervalStart: _date(2026, 5, 10),
        modelIntervalEnd: _date(2026, 5, 25),
        description:
            'Récolter à maturité en évitant les blessures sur les racines.',
      ),
      _OperationDefinition(
        title: 'Tri et conservation',
        modelDate: _date(2026, 5, 18),
        modelEndDate: _date(2026, 5, 25),
        modelIntervalStart: _date(2026, 5, 16),
        modelIntervalEnd: _date(2026, 5, 25),
        description:
            'Trier, laver si necessaire et conserver dans des conditions fraiches.',
      ),
    ],
  ),
];

_PlanningTemplate? _templateForCulture(String? culture) {
  final normalized = _normalize(culture ?? '');
  if (normalized.isEmpty) return null;
  if (normalized.contains('pomme de terre')) return _templates[0];
  if (normalized.contains('betterave')) return _templates[1];
  if (normalized.contains('oignon')) return _templates[2];
  if (normalized.contains('carotte')) return _templates[3];
  return null;
}

bool _supportsGeneratedPlanning(String? culture) {
  final normalized = _normalize(culture ?? '');
  return normalized.contains('oignon') ||
      normalized.contains('tomate') ||
      normalized.contains('pomme de terre') ||
      normalized.contains('courge') ||
      normalized.contains('courgette');
}

bool _isSquashCulture(String? culture) {
  final normalized = _normalize(culture ?? '');
  return normalized.contains('courge') || normalized.contains('courgette');
}

String _j0LabelForCulture(String? culture) {
  final normalized = _normalize(culture ?? '');
  if (normalized.contains('oignon')) return 'Date de repiquage au champ';
  if (normalized.contains('tomate')) return 'Date de transplantation au champ';
  if (normalized.contains('pomme de terre')) {
    return 'Date de plantation des tubercules au champ';
  }
  if (normalized.contains('courge') || normalized.contains('courgette')) {
    return 'Date de semis direct au champ';
  }
  return 'Date de départ';
}

InputDecoration _fieldDecoration({String? hintText}) {
  return InputDecoration(
    hintText: hintText,
    hintStyle: const TextStyle(
      color: AppColors.muted,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
    filled: true,
    fillColor: AppColors.fieldFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.fieldBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}

const _labelStyle = TextStyle(
  color: AppColors.primaryDark,
  fontSize: 13,
  fontWeight: FontWeight.w800,
);

int _sortOperation(_PlanningOperation a, _PlanningOperation b) {
  return a.startDate.compareTo(b.startDate);
}

int _sortStage(_CropStage a, _CropStage b) {
  return a.startDate.compareTo(b.startDate);
}

List<_CropStage> _stagesForCalendar({
  required _PlanningParcel parcel,
  required List<_PlanningOperation> operations,
  required DateTime fallbackStart,
}) {
  final template = _templateForCulture(parcel.culture);
  if (template == null) return const [];
  final inferredStart = _inferTemplateStartDateFromOperations(
    template: template,
    operations: operations,
    fallbackStart: fallbackStart,
  );
  return template.buildStages(inferredStart);
}

List<_PlanningOperation> _generatedOperationsFromPlan(
  Map<String, dynamic> plan,
  _PlanningParcel parcel,
) {
  final raw = plan['operations'];
  if (raw is! List) return const <_PlanningOperation>[];
  return raw
      .whereType<Map<String, dynamic>>()
      .map((json) => _PlanningOperation.fromGeneratedBackend(json, parcel))
      .toList();
}

List<_CropStage> _generatedStagesFromPlan(Map<String, dynamic> plan) {
  final raw = plan['stades'];
  if (raw is! List) return const <_CropStage>[];
  return raw.whereType<Map<String, dynamic>>().map((json) {
    final name = _cleanText(json['nom_stade']);
    return _CropStage(
      name: name.isEmpty ? 'Stade de culture' : name,
      startDate: _parseDate(json['date_debut_estimee']),
      endDate: _parseDate(json['date_fin_estimee']),
      description: _cleanText(json['description_simple']).isEmpty
          ? 'Stade informatif du développement de la culture.'
          : _cleanText(json['description_simple']),
      precision: _cleanText(json['importance_informative']).isEmpty
          ? 'informatif'
          : _cleanText(json['importance_informative']),
    );
  }).toList()..sort(_sortStage);
}

DateTime _inferTemplateStartDateFromOperations({
  required _PlanningTemplate template,
  required List<_PlanningOperation> operations,
  required DateTime fallbackStart,
}) {
  if (operations.isEmpty) return DateUtils.dateOnly(fallbackStart);

  final definitions = template.operations.where((definition) {
    return _isActionableOperationTitle(definition.title);
  }).toList();
  final startLabel = _normalize(template.startLabel);

  for (final preferSetupOperation in [true, false]) {
    for (final operation in operations) {
      final definition = _matchingOperationDefinition(
        template: template,
        operation: operation,
        preferSetupOperation: preferSetupOperation,
        definitions: definitions,
        startLabel: startLabel,
      );
      if (definition == null) continue;
      final offset = definition.modelDate.difference(template.modelStart);
      return DateUtils.dateOnly(operation.startDate.subtract(offset));
    }
  }

  return DateUtils.dateOnly(fallbackStart);
}

_OperationDefinition? _matchingOperationDefinition({
  required _PlanningTemplate template,
  required _PlanningOperation operation,
  bool preferSetupOperation = false,
  List<_OperationDefinition>? definitions,
  String? startLabel,
}) {
  final normalizedTitle = _normalize(operation.title);
  final setupLabel = startLabel ?? _normalize(template.startLabel);
  final activeDefinitions =
      definitions ??
      template.operations.where((definition) {
        return _isActionableOperationTitle(definition.title);
      }).toList();

  final looksLikeSetup =
      normalizedTitle.contains('semis') ||
      normalizedTitle.contains('plantation') ||
      normalizedTitle.contains('repiquage');
  if (preferSetupOperation && !looksLikeSetup) return null;
  if (preferSetupOperation &&
      setupLabel.contains('semis') &&
      !normalizedTitle.contains('semis')) {
    return null;
  }
  if (preferSetupOperation &&
      setupLabel.contains('plantation') &&
      !normalizedTitle.contains('plantation')) {
    return null;
  }
  if (preferSetupOperation &&
      setupLabel.contains('repiquage') &&
      !normalizedTitle.contains('repiquage')) {
    return null;
  }

  for (final definition in activeDefinitions) {
    if (_normalize(definition.title) == normalizedTitle) {
      return definition;
    }
  }
  return null;
}

List<String> _rotationAlerts(_PlanningParcel parcel) {
  final culture = _normalize(parcel.culture ?? '');
  final previous = _normalize(parcel.previousCrop ?? '');
  if (culture.isEmpty || previous.isEmpty || previous.contains('je ne sais')) {
    return const [];
  }

  if (culture.contains('pomme de terre') &&
      (previous.contains('pomme de terre') ||
          previous.contains('tomate') ||
          previous.contains('poivron') ||
          previous.contains('aubergine'))) {
    return const [
      'Alerte rotation : la précédente culture appartient à la famille des Solanacées. Une répétition trop rapprochée peut accroître les risques sanitaires.',
    ];
  }

  if (culture.contains('carotte') && previous.contains('carotte')) {
    return const [
      'Alerte rotation : la carotte ne devrait pas revenir trop rapidement sur la meme parcelle.',
    ];
  }

  if (culture.contains('carotte') && previous.contains('luzerne')) {
    return const [
      'Alerte agronomique : risque de cavites racinaires pour la carotte apres luzerne.',
    ];
  }

  return const [];
}

String _categoryForOperation(String title) {
  final normalized = _normalize(title);
  if (normalized.contains('irrigation')) return 'Irrigation';
  if (normalized.contains('preparation') ||
      normalized.contains('travail profond') ||
      normalized.contains('labour') ||
      normalized.contains('roulage')) {
    return 'Travail du sol';
  }
  if (normalized.contains('fumure') ||
      normalized.contains('fertil') ||
      normalized.contains('azote') ||
      normalized.contains('potass') ||
      normalized.contains('bore')) {
    return 'Fertilisation';
  }
  if (normalized.contains('recolte') ||
      normalized.contains('tri') ||
      normalized.contains('stock') ||
      normalized.contains('conservation') ||
      normalized.contains('sechage')) {
    return 'Récolte et post-récolte';
  }
  if (normalized.contains('surveillance') ||
      normalized.contains('mildiou') ||
      normalized.contains('thrips')) {
    return 'Suivi sanitaire';
  }
  if (normalized.contains('semis') ||
      normalized.contains('plantation') ||
      normalized.contains('repiquage') ||
      normalized.contains('trempage')) {
    return 'Mise en place';
  }
  if (normalized.contains('binage') ||
      normalized.contains('desherbage') ||
      normalized.contains('eclaircissage') ||
      normalized.contains('buttage')) {
    return 'Entretien cultural';
  }
  return 'Opération culturale';
}

IconData _iconForCategory(String category) {
  final normalized = _normalize(category);
  if (normalized.contains('irrigation')) return Icons.water_drop_outlined;
  if (normalized.contains('fertil')) return Icons.science_outlined;
  if (normalized.contains('recolte')) return Icons.inventory_2_outlined;
  if (normalized.contains('surveillance') || normalized.contains('sanitaire')) {
    return Icons.health_and_safety_outlined;
  }
  if (normalized.contains('semis') ||
      normalized.contains('plantation') ||
      normalized.contains('repiquage') ||
      normalized.contains('mise')) {
    return Icons.spa_outlined;
  }
  if (normalized.contains('entretien') ||
      normalized.contains('binage') ||
      normalized.contains('desherbage')) {
    return Icons.grass_outlined;
  }
  if (normalized.contains('sol') || normalized.contains('preparation')) {
    return Icons.agriculture_outlined;
  }
  return Icons.event_note_outlined;
}

String _justificationForOperation(String title) {
  final category = _categoryForOperation(title);
  return switch (category) {
    'Irrigation' =>
      'Opération proposée pour limiter les stress hydriques aux périodes sensibles de la culture.',
    'Fertilisation' =>
      'Opération proposée pour couvrir les besoins nutritifs sans concentrer les apports au même moment.',
    'Suivi sanitaire' =>
      'Opération proposée pour détecter rapidement les maladies ou ravageurs avant perte de rendement.',
    'Mise en place' =>
      'Opération proposée à partir de la date de départ et de la fenêtre d’installation recommandée.',
    'Récolte et post-récolte' =>
      'Opération proposée pour organiser la récolte et limiter les pertes après arrachage.',
    _ =>
      'Opération proposée à partir des repères techniques de l’itinéraire cultural.',
  };
}

String _certaintyForOperation(String title) {
  final normalized = _normalize(title);
  if (normalized.contains('surveillance') ||
      normalized.contains('controle') ||
      normalized.contains('maladies')) {
    return 'à confirmer au champ';
  }
  if (normalized.contains('irrigation')) return 'dépend de la météo';
  return 'forte';
}

List<_StageDefinition> _defaultStagesForCulture(String culture) {
  final normalized = _normalize(culture);
  if (normalized.contains('pomme de terre')) {
    return [
      _StageDefinition(
        name: 'Installation / levee',
        modelStart: _date(2026, 2, 15),
        modelEnd: _date(2026, 3, 10),
        description:
            'Mise en place de la culture et emergence progressive des parties aeriennes.',
        precision: 'assez fiable',
      ),
      _StageDefinition(
        name: 'Croissance végétative',
        modelStart: _date(2026, 3, 11),
        modelEnd: _date(2026, 4, 10),
        description: 'Developpement du feuillage et de l appareil vegetatif.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Tuberisation',
        modelStart: _date(2026, 4, 11),
        modelEnd: _date(2026, 4, 20),
        description: 'Debut de formation des tubercules.',
        precision: 'assez fiable',
      ),
      _StageDefinition(
        name: 'Grossissement des tubercules',
        modelStart: _date(2026, 4, 21),
        modelEnd: _date(2026, 5, 31),
        description: 'Accumulation de matiere dans les tubercules.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Maturation',
        modelStart: _date(2026, 6, 1),
        modelEnd: _date(2026, 6, 15),
        description: 'Durcissement de la peau et préparation de la récolte.',
        precision: 'indicatif',
      ),
    ];
  }
  if (normalized.contains('oignon')) {
    return [
      _StageDefinition(
        name: 'Reprise apres repiquage',
        modelStart: _date(2026, 11, 1),
        modelEnd: _date(2026, 11, 20),
        description: 'Les plants se reinstallent au champ.',
        precision: 'assez fiable',
      ),
      _StageDefinition(
        name: 'Croissance végétative',
        modelStart: _date(2026, 11, 21),
        modelEnd: _date(2027, 2, 28),
        description:
            'Développement foliaire avant le démarrage de la bulbaison.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Initiation de la bulbaison',
        modelStart: _date(2027, 3, 1),
        modelEnd: _date(2027, 3, 25),
        description:
            'La formation du bulbe dépend fortement de la variété et de la photopériode.',
        precision: 'dépend fortement de la variété / météo',
      ),
      _StageDefinition(
        name: 'Grossissement du bulbe',
        modelStart: _date(2027, 3, 26),
        modelEnd: _date(2027, 5, 20),
        description: 'Le bulbe augmente de volume.',
        precision: 'dépend fortement de la variété / météo',
      ),
      _StageDefinition(
        name: 'Maturation',
        modelStart: _date(2027, 5, 21),
        modelEnd: _date(2027, 6, 4),
        description: 'Sénescence progressive et préparation à la récolte.',
        precision: 'indicatif',
      ),
    ];
  }
  if (normalized.contains('carotte')) {
    return [
      _StageDefinition(
        name: 'Germination / levee',
        modelStart: _date(2026, 2, 15),
        modelEnd: _date(2026, 3, 10),
        description: 'Sortie progressive des plantules.',
        precision: 'dépend fortement de la variété / météo',
      ),
      _StageDefinition(
        name: 'Developpement foliaire jeune',
        modelStart: _date(2026, 3, 11),
        modelEnd: _date(2026, 4, 5),
        description: 'Mise en place des premieres vraies feuilles.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Debut grossissement des racines',
        modelStart: _date(2026, 4, 6),
        modelEnd: _date(2026, 4, 25),
        description: 'La racine commence à prendre un volume commercial.',
        precision: 'à confirmer au champ',
      ),
      _StageDefinition(
        name: 'Maturation racinaire',
        modelStart: _date(2026, 4, 26),
        modelEnd: _date(2026, 5, 16),
        description: 'Stabilisation du calibre avant récolte.',
        precision: 'indicatif',
      ),
    ];
  }
  if (normalized.contains('betterave')) {
    return [
      _StageDefinition(
        name: 'Germination / reprise',
        modelStart: _date(2026, 4, 15),
        modelEnd: _date(2026, 4, 30),
        description: 'Installation de la culture.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Stade 2-3 feuilles',
        modelStart: _date(2026, 5, 1),
        modelEnd: _date(2026, 5, 14),
        description: 'Stade associe au premier eclaircissage.',
        precision: 'à confirmer au champ',
      ),
      _StageDefinition(
        name: 'Stade 5-6 feuilles',
        modelStart: _date(2026, 5, 15),
        modelEnd: _date(2026, 5, 30),
        description:
            'Stade associé au deuxième éclaircissage et à la fertilisation de couverture.',
        precision: 'à confirmer au champ',
      ),
      _StageDefinition(
        name: 'Grossissement racinaire',
        modelStart: _date(2026, 6, 1),
        modelEnd: _date(2026, 8, 15),
        description: 'Les racines prennent leur volume commercial.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Maturité commerciale',
        modelStart: _date(2026, 8, 16),
        modelEnd: _date(2026, 8, 28),
        description: 'Récolte possible selon le calibre recherche.',
        precision: 'indicatif',
      ),
    ];
  }
  return const [];
}

_DateSuitability? _dateSuitability(
  _PlanningTemplate? template,
  DateTime startDate, {
  String? option,
}) {
  if (template == null) return null;
  final validation = _validateStartDate(
    template: template,
    startDate: startDate,
    option: option,
  );

  if (!validation.isValid) {
    return _DateSuitability(
      message: validation.suggestedDate == null
          ? validation.message
          : '${validation.message}\nDate conseillée : ${_formatDate(validation.suggestedDate!)}.',
      color: AppColors.error,
      icon: Icons.warning_amber_outlined,
    );
  }

  _ConcreteSetupWindow? selectedWindow;
  for (final window in validation.windows) {
    if (window.contains(startDate)) {
      selectedWindow = window;
      break;
    }
  }
  final window =
      selectedWindow?.displayLabel ??
      _optimalWindowForStart(template, startDate);

  return _DateSuitability(
    message:
        'Date compatible pour cette culture. Période conseillée : $window.',
    color: AppColors.primary,
    icon: Icons.check_circle_outline,
  );
}

String? _mainValidationOptionForTemplate(_PlanningTemplate template) {
  if (template.hasCampaignChoices) return null;
  return template.defaultExtraChoice;
}

_StartDateValidationResult _validateStartDate({
  required _PlanningTemplate template,
  required DateTime startDate,
  required String? option,
}) {
  final selected = DateUtils.dateOnly(startDate);
  final windows = _concreteSetupWindowsFor(template, selected, option);
  final windowLabels = _windowListLabel(windows);

  DateTime? suggestedDate() {
    return _nearestValidStartDate(
      template: template,
      requestedDate: selected,
      option: option,
    );
  }

  if (selected.isBefore(_todayDate())) {
    return _StartDateValidationResult(
      isValid: false,
      message:
          "La date choisie est déjà passée. Le calendrier doit commencer avec une date d’installation future ou égale à aujourd’hui.",
      suggestedDate: suggestedDate(),
      windows: windows,
    );
  }

  if (windows.isEmpty) {
    return _StartDateValidationResult(
      isValid: false,
      message:
          "AgriPilot n’a pas encore de période agronomique configurée pour ce choix. Essayez un autre type de campagne ou créez votre itinéraire manuellement.",
      suggestedDate: null,
      windows: windows,
    );
  }

  if (!windows.any((window) => window.contains(selected))) {
    return _StartDateValidationResult(
      isValid: false,
      message:
          "Cette date est hors période compatible pour cette culture. Périodes possibles : $windowLabels.",
      suggestedDate: suggestedDate(),
      windows: windows,
    );
  }

  final operations = template.build(selected);
  final stages = template.buildStages(selected);
  final coherenceIssue = _timelineCoherenceIssue(
    template: template,
    startDate: selected,
    operations: operations,
    stages: stages,
  );
  if (coherenceIssue != null) {
    return _StartDateValidationResult(
      isValid: false,
      message: coherenceIssue,
      suggestedDate: suggestedDate(),
      windows: windows,
    );
  }

  return _StartDateValidationResult(
    isValid: true,
    message:
        'Date compatible. Vous pouvez générér un calendrier cohérent pour cette parcelle.',
    suggestedDate: null,
    windows: windows,
  );
}

String _optimalWindowForStart(_PlanningTemplate template, DateTime startDate) {
  final concreteWindows = _concreteSetupWindowsFor(
    template,
    startDate,
    _mainValidationOptionForTemplate(template),
  );
  for (final window in concreteWindows) {
    if (window.contains(startDate)) return window.displayLabel;
  }

  final parts = template.optimalWindow.split('-');
  if (parts.length < 2) return template.optimalWindow;
  final modelStart = _parseFrenchDate(parts.first.trim());
  final modelEnd = _parseFrenchDate(parts.last.trim());
  if (modelStart == null || modelEnd == null) return template.optimalWindow;
  var start = DateTime(startDate.year, modelStart.month, modelStart.day);
  var end = DateTime(startDate.year, modelEnd.month, modelEnd.day);
  if (end.isBefore(start)) {
    end = DateTime(startDate.year + 1, modelEnd.month, modelEnd.day);
  }
  return '${_formatDate(start)} - ${_formatDate(end)}';
}

List<_SetupWindow> _setupWindowsFor(_PlanningTemplate template) {
  if (template.setupWindows.isNotEmpty) return template.setupWindows;
  final parts = template.optimalWindow.split('-');
  if (parts.length < 2) return const [];
  final start = _parseFrenchDate(parts.first.trim());
  final end = _parseFrenchDate(parts.last.trim());
  if (start == null || end == null) return const [];
  return [
    _SetupWindow(
      label: 'Fenêtre recommandée',
      startMonth: start.month,
      startDay: start.day,
      endMonth: end.month,
      endDay: end.day,
    ),
  ];
}

List<_ConcreteSetupWindow> _concreteSetupWindowsFor(
  _PlanningTemplate template,
  DateTime anchorDate,
  String? option,
) {
  final selected = DateUtils.dateOnly(anchorDate);
  final years = <int>{
    selected.year - 1,
    selected.year,
    selected.year + 1,
    selected.year + 2,
    _todayDate().year,
    _todayDate().year + 1,
    _todayDate().year + 2,
  }.toList()..sort();

  final windows = <_ConcreteSetupWindow>[];
  for (final definition in _setupWindowsFor(template)) {
    if (!definition.appliesTo(option)) continue;
    for (final year in years) {
      windows.add(definition.forYear(year));
    }
  }

  windows.sort((a, b) => a.start.compareTo(b.start));
  return windows;
}

DateTime? _nearestValidStartDate({
  required _PlanningTemplate template,
  required DateTime requestedDate,
  required String? option,
}) {
  final requested = DateUtils.dateOnly(requestedDate);
  final today = _todayDate();
  final minOffset = _minActionableOperationOffset(template);
  final minExecutableStart = minOffset < 0
      ? today.subtract(Duration(days: minOffset))
      : today;
  final windows = _concreteSetupWindowsFor(template, requested, option);
  DateTime? best;
  int? bestDistance;

  for (final window in windows) {
    var candidate = window.start;
    if (candidate.isBefore(minExecutableStart)) {
      candidate = minExecutableStart;
    }
    if (candidate.isAfter(window.end)) continue;
    final issue = _timelineCoherenceIssue(
      template: template,
      startDate: candidate,
      operations: template.build(candidate),
      stages: template.buildStages(candidate),
    );
    if (issue != null) continue;

    final distance = candidate.difference(requested).inDays.abs();
    if (best == null ||
        distance < bestDistance! ||
        (distance == bestDistance && candidate.isBefore(best))) {
      best = candidate;
      bestDistance = distance;
    }
  }

  return best;
}

int _minActionableOperationOffset(_PlanningTemplate template) {
  final offsets = template.operations
      .where((definition) => _isActionableOperationTitle(definition.title))
      .map(
        (definition) =>
            definition.modelDate.difference(template.modelStart).inDays,
      )
      .toList();
  if (offsets.isEmpty) return 0;
  return offsets.reduce((a, b) => a < b ? a : b);
}

String? _timelineCoherenceIssue({
  required _PlanningTemplate template,
  required DateTime startDate,
  required List<_PlanningOperation> operations,
  required List<_CropStage> stages,
}) {
  if (operations.isEmpty) {
    return 'AgriPilot ne peut pas créer de calendrier avec cette date car aucune opération réalisable n’est disponible.';
  }

  final today = _todayDate();
  final pastOperations = operations.where((operation) {
    return DateUtils.dateOnly(operation.startDate).isBefore(today);
  }).toList();
  if (pastOperations.isNotEmpty) {
    final first = pastOperations.first;
    return "Avec cette date, certaines tâches seraient déjà avant aujourd’hui. Exemple : ${first.title} le ${first.dateLabel}. Choisissez une date plus récente ou utilisez la date proposée.";
  }

  for (final stage in stages) {
    if (stage.endDate.isBefore(stage.startDate)) {
      return 'Les stades de culture deviennent incohérents avec cette date. Choisissez une date dans la période conseillée.';
    }
  }

  final harvest = _harvestDateFor(template, startDate);
  if (harvest != null && harvest.isBefore(startDate)) {
    return 'La récolte calculée tomberait avant la mise en place. Le calendrier n’est donc pas réalisable.';
  }

  final lastOperation = operations.last.startDate;
  if (harvest != null && lastOperation.difference(startDate).inDays > 730) {
    return 'Le cycle obtenu est trop long pour être fiable. Choisissez une date plus proche de la période conseillée.';
  }

  return null;
}

DateTime? _harvestDateFor(_PlanningTemplate template, DateTime startDate) {
  final parsed = _parseFrenchDate(template.harvestLabel);
  if (parsed == null) return null;
  return _shiftDate(startDate, template.modelStart, parsed);
}

String _windowListLabel(List<_ConcreteSetupWindow> windows) {
  if (windows.isEmpty) return 'aucune fenêtre';
  final selectedYear = _todayDate().year;
  final visible = windows
      .where((window) => window.end.year >= selectedYear)
      .take(3)
      .map((window) => window.displayLabel)
      .toList();
  return visible.isEmpty
      ? windows.take(3).map((window) => window.displayLabel).join(', ')
      : visible.join(', ');
}

_PreStartOperationSummary _preStartOperationSummary(
  _PlanningTemplate template,
  DateTime startDate, {
  List<_PlanningOperation>? operations,
}) {
  return _preStartOperationSummaryFromOperations(
    operations ?? template.build(startDate),
    startDate,
  );
}

_PreStartOperationSummary _preStartOperationSummaryFromOperations(
  List<_PlanningOperation> operations,
  DateTime startDate,
) {
  final start = DateUtils.dateOnly(startDate);
  final today = _todayDate();
  final preStartOperations = operations.where((operation) {
    return DateUtils.dateOnly(operation.startDate).isBefore(start);
  }).toList()..sort(_sortOperation);
  final pastCount = preStartOperations.where((operation) {
    return DateUtils.dateOnly(operation.startDate).isBefore(today);
  }).length;

  return _PreStartOperationSummary(
    operations: preStartOperations,
    pastCount: pastCount,
  );
}

String _preStartOperationSnackMessage(
  _PreStartOperationSummary summary,
  String startLabel,
) {
  final base =
      'Certaines tâches sont prévues avant la ${startLabel.toLowerCase()} pour préparer la parcelle.';
  if (!summary.hasPastOperations) {
    return '$base Elles seront visibles dans le calendrier.';
  }
  return '$base Attention : ${summary.pastCount} tâche(s) sont déjà avant aujourd’hui.';
}

DateTime _suggestedStartDate(_PlanningTemplate template) {
  final today = DateUtils.dateOnly(DateTime.now());
  final nearest = _nearestValidStartDate(
    template: template,
    requestedDate: today,
    option: _mainValidationOptionForTemplate(template),
  );
  if (nearest != null) return nearest;

  final parts = template.optimalWindow.split('-');
  if (parts.length < 2) {
    return DateTime(
      today.year,
      template.modelStart.month,
      template.modelStart.day,
    );
  }
  final modelWindowStart = _parseFrenchDate(parts.first.trim());
  final modelWindowEnd = _parseFrenchDate(parts.last.trim());
  if (modelWindowStart == null || modelWindowEnd == null) {
    return DateTime(
      today.year,
      template.modelStart.month,
      template.modelStart.day,
    );
  }

  for (var year = today.year - 1; year <= today.year + 2; year += 1) {
    var windowStart = DateTime(
      year,
      modelWindowStart.month,
      modelWindowStart.day,
    );
    var windowEnd = DateTime(year, modelWindowEnd.month, modelWindowEnd.day);
    if (windowEnd.isBefore(windowStart)) {
      windowEnd = DateTime(year + 1, modelWindowEnd.month, modelWindowEnd.day);
    }

    if (!today.isBefore(windowStart) && !today.isAfter(windowEnd)) {
      return today;
    }
    if (today.isBefore(windowStart)) {
      return DateTime(year, template.modelStart.month, template.modelStart.day);
    }
  }

  return DateTime(
    today.year + 1,
    template.modelStart.month,
    template.modelStart.day,
  );
}

String _shiftTemplateDateLabel(
  String label,
  DateTime modelStart,
  DateTime actualStart,
) {
  final parsed = _parseFrenchDate(label);
  if (parsed == null) return label;
  return _formatDate(_shiftDate(actualStart, modelStart, parsed));
}

DateTime? _parseFrenchDate(String value) {
  final parts = value.split('/');
  if (parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final year = int.tryParse(parts[2]);
  if (day == null || month == null || year == null) return null;
  return DateTime(year, month, day);
}

_OperationDateWindow? _operationExecutionWindow(_PlanningOperation operation) {
  final parsed = _parseOperationWindow(operation.intervalLabel);
  if (parsed != null) return parsed;
  final exactDate = DateUtils.dateOnly(operation.startDate);
  return _OperationDateWindow(startDate: exactDate, endDate: exactDate);
}

bool _isPlannedOperationLate(_PlanningOperation operation) {
  if (operation.isExecuted) return false;
  return DateUtils.dateOnly(operation.startDate).isBefore(_todayDate());
}

String _operationListStatusLabel(_PlanningOperation operation) {
  if (operation.isExecuted) return 'Réalisée';
  if (_isPlannedOperationLate(operation)) return 'En retard';
  final rawStatus = operation.temporalStatus?.trim();
  if (rawStatus != null && rawStatus.isNotEmpty) return rawStatus;
  final window = _operationExecutionWindow(operation);
  if (window == null) return 'À venir';
  final today = _todayDate();
  if (DateUtils.isSameDay(today, operation.startDate)) {
    return 'Aujourd’hui';
  }
  if (window.contains(today)) return 'Peut être réalisée';
  if (today.isBefore(window.startDate)) return 'À venir';
  return 'Hors période';
}

String _operationWindowLine(_PlanningOperation operation) {
  final window = _operationExecutionWindow(operation);
  if (window == null || window.isSingleDay) {
    return 'Date prévue : ${operation.dateLabel}';
  }
  return 'Fenêtre prévue : ${window.label}';
}

_OperationDateWindow? _parseOperationWindow(String value) {
  final text = value.trim();
  if (text.isEmpty) return null;
  final parts = text.split(RegExp(r'\s*[-–]\s*'));
  if (parts.length < 2) return null;
  final start = _parseFrenchDate(parts.first.trim());
  final end = _parseFrenchDate(parts.last.trim());
  if (start == null || end == null) return null;
  final startDay = DateUtils.dateOnly(start);
  final endDay = DateUtils.dateOnly(end);
  if (endDay.isBefore(startDay)) return null;
  return _OperationDateWindow(startDate: startDay, endDate: endDay);
}

String _operationWindowStatusLabel(_OperationDateWindow window) {
  final today = _todayDate();
  if (window.isSingleDay) {
    if (DateUtils.isSameDay(today, window.startDate)) {
      return "À faire aujourd’hui";
    }
    return 'Date conseillée : ${window.label}';
  }
  if (DateUtils.isSameDay(today, window.startDate)) {
    return "Fenêtre optimale ouverte aujourd’hui, jusqu’au ${_formatDate(window.endDate)}";
  }
  if (DateUtils.isSameDay(today, window.endDate)) {
    return "Dernier jour conseillé de l’intervalle optimal";
  }
  return "Fenêtre optimale ouverte jusqu’au ${_formatDate(window.endDate)}";
}

bool _isActionableOperationTitle(String title) {
  final normalized = _normalize(title);
  if (normalized.contains('pepiniere')) return false;
  if (normalized == 'levee' ||
      normalized == 'levee et installation' ||
      normalized == 'grossissement actif' ||
      normalized == 'grossissement tubercules') {
    return false;
  }
  if (normalized.startsWith('debut ')) return false;
  return true;
}

DateTime _shiftDate(DateTime actualStart, DateTime modelStart, DateTime date) {
  return actualStart.add(Duration(days: date.difference(modelStart).inDays));
}

DateTime _todayDate() => DateUtils.dateOnly(DateTime.now());

DateTime _date(int year, int month, int day) => DateTime(year, month, day);

String _newOperationId(String title, DateTime date) {
  return '${_normalize(title)}-${date.millisecondsSinceEpoch}';
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

String _executionDelayLabel(int days) {
  if (days == 0) return 'Réalisée à la date planifiée';
  if (days > 0) return 'Réalisée $days jour(s) après la date planifiée';
  return 'Réalisée ${days.abs()} jour(s) avant la date planifiée';
}

String _apiDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String _formatCompactNumber(double value) {
  final rounded = value.toStringAsFixed(
    value.truncateToDouble() == value ? 0 : 2,
  );
  return rounded.replaceAll('.', ',');
}

DateTime _parseDate(dynamic value) {
  final text = _cleanText(value);
  if (text.length >= 10) {
    final parsed = DateTime.tryParse(text.substring(0, 10));
    if (parsed != null) return parsed;
  }
  return DateTime.now();
}

String _monthName(int month) {
  const months = [
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];
  return months[month - 1];
}

String _normalize(String value) {
  var text = value.toLowerCase().trim();
  text = text
      .replaceAll(RegExp('[\\u00e0\\u00e2\\u00e4]'), 'a')
      .replaceAll(RegExp('[\\u00e9\\u00e8\\u00ea\\u00eb]'), 'e')
      .replaceAll(RegExp('[\\u00ee\\u00ef]'), 'i')
      .replaceAll(RegExp('[\\u00f4\\u00f6]'), 'o')
      .replaceAll(RegExp('[\\u00f9\\u00fb\\u00fc]'), 'u')
      .replaceAll(RegExp('[\\u00e7]'), 'c');
  return text.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

String _cleanText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text == 'null') return '';
  return text;
}

String _fallbackOperationCode(String value) {
  final normalized = _normalize(value);
  if (normalized.isEmpty) return 'OPERATION_PLANIFIEE';
  return normalized.toUpperCase().replaceAll(' ', '_');
}

String? _nullableText(dynamic value) {
  final text = _cleanText(value);
  return text.isEmpty ? null : text;
}

double? _nullableDouble(dynamic value) {
  final text = _cleanText(value);
  if (text.isEmpty) return null;
  return double.tryParse(text.replaceAll(',', '.'));
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.map(_cleanText).where((item) => item.isNotEmpty).toList();
  }
  if (value is String && value.trim().startsWith('[')) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is List) {
        return decoded
            .map(_cleanText)
            .where((item) => item.isNotEmpty)
            .toList();
      }
    } catch (_) {
      return <String>[];
    }
  }
  final text = _cleanText(value);
  return text.isEmpty ? <String>[] : <String>[text];
}

Color _colorForOperation(String title) {
  final normalized = _normalize(title);
  if (normalized.contains('irrigation')) return const Color(0xFF4270E8);
  if (normalized.contains('recolte') ||
      normalized.contains('stockage') ||
      normalized.contains('conservation')) {
    return AppColors.warning;
  }
  if (normalized.contains('surveillance') ||
      normalized.contains('maladie') ||
      normalized.contains('mildiou') ||
      normalized.contains('thrips') ||
      normalized.contains('puceron')) {
    return AppColors.error;
  }
  if (normalized.contains('fumure') ||
      normalized.contains('fertilisation') ||
      normalized.contains('apport')) {
    return AppColors.primary;
  }
  return AppColors.primaryDark;
}

IconData _iconForOperationAdvisory(OperationAdvisory advisory) {
  return switch (advisory.iconKey) {
    'planting' || 'seed' => Icons.spa_outlined,
    'seedling' => Icons.grass_outlined,
    'tractor' || 'soil' => Icons.agriculture_outlined,
    'water_drop' || 'water' || 'water_seed' => Icons.water_drop_outlined,
    'water_off' => Icons.water_drop_outlined,
    'fertilizer' => Icons.compost_outlined,
    'science' => Icons.science_outlined,
    'hoe' || 'maintenance' => Icons.yard_outlined,
    'terrain' || 'compact' => Icons.terrain_outlined,
    'shield' || 'protection' => Icons.health_and_safety_outlined,
    'harvest' => Icons.agriculture_outlined,
    'inventory' || 'storage' || 'warehouse' => Icons.inventory_2_outlined,
    'drying' || 'sun' => Icons.wb_sunny_outlined,
    'warning' => Icons.warning_amber_rounded,
    _ => Icons.event_note_outlined,
  };
}
