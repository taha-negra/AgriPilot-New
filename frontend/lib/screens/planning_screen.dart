import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/planning_operation_advisory.dart';
import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/operation_api.dart';
import '../services/parcelle_api.dart';
import '../services/planning_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/planning/planned_tasks.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/smart_selection_sheet.dart';
import 'agricultural_operation_entry_screen.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../widgets/agri_row_menu.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/planning/farm_planning_board.dart';
import 'planned_operation_actions.dart';
import '../widgets/agri_tabs.dart';
import '../widgets/live_server_data.dart';
import '../utils/form_input.dart';
import '../utils/json_read.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_notice.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/ask_choice.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../models/crop_catalog.dart';
import '../widgets/agri_fade.dart';

/// Réponse quand la date de départ pose problème.
enum _DateAnswer { suggested, keep, change }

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

class _PlanningScreenState extends State<PlanningScreen> with LiveServerData {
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
  final _farmTasks = <int, List<FarmTask>>{};
  final _unreadParcels = <int>{};
  var _selectedParcelIndex = 0;
  var _startDate = DateTime.now();
  late var _tab = widget.initialParcelId == null
      ? PlanningTab.todo
      : PlanningTab.parcels;

  late final _actions = PlannedOperationActions(
    user: _currentUser,
    exploitation: widget.exploitation,
    planningApi: _planningApi,
  );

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
  List<String> get serverData => const ['/plans/parcelle/'];

  @override
  Future<void> reloadQuietly() => _loadPlans(_parcels);

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadParcels();
  }

  Future<void> _loadParcels() async {
    final shown = _selectedParcel?.id;
    setState(() {
      _isLoading = _parcels.isEmpty;
      _error = null;
    });

    try {
      final rows = await _parcelleApi.findByExploitation(
        widget.exploitation.id,
      );
      final parcels = rows.map(_PlanningParcel.fromBackend).toList();
      final requestedParcelId = shown ?? widget.initialParcelId;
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
        await _loadPlans(parcels);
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

  void _resetStartDate() {
    _startDate = _todayDate();
  }

  void _selectParcel(int index) {
    setState(() {
      _selectedParcelIndex = index;
      _resetStartDate();
    });
  }

  /// Lit le plan en cours de chaque parcelle. Celles qui en ont déjà un à
  /// l'écran le gardent pendant la lecture.
  Future<void> _loadPlans(List<_PlanningParcel> parcels) async {
    setState(() {
      _isCheckingSavedCalendar = parcels.any(
        (parcel) => !_activeGeneratedPlans.containsKey(parcel.id),
      );
    });
    final plans = await Future.wait([
      for (final parcel in parcels)
        _planningApi
            .findActiveGeneratedPlanByParcel(parcel.id)
            .then((plan) => (plan: plan, isRead: true))
            .catchError((_) => (plan: null, isRead: false)),
    ]);
    if (!mounted) return;
    setState(() {
      for (final (index, parcel) in parcels.indexed) {
        final (:plan, :isRead) = plans[index];
        if (isRead) {
          _unreadParcels.remove(parcel.id);
          _storePlan(parcel, plan);
        } else {
          _unreadParcels.add(parcel.id);
        }
      }
      _isCheckingSavedCalendar = false;
    });
  }

  void _storePlan(_PlanningParcel parcel, Map<String, dynamic>? plan) {
    if (plan == null) {
      _activeGeneratedPlans.remove(parcel.id);
      _farmTasks.remove(parcel.id);
      _savedOperationCounts[parcel.id] = 0;
      _nextSavedOperations[parcel.id] = null;
      return;
    }
    final operations = _generatedOperationsFromPlan(plan, parcel)
      ..sort(_sortOperation);
    _activeGeneratedPlans[parcel.id] = plan;
    _savedOperationCounts[parcel.id] = operations.length;
    _nextSavedOperations[parcel.id] = _nearestOperation(operations);
    _farmTasks[parcel.id] = [
      for (final operation in operations)
        FarmTask(
          task: _plannedTask(operation),
          parcelId: parcel.id,
          parcel: parcel.name,
          operationId: operation.backendPlannedOperationId,
          realOperationId: operation.realOperationId,
        ),
    ];
  }

  Future<void> _reloadPlanOf(FarmTask item) => _loadPlans([
    for (final parcel in _parcels)
      if (parcel.id == item.parcelId) parcel,
  ]);

  Future<void> _openTask(FarmTask item) async {
    if (!item.task.isDone) return _modifyTask(item);
    final changed = await _actions.editRealization(
      context,
      item.realOperationId,
    );
    if (changed && mounted) await _reloadPlanOf(item);
  }

  Future<void> _modifyTask(FarmTask item) async {
    _selectParcel(_parcels.indexWhere((parcel) => parcel.id == item.parcelId));
    await _openSavedCalendar(initialPlannedOperationId: item.operationId);
  }

  Future<void> _realizeTask(FarmTask item) async {
    final changed = await _actions.realize(context, item.operationId);
    if (changed && mounted) await _reloadPlanOf(item);
  }

  Future<void> _cancelTask(FarmTask item) async {
    final changed = await _actions.postponeOrRemove(
      context,
      operationId: item.operationId,
      title: item.task.title,
      plannedDate: item.task.date,
    );
    if (changed && mounted) await _reloadPlanOf(item);
  }

  /// Ajoute une opération au calendrier d'une parcelle, choisie s'il y en a
  /// plusieurs.
  Future<void> _addOperation([DateTime? day]) async {
    final planned = [
      for (final (index, parcel) in _parcels.indexed)
        if (_activeGeneratedPlans.containsKey(parcel.id))
          (index: index, parcel: parcel),
    ];
    if (planned.isEmpty) {
      setState(() => _tab = PlanningTab.parcels);
      _showMessage('Créez d’abord le calendrier d’une parcelle.');
      return;
    }
    final index = planned.length == 1
        ? planned.first.index
        : await showSmartSelectionSheet<int>(
            context,
            title: 'Pour quelle parcelle ?',
            selectedValue: null,
            searchHint: 'Rechercher une parcelle',
            emptyMessage: 'Aucune parcelle ne correspond à cette recherche.',
            options: [
              for (final (:index, :parcel) in planned)
                SmartSelectionOption<int>(
                  value: index,
                  title: parcel.name,
                  subtitle: parcel.cultureLabel,
                  leading: ParcelThumbnail(
                    parcelId: parcel.id,
                    parcelName: parcel.name,
                  ),
                ),
            ],
          );
    if (index == null || !mounted) return;
    _selectParcel(index);
    await _openSavedCalendar(addOn: day ?? _todayDate());
  }

  Future<void> _chooseStartDate(DateTime picked) async {
    final template = _supportsGeneratedPlanning(_selectedParcel?.culture)
        ? null
        : _selectedTemplate;
    if (template == null) {
      setState(() => _startDate = picked);
      return;
    }
    final resolved = await _resolveStartDateChoice(
      template: template,
      requestedDate: picked,
      option: _mainValidationOptionForTemplate(template),
    );
    if (resolved == null || !mounted) return;
    setState(() => _startDate = resolved);
    _showPreStartOperationMessage(
      _preStartOperationSummary(template, resolved),
      template.startLabel,
    );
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
    unawaited(
      _offerDate(
        label: template.startLabel,
        date: suggestedDate,
        period: _optimalWindowForStart(template, suggestedDate),
        message:
            'Vous pouvez garder votre date si vous êtes sûr de votre calendrier.',
      ),
    );
  }

  /// Montre la date conseillée et la prend si la personne l'accepte.
  Future<void> _offerDate({
    required String label,
    required DateTime date,
    required String period,
    required String message,
  }) async {
    final accepted = await showAgriSheet<bool>(
      context,
      builder: (sheetContext) => AgriSheet(
        title: 'Date conseillée',
        subtitle: _selectedParcel?.name,
        action: FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: const Text('Utiliser cette date'),
        ),
        others: [
          OutlinedButton(
            onPressed: () => Navigator.of(sheetContext).pop(false),
            child: const Text('Garder ma date'),
          ),
        ],
        children: [
          AgriPanel(
            children: [
              AgriValueRow(label, longDate(date), strong: true),
              AgriValueRow('Votre date', longDate(_startDate)),
              if (period.isNotEmpty) AgriValueRow('Période conseillée', period),
            ],
          ),
          Text(message, style: AppTextStyles.bodyMedium),
        ],
      ),
    );
    if (accepted == true && mounted) setState(() => _startDate = date);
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
      final message = _cleanText(suggestion['message']);
      await _offerDate(
        label:
            readText(suggestion['libelle_date']) ??
            _j0LabelForCulture(parcel.culture),
        date: _parseDate(suggestion['date_optimale_suggeree']),
        period: _cleanText(suggestion['periode_conseillee']),
        message: message.isNotEmpty
            ? message
            : suggestion['respecte_criteres'] == true
            ? 'Cette date tombe dans la bonne période et laisse le temps de préparer la parcelle.'
            : 'C’est la meilleure date possible avec les informations de la parcelle.',
      );
    } on PlanningApiException catch (error) {
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      _showMessage(
        'Calcul de la date optimale impossible.',
        type: AgriSnackType.error,
      );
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
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      _showMessage(
        'Génération du calendrier impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  Future<String?> _askCultureSituation() {
    return askChoice(
      context,
      title: 'La culture est-elle déjà au champ ?',
      answers: [
        AgriAnswer(
          'deja_mise_en_place',
          'Oui, elle est en place',
          detail: 'Mise en place le ${longDate(_startDate)}.',
          icon: Icons.grass_outlined,
        ),
        AgriAnswer(
          'a_planifier',
          'Non, je prépare la mise en place',
          detail: 'Elle est prévue le ${longDate(_startDate)}.',
          icon: Icons.event_available_outlined,
        ),
      ],
    );
  }

  Future<String?> _askSquashSubtypeIfNeeded(_PlanningParcel parcel) {
    if (!_isSquashCulture(parcel.culture)) return Future.value(null);
    final variety = _normalize(parcel.variety ?? '');
    if (variety.contains('courgette')) return Future.value('courgette');
    if (variety.contains('potiron') || variety.contains('citrouille')) {
      return Future.value('potiron_citrouille');
    }

    return askChoice(
      context,
      title: 'Quel type de courge ?',
      answers: const [
        AgriAnswer(
          'courgette',
          'Courgette',
          detail: 'Cycle court, récoltes rapprochées.',
          icon: Icons.eco_outlined,
        ),
        AgriAnswer(
          'potiron_citrouille',
          'Potiron ou citrouille',
          detail: 'Cycle long, récolte à pleine maturité.',
          icon: Icons.spa_outlined,
        ),
      ],
    );
  }

  Future<Map<String, dynamic>?> _resolveGeneratedDateChoice({
    required Map<String, dynamic> plan,
    required _PlanningParcel parcel,
    required String situation,
    required String? squashSubtype,
  }) async {
    Map<String, dynamic>? resolvedPlan = plan;
    final message = _cleanText(plan['message_validation']);
    if (plan['j0_dans_fenetre_optimale'] == true) {
      if (!_hasPastGeneratedTasks(plan)) {
        _showMessage(
          message.isEmpty
              ? 'Cette date se situe dans une période recommandée.'
              : message,
        );
      }
    } else {
      resolvedPlan = await _planAfterDateAnswer(
        plan: plan,
        parcel: parcel,
        situation: situation,
        squashSubtype: squashSubtype,
        title: 'Date hors de la période conseillée',
        message: message.isEmpty
            ? 'La date choisie est hors de la période conseillée pour cette culture.'
            : message,
        suggested: _parseDate(plan['date_optimale_suggeree']),
      );
      if (resolvedPlan == null) return null;
    }

    return _resolvePastGeneratedTaskChoice(
      plan: resolvedPlan,
      parcel: parcel,
      situation: situation,
      squashSubtype: squashSubtype,
    );
  }

  /// Demande quelle date garder et renvoie le calendrier qui en découle, ou
  /// `null` s'il faut d'abord choisir une autre date.
  Future<Map<String, dynamic>?> _planAfterDateAnswer({
    required Map<String, dynamic> plan,
    required _PlanningParcel parcel,
    required String situation,
    required String? squashSubtype,
    required String title,
    required String message,
    List<Widget> details = const [],
    required DateTime suggested,
  }) async {
    final answer = await askChoice(
      context,
      title: title,
      message: message,
      details: details,
      answers: [
        AgriAnswer(
          _DateAnswer.suggested,
          'Prendre le ${longDate(suggested)}',
          detail: 'Bonne période, avec le temps de préparer la parcelle.',
          icon: Icons.event_available_outlined,
        ),
        AgriAnswer(
          _DateAnswer.keep,
          'Garder le ${longDate(_startDate)}',
          detail: 'Le calendrier part de votre date.',
          icon: Icons.check_circle_outline,
        ),
        const AgriAnswer(
          _DateAnswer.change,
          'Choisir une autre date',
          icon: Icons.edit_calendar_outlined,
        ),
      ],
    );
    if (answer == _DateAnswer.keep) return plan;

    final generated = answer == _DateAnswer.suggested
        ? await _planningApi.generateTechnicalPlan(
            parcelId: parcel.id,
            j0Date: _apiDate(suggested),
            situationCulture: situation,
            squashSubtype: squashSubtype,
            preview: true,
          )
        : null;
    final planId = int.tryParse('${plan['id_plan'] ?? ''}');
    if (planId != null) await _planningApi.deletePlan(planId);
    if (!mounted) return null;
    if (generated != null) {
      setState(() => _startDate = suggested);
    } else if (answer == _DateAnswer.change) {
      _showMessage('Choisissez une autre date, puis relancez la proposition.');
    }
    return generated;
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
    final suggested = _parseDate(
      optimalText.isEmpty ? suggestedText : optimalText,
    );
    final examplesValue = plan['exemples_taches_avant_aujourdhui'];
    final overdueTasks = examplesValue is List
        ? examplesValue
              .map((value) => _cleanText(value))
              .where((value) => value.isNotEmpty)
              .toList()
        : <String>[];

    return _planAfterDateAnswer(
      plan: plan,
      parcel: parcel,
      situation: situation,
      squashSubtype: squashSubtype,
      title: count == 1
          ? 'Une tâche est déjà passée'
          : '$count tâches sont déjà passées',
      message: count == 1
          ? 'Avec cette date, elle aurait dû être faite avant aujourd’hui. Gardez votre date si c’est déjà fait.'
          : 'Avec cette date, elles auraient dû être faites avant aujourd’hui. Gardez votre date si c’est déjà fait.',
      details: [if (overdueTasks.isNotEmpty) _Points(overdueTasks)],
      suggested: suggested,
    );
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

    return showAgriSheet<String>(
      context,
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final validation = _validateStartDate(
            template: template,
            startDate: _startDate,
            option: extraChoice,
          );
          final suggested = validation.suggestedDate;
          return AgriSheet(
            leading: ParcelThumbnail(
              parcelId: parcel.id,
              parcelName: parcel.name,
            ),
            title: 'Proposer un itinéraire',
            subtitle: '${parcel.name}, ${parcel.cultureLabel}',
            action: FilledButton(
              onPressed: () =>
                  Navigator.of(sheetContext).pop(extraChoice ?? ''),
              child: const Text('Créer le calendrier'),
            ),
            children: [
              AgriPanel(
                children: [
                  AgriValueRow(
                    template.startLabel,
                    longDate(_startDate),
                    strong: true,
                  ),
                  AgriValueRow('Variété', parcel.varietyLabel),
                  AgriValueRow('Irrigation', parcel.irrigationLabel),
                  AgriValueRow('Culture précédente', parcel.previousCropLabel),
                ],
              ),
              AgriChoices<String>(
                label: template.extraQuestion!,
                value: extraChoice,
                options: {
                  for (final option in template.extraOptions) option: option,
                },
                onChanged: (option) =>
                    setSheetState(() => extraChoice = option),
              ),
              AgriNotice(
                validation.isValid || suggested == null
                    ? validation.message
                    : '${validation.message}\nDate conseillée : ${longDate(suggested)}.',
                tone: validation.isValid
                    ? AgriNoticeTone.success
                    : AgriNoticeTone.warning,
              ),
              if (preStartSummary.hasOperations)
                _PreStartNotice(
                  summary: preStartSummary,
                  startLabel: template.startLabel,
                ),
            ],
          );
        },
      ),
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
        _showMessage(error.message, type: AgriSnackType.error);
      } catch (_) {
        _showMessage(
          'Création du planning manuel impossible.',
          type: AgriSnackType.error,
        );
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

    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le calendrier ?',
      message:
          'Toutes les opérations prévues pour ${parcel.name} seront supprimées. La parcelle et ses détails restent.',
      confirmLabel: 'Supprimer',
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
      _showMessage('Calendrier supprimé.');
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _isDeletingSavedCalendar = false);
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDeletingSavedCalendar = false);
      _showMessage(
        'Suppression du calendrier impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  Future<void> _openSavedCalendar({
    int? initialPlannedOperationId,
    DateTime? addOn,
  }) async {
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
        addOn: addOn,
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
    DateTime? addOn,
  }) async {
    final parcel = _selectedParcel;
    if (parcel == null) return;
    await Navigator.of(context).push<bool>(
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
          addOn: addOn,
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
    if (mounted) await _loadPlans([parcel]);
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
    if (suggested == null) {
      _showMessage(validation.message, type: AgriSnackType.warning);
      return null;
    }
    final accepted = await showConfirmDialog(
      context,
      title: 'Date à ajuster',
      message:
          '${validation.message}\n\nDate la plus proche possible : ${longDate(suggested)}.',
      confirmLabel: 'Prendre cette date',
      cancelLabel: 'Choisir une autre date',
      destructive: false,
    );

    return accepted == true ? suggested : null;
  }

  @override
  Widget build(BuildContext context) {
    final isReading =
        _isLoading || (_isCheckingSavedCalendar && _farmTasks.isEmpty);
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Planification',
              primaryAction: isReading || _parcels.isEmpty
                  ? null
                  : AgriPageAction(
                      label: 'Ajouter une opération',
                      onPressed: _addOperation,
                    ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadParcels,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: isReading,
                      children: [
                        if (_error != null)
                          AgriErrorState(
                            message: _error!,
                            onRetry: _loadParcels,
                          )
                        else if (isReading)
                          const _PlanningLoader()
                        else if (_parcels.isEmpty)
                          const _EmptyPlanningState()
                        else ...[
                          if (_unreadParcels.isNotEmpty) ...[
                            _UnreadPlansNotice(
                              count: _unreadParcels.length,
                              onRetry: () => _loadPlans([
                                for (final parcel in _parcels)
                                  if (_unreadParcels.contains(parcel.id))
                                    parcel,
                              ]),
                            ),
                            const SizedBox(height: 12),
                          ],
                          FarmPlanningBoard(
                            tasks: [
                              for (final tasks in _farmTasks.values) ...tasks,
                            ],
                            tab: _tab,
                            onTab: (tab) => setState(() => _tab = tab),
                            onOpen: _openTask,
                            onRealize: _realizeTask,
                            onModify: _modifyTask,
                            onCancel: _cancelTask,
                            onAdd: _addOperation,
                            parcelView: _buildParcelView(),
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

  /// Une parcelle : sa culture d'un côté, son calendrier de l'autre.
  Widget _buildParcelView() {
    final parcel = _selectedParcel;
    if (parcel == null) return const SizedBox.shrink();
    return AgriSplit(
      mainFlex: 3,
      sideFlex: 5,
      gap: 16,
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ParcelDropdown(
            parcels: _parcels,
            selectedIndex: _selectedParcelIndex,
            onChanged: _selectParcel,
          ),
          const SizedBox(height: 12),
          _ParcelCultureSummary(parcel: parcel),
        ],
      ),
      side: AgriFade(
        step: (_isCheckingSavedCalendar, parcel.id),
        child: _isCheckingSavedCalendar
            ? const AgriListSkeleton(rows: 3)
            : _hasSavedCalendar
            ? _SavedCalendarOverview(
                parcel: parcel,
                operationCount: _savedOperationCount,
                nextOperation: _nextSavedOperation,
                deleting: _isDeletingSavedCalendar,
                onOpenCalendar: _openSavedCalendar,
                onDeleteCalendar: _deleteSavedCalendar,
              )
            : _buildNewCalendar(parcel),
      ),
    );
  }

  /// Choix de la date de départ, puis création du calendrier.
  Widget _buildNewCalendar(_PlanningParcel parcel) {
    final isGenerated = _supportsGeneratedPlanning(parcel.culture);
    final template = isGenerated ? null : _selectedTemplate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StartDateCard(
          startLabel: template?.startLabel ?? 'Date de départ',
          startDate: _startDate,
          assessment: _dateSuitability(
            template,
            _startDate,
            option: template == null
                ? null
                : _mainValidationOptionForTemplate(template),
          ),
          preStartSummary: template == null
              ? null
              : _preStartOperationSummary(template, _startDate),
          onChanged: _chooseStartDate,
          onShowSuggestion: isGenerated
              ? _showGeneratedOptimalDateSuggestion
              : template == null
              ? null
              : _showOptimalDateSuggestion,
        ),
        const SizedBox(height: 12),
        if (template != null)
          _TemplateSummary(template: template, startDate: _startDate)
        else if (isGenerated)
          const Text(
            'ENA-AgriPilot calcule les opérations et les stades de la culture à partir de cette date.',
            style: AppTextStyles.bodyMedium,
          )
        else if (parcel.culture?.trim().isNotEmpty ?? false)
          AgriNotice(
            'ENA-AgriPilot ne propose pas encore d’itinéraire pour ${parcel.culture}. Vous pouvez créer le vôtre.',
          )
        else
          const AgriNotice(
            'Cette parcelle n’a pas encore de culture. Renseignez-la dans ses détails pour obtenir un itinéraire.',
            tone: AgriNoticeTone.warning,
          ),
        const SizedBox(height: 16),
        _ActionButtons(
          onPropose: _proposeItinerary,
          onCreate: _createCustomItinerary,
        ),
      ],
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
    required this.addOn,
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

  /// Jour proposé quand la page s'ouvre pour ajouter une opération.
  final DateTime? addOn;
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

  /// Des heures de travail manquent : la page le rappelle après un
  /// enregistrement.
  var _remindHours = false;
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

  /// Date de mise en place du plan affiché.
  DateTime get _cropStart {
    final raw = _cleanText(_generatedPlan?['date_j0_choisie']);
    return raw.isEmpty ? widget.startDate : _parseDate(raw);
  }

  _PlanningOperation _operationOf(PlannedTask task) =>
      _operations.firstWhere((operation) => operation.id == task.id);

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
    final addOn = widget.addOn;
    if (addOn != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openOperationEditor(initialDate: addOn));
      });
    } else if (plannedOperationId != null && plannedOperationId > 0) {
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
    final selectedOperationCode = _cleanText(
      suggestedOperation?['operation_code'],
    );
    final selectedCategory = _cleanText(
      suggestedOperation?['categorie_operation'],
    );
    final saved = await showAgriSheet<_PlanningOperation>(
      context,
      isForm: true,
      builder: (_) => _OperationForm(
        parcelName: widget.parcel.name,
        existing: existing,
        suggestedCode: selectedOperationCode,
        suggestedCategory: selectedCategory,
        suggestedTitle: _cleanText(suggestedOperation?['nom_operation']),
        initialDate: initialDate ?? _todayDate(),
        firstDate: _operationPickerFirstDate,
        cropStart: _cropStart,
        startLabel: widget.startLabel,
      ),
    );

    if (saved == null || !mounted) return;
    if (_generatedPlanId != null) {
      await _persistPlannedOperation(
        saved,
        existing: existing,
        suggestedCode: selectedOperationCode,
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
  }

  Future<Map<String, dynamic>?> _selectOperationSuggestion() async {
    final planId = _generatedPlanId;
    if (planId == null) return null;
    try {
      final suggestions = await _planningApi.suggestedOperationsForPlan(planId);
      if (!mounted) return null;
      return showSmartSelectionSheet<Map<String, dynamic>>(
        context,
        title: 'Quelle opération ajouter ?',
        searchHint: 'Rechercher une opération',
        options: [
          for (final suggestion in suggestions)
            SmartSelectionOption(
              value: suggestion,
              title: _cleanText(suggestion['nom_operation']),
              subtitle: _categoryLabel(
                _cleanText(suggestion['categorie_operation']),
              ),
              leading: _CategoryIcon(
                _cleanText(suggestion['categorie_operation']),
              ),
            ),
        ],
      );
    } catch (_) {
      _showMessage(
        'Chargement des opérations proposées impossible.',
        type: AgriSnackType.error,
      );
      return null;
    }
  }

  Future<void> _persistPlannedOperation(
    _PlanningOperation operation, {
    required _PlanningOperation? existing,
    required String suggestedCode,
  }) async {
    final planId = _generatedPlanId;
    if (planId == null) return;
    final payload = <String, dynamic>{
      'operation_code': suggestedCode.isEmpty
          ? operation.operationCode
          : suggestedCode,
      'nom_operation': operation.title,
      'categorie_operation': operation.category,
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
      if (mounted) setState(() => _remindHours = true);
    } on PlanningApiException catch (error) {
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      _showMessage(
        'Mise à jour du planning impossible.',
        type: AgriSnackType.error,
      );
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
    final choice = await askPostponeOrRemove(context, operation.label);
    if (choice == null) return;
    if (choice == PlannedCancelChoice.postpone) {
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
      _showMessage(
        "Suppression de l’opération impossible.",
        type: AgriSnackType.error,
      );
    }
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
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _operations = oldOperations);
      _showMessage('Report du rappel impossible.', type: AgriSnackType.error);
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
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      _showMessage(
        "Ouverture du formulaire d'opération réelle impossible.",
        type: AgriSnackType.error,
      );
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
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      _showMessage(
        "Ouverture de la réalisation impossible.",
        type: AgriSnackType.error,
      );
    }
  }

  bool get _isMissingHours => _operations.any(
    (operation) =>
        !operation.isExecuted && operation.laborUserHoursPerHa == null,
  );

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
        _remindHours = true;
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
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSavingCalendar = false);
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingCalendar = false);
      _showMessage(
        'Enregistrement du calendrier impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  void _focusOperationsForEditing() {
    unawaited(_chooseOperationForEditing());
  }

  Future<void> _chooseOperationForEditing() async {
    final operations =
        _operations.where((operation) => !operation.isExecuted).toList()
          ..sort(_sortOperation);
    if (operations.isEmpty) {
      _showMessage('Aucune tâche à modifier.');
      return;
    }
    final selected = await showSmartSelectionSheet<_PlanningOperation>(
      context,
      title: 'Quelle tâche modifier ?',
      searchHint: 'Rechercher une tâche',
      options: [
        for (final operation in operations)
          SmartSelectionOption(
            value: operation,
            title: operation.label,
            subtitle: _categoryLabel(operation.category),
            meta: longDate(operation.startDate),
            leading: _CategoryIcon(operation.category),
          ),
      ],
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

    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le calendrier ?',
      message:
          'Toutes les opérations prévues pour ${widget.parcel.name} seront supprimées. La parcelle et ses détails restent.',
      confirmLabel: 'Supprimer',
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
      _showMessage(error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDeletingCalendar = false);
      _showMessage(
        'Suppression du calendrier impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  void _showOperationDetails(_PlanningOperation operation) {
    final advisory = advisoryForOperationCode(operation.operationCode);
    final explanation = operation.objective ?? advisory.operationExplanation;
    final checks = operation.checks.isNotEmpty
        ? operation.checks
        : advisory.fieldChecks;
    final note = (operation.userNote ?? '').trim();
    final window = _operationExecutionWindow(operation);
    final suggested = operation.suggestedDate;
    final recommendedStart = operation.recommendedStartDate;
    final recommendedEnd = operation.recommendedEndDate;
    final doneOn = operation.executionDate;
    final delay = operation.executionDelayDays;

    showAgriSheet<void>(
      context,
      builder: (sheetContext) {
        void leaveFor(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        final realId = operation.realOperationId;
        return AgriSheet(
          leading: _CategoryIcon(operation.category),
          title: operation.label,
          subtitle: _categoryLabel(operation.category),
          trailing: operation.isExecuted
              ? const AgriStatusBadge(
                  label: 'Réalisée',
                  tone: AgriBadgeTone.success,
                )
              : _isPlannedOperationLate(operation)
              ? const AgriStatusBadge(
                  label: 'En retard',
                  tone: AgriBadgeTone.warning,
                )
              : null,
          action: _isPreviewUnsaved
              ? null
              : !operation.isExecuted
              ? FilledButton(
                  onPressed: () =>
                      leaveFor(() => _registerOperationAsRealized(operation)),
                  child: const Text('Réaliser'),
                )
              : realId == null
              ? null
              : OutlinedButton(
                  onPressed: () =>
                      leaveFor(() => _openRealOperationEditor(operation)),
                  child: const Text('Modifier la réalisation'),
                ),
          others: [
            if (!_isPreviewUnsaved && !operation.isExecuted) ...[
              OutlinedButton(
                onPressed: () => leaveFor(
                  () => unawaited(_openOperationEditor(existing: operation)),
                ),
                child: const Text('Modifier'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: () => leaveFor(() => _deleteOperation(operation)),
                child: const Text('Retirer'),
              ),
            ],
          ],
          children: [
            AgriPanel(
              children: [
                AgriValueRow(
                  'Date prévue',
                  longDate(operation.startDate),
                  strong: true,
                ),
                if (window != null && !window.isSingleDay)
                  AgriValueRow(
                    'Possible',
                    periodLabel(window.startDate, window.endDate),
                  ),
                if (recommendedStart != null && recommendedEnd != null)
                  AgriValueRow(
                    'Période conseillée',
                    periodLabel(recommendedStart, recommendedEnd),
                  ),
                if (suggested != null &&
                    !DateUtils.isSameDay(suggested, operation.startDate))
                  AgriValueRow('Date conseillée', longDate(suggested)),
                if (operation.isExecuted && doneOn != null)
                  AgriValueRow('Réalisée le', longDate(doneOn)),
                if (operation.isExecuted && delay != null)
                  AgriValueRow('Écart', _executionDelayLabel(delay)),
                if (operation.laborUsedHoursPerHa ??
                        operation.laborUserHoursPerHa
                    case final hours?)
                  AgriValueRow(
                    'Travail prévu',
                    '${_formatCompactNumber(hours)} h par hectare',
                  ),
                AgriValueRow('Origine', operation.sourceLabel),
              ],
            ),
            if (operation.isOutsideRecommendedWindow)
              const AgriNotice(
                'Cette date est hors de la période conseillée pour cette opération.',
                tone: AgriNoticeTone.warning,
              ),
            if (note.isNotEmpty) _Advice('Votre note', text: note),
            _Advice('En bref', text: explanation),
            if (operation.description.trim().isNotEmpty &&
                operation.description.trim() != note &&
                operation.description != explanation)
              _Advice('À faire', text: operation.description),
            _Advice(
              'Avant de commencer',
              text:
                  operation.detailedInstruction ??
                  advisory.beforeStartInstruction,
            ),
            _Advice('À vérifier sur place', points: checks),
            if (advisory.doNotStartIf.isNotEmpty)
              _Advice(
                'Reportez si',
                points: advisory.doNotStartIf,
                isWarning: true,
              ),
            _Advice(
              'Point de vigilance',
              text: operation.warning ?? advisory.vigilanceNote,
            ),
          ],
        );
      },
    );
  }

  void _showStageDetails(_CropStage stage) {
    showAgriSheet<void>(
      context,
      builder: (_) => AgriSheet(
        title: stage.name,
        subtitle: 'Stade de la culture',
        children: [
          AgriPanel(
            children: [
              AgriValueRow(
                'Période estimée',
                periodLabel(stage.startDate, stage.endDate),
              ),
            ],
          ),
          _Advice('En bref', text: stage.description),
          _Advice('Fiabilité de cette estimation', text: stage.precision),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _isPreviewUnsaved
        ? 'Aperçu du calendrier'
        : widget.customMode
        ? 'Mon itinéraire'
        : 'Calendrier prévisionnel';
    final nextOperation = _nextOperation;
    final activeOptimalOperations = _activeOptimalOperations;
    final nextAfterActive = activeOptimalOperations.isEmpty
        ? nextOperation
        : _nextOperationAfterActiveWindow;
    final preStartSummary = widget.loadSavedOperations || _savedOnce
        ? const _PreStartOperationSummary(
            operations: <_PlanningOperation>[],
            pastCount: 0,
          )
        : _preStartOperationSummaryFromOperations(_operations, _cropStart);
    final overdueOperations =
        _operations.where(_isPlannedOperationLate).toList()
          ..sort(_sortOperation);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: title,
              subtitle: widget.parcel.name,
              onBack: () => Navigator.of(context).pop(_savedOnce),
              primaryAction: _isPreviewUnsaved
                  ? null
                  : AgriPageAction(
                      label: 'Ajouter une opération',
                      onPressed: _openOperationEditor,
                    ),
            ),
            Expanded(
              child: AgriFade(
                step: _isLoading,
                child: _isLoading
                    ? const SingleChildScrollView(
                        padding: AppSpacing.page,
                        child: AgriListSkeleton(),
                      )
                    : ListView(
                        padding: AppSpacing.page,
                        children: [
                          if (_showJ0OutsideOptimalNotice) ...[
                            AgriNotice(
                              [
                                'La date de mise en place est hors de la période conseillée. Le calendrier part quand même de votre date.',
                                if (_j0SuggestedDateLabel case final date?)
                                  'Date plus favorable : $date.',
                              ].join(' '),
                              tone: AgriNoticeTone.warning,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (preStartSummary.hasOperations) ...[
                            _PreStartNotice(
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
                              onCancel: () => Navigator.of(context).pop(false),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_remindHours && _isMissingHours) ...[
                            AgriNotice(
                              'Ajoutez les heures de travail par hectare aux tâches prévues : le coût de la main-d’œuvre sera plus juste.',
                              action: TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: _focusOperationsForEditing,
                                child: const Text('Choisir une tâche'),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_view != _CalendarView.operations &&
                              overdueOperations.isNotEmpty) ...[
                            AgriNotice(
                              overdueOperations
                                  .map((operation) => operation.title)
                                  .join('\n'),
                              title: overdueOperations.length == 1
                                  ? 'Une tâche a dépassé sa date prévue'
                                  : '${overdueOperations.length} tâches ont dépassé leur date prévue',
                              tone: AgriNoticeTone.warning,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_operations.isNotEmpty || _stages.isNotEmpty) ...[
                            _CalendarModeSwitch(
                              value: _view,
                              showStages: _stages.isNotEmpty,
                              onChanged: (value) {
                                setState(() {
                                  _view = value;
                                  if (value == _CalendarView.calendar &&
                                      _operations.isNotEmpty) {
                                    final focus =
                                        (nextOperation ?? _operations.last)
                                            .startDate;
                                    _calendarMonth = DateTime(
                                      focus.year,
                                      focus.month,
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
                          AgriFade.list(
                            step: _view.index,
                            slides: true,
                            children: [
                              if (_view == _CalendarView.operations &&
                                  (widget.loadSavedOperations || _savedOnce) &&
                                  (activeOptimalOperations.isNotEmpty ||
                                      nextOperation != null)) ...[
                                _PriorityOperationsPanel(
                                  activeOperations: activeOptimalOperations,
                                  nextOperation: nextAfterActive,
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (_view == _CalendarView.stages)
                                CropStageList(
                                  stages: [
                                    for (final stage in _stages)
                                      CropStageItem(
                                        name: stage.name,
                                        start: stage.startDate,
                                        end: stage.endDate,
                                      ),
                                  ],
                                  onOpen: (index) =>
                                      _showStageDetails(_stages[index]),
                                )
                              else if (_operations.isEmpty)
                                EmptyState(
                                  icon: Icons.event_note_outlined,
                                  title: 'Aucune opération prévue',
                                  subtitle:
                                      'Ajoutez la première pour construire votre calendrier.',
                                  actionLabel: 'Ajouter une opération',
                                  onAction: _openOperationEditor,
                                )
                              else if (_view == _CalendarView.calendar)
                                PlannedTaskCalendar(
                                  month: _calendarMonth,
                                  tasks: _operations.map(_plannedTask).toList(),
                                  onMonthChanged: (month) =>
                                      setState(() => _calendarMonth = month),
                                  onOpen: (task) =>
                                      _showOperationDetails(_operationOf(task)),
                                  onAdd: _isPreviewUnsaved
                                      ? null
                                      : (day) => _openOperationEditor(
                                          initialDate: day,
                                        ),
                                )
                              else
                                PlannedTaskList(
                                  tasks: _operations.map(_plannedTask).toList(),
                                  onOpen: (task) =>
                                      _showOperationDetails(_operationOf(task)),
                                  onRealize: _isPreviewUnsaved
                                      ? null
                                      : (task) => _registerOperationAsRealized(
                                          _operationOf(task),
                                        ),
                                  onModify: _isPreviewUnsaved
                                      ? null
                                      : (task) => _openOperationEditor(
                                          existing: _operationOf(task),
                                        ),
                                  onCancel: _isPreviewUnsaved
                                      ? null
                                      : (task) => _deleteOperation(
                                          _operationOf(task),
                                        ),
                                ),
                            ],
                          ),
                          if (_generatedPlanId != null ||
                              widget.loadSavedOperations ||
                              _savedOnce) ...[
                            const SizedBox(height: 20),
                            _CalendarEditorActionBar(
                              canModify: nextOperation != null,
                              deleting: _isDeletingCalendar,
                              onModify: _focusOperationsForEditing,
                              onDelete: _deleteCurrentCalendar,
                            ),
                          ],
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
      searchHint: 'Rechercher par parcelle, culture ou variété',
      emptyMessage: 'Aucune parcelle ne correspond à cette recherche.',
      options: parcels.asMap().entries.map((entry) {
        final parcel = entry.value;
        final hasCrop = (parcel.culture ?? '').trim().isNotEmpty;
        return SmartSelectionOption<int>(
          value: entry.key,
          title: parcel.name,
          subtitle: [parcel.culture, parcel.variety]
              .whereType<String>()
              .where((item) => item.trim().isNotEmpty)
              .map(CropCatalog.labelOf)
              .join(', '),
          warning: hasCrop ? null : 'Culture non renseignée',
          leading: ParcelThumbnail(
            parcelId: parcel.id,
            parcelName: parcel.name,
          ),
        );
      }).toList(),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selectedParcel = parcels.elementAtOrNull(selectedIndex);
    return AgriPickField(
      label: 'Parcelle',
      value: selectedParcel?.name,
      hint: 'Choisir une parcelle',
      leading: selectedParcel == null
          ? null
          : ParcelThumbnail(
              parcelId: selectedParcel.id,
              parcelName: selectedParcel.name,
              size: 32,
            ),
      onTap: () => _openSelector(context),
    );
  }
}

class _ParcelCultureSummary extends StatelessWidget {
  const _ParcelCultureSummary({required this.parcel});

  final _PlanningParcel parcel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanel(
          children: [
            AgriValueRow('Culture', parcel.cultureLabel),
            AgriValueRow('Variété', parcel.varietyLabel),
            AgriValueRow('Irrigation', parcel.irrigationLabel),
            AgriValueRow('Culture précédente', parcel.previousCropLabel),
          ],
        ),
        for (final alert in _rotationAlerts(parcel)) ...[
          const SizedBox(height: 10),
          AgriNotice(alert, tone: AgriNoticeTone.warning),
        ],
      ],
    );
  }
}

class _StartDateCard extends StatelessWidget {
  const _StartDateCard({
    required this.startLabel,
    required this.startDate,
    required this.assessment,
    required this.preStartSummary,
    required this.onChanged,
    required this.onShowSuggestion,
  });

  final String startLabel;
  final DateTime startDate;
  final AgriNotice? assessment;
  final _PreStartOperationSummary? preStartSummary;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onShowSuggestion;

  @override
  Widget build(BuildContext context) {
    final summary = preStartSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        AgriDateField(
          label: startLabel,
          value: startDate,
          firstDate: DateTime(DateTime.now().year - 2),
          onChanged: (date) => onChanged(date!),
        ),
        ?assessment,
        if (summary != null && summary.hasOperations)
          _PreStartNotice(summary: summary, startLabel: startLabel),
        if (onShowSuggestion != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onShowSuggestion,
              icon: const Icon(Icons.event_available_outlined, size: 20),
              label: const Text('Voir la date conseillée'),
            ),
          ),
      ],
    );
  }
}

/// Tâches de préparation prévues avant la mise en place.
class _PreStartNotice extends StatelessWidget {
  const _PreStartNotice({required this.summary, required this.startLabel});

  final _PreStartOperationSummary summary;
  final String startLabel;

  @override
  Widget build(BuildContext context) {
    const shown = 3;
    final hidden = summary.operations.length - shown;
    final tasks = [
      for (final operation in summary.operations.take(shown))
        '${operation.label}, le ${longDate(operation.startDate)}',
      if (hidden > 0) 'et ${countLabel(hidden, 'autre')}',
    ].join('\n');
    if (summary.hasPastOperations) {
      return AgriNotice(
        '$tasks\nDécalez la date si elles ne sont pas encore faites.',
        title:
            '${countLabel(summary.pastCount, 'tâche')} à faire avant aujourd’hui',
        tone: AgriNoticeTone.warning,
      );
    }
    return AgriNotice(
      tasks,
      title: 'À préparer avant la ${startLabel.toLowerCase()}',
    );
  }
}

class _TemplateSummary extends StatelessWidget {
  const _TemplateSummary({required this.template, required this.startDate});

  final _PlanningTemplate template;
  final DateTime startDate;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        AgriValueRow(
          'Période conseillée',
          _optimalWindowForStart(template, startDate),
        ),
        AgriValueRow(
          'Récolte indicative',
          _shiftTemplateDateLabel(
            template.harvestLabel,
            template.modelStart,
            startDate,
          ),
        ),
        AgriValueRow(
          'Opérations prévues',
          '${template.actionableOperationCount}',
        ),
      ],
    );
  }
}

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
    final next = nextOperation;
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Calendrier en cours',
                  style: AppTextStyles.headlineSmall,
                ),
              ),
              Text(
                countLabel(operationCount, 'opération'),
                style: AppTextStyles.bodySmall,
              ),
              AgriRowMenu([
                AgriRowAction(
                  'Supprimer le calendrier',
                  onDeleteCalendar,
                  danger: true,
                ),
              ]),
            ],
          ),
        ),
        if (next != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NextOperationInline(operation: next),
                // Les conseils ne servent plus une fois l'opération faite.
                if (!next.isExecuted) ...[
                  const SizedBox(height: 12),
                  _NextOperationGuidancePreview(operation: next),
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: deleting ? null : onOpenCalendar,
              child: Text(deleting ? 'Suppression…' : 'Ouvrir le calendrier'),
            ),
          ),
        ),
      ],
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
                style: AppTextStyles.bodySmall.copyWith(color: badgeColor),
              ),
              const SizedBox(height: 3),
              Text(
                active
                    ? '${operation.label}, ${_operationWindowStatusLabel(window)}'
                    : '${operation.label}, le ${longDate(operation.startDate)}',
                style: AppTextStyles.titleLarge,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          maxItems: 2,
        ),
      ],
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
    final next = nextOperation;
    if (activeOperations.isEmpty) {
      return next == null
          ? const SizedBox.shrink()
          : _NextOperationCard(operation: next);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgriPanelTitle(
          'C’est le bon moment',
          detail: countLabel(activeOperations.length, 'tâche'),
        ),
        AgriPanel(
          children: [
            for (final operation in activeOperations)
              _ActiveOperationWindowCard(operation: operation),
            if (next != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Text(
                  'Ensuite : ${next.title}, le ${longDate(next.startDate)}',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ActiveOperationWindowCard extends StatelessWidget {
  const _ActiveOperationWindowCard({required this.operation});

  final _PlanningOperation operation;

  @override
  Widget build(BuildContext context) {
    final window = _operationExecutionWindow(operation);
    final guidance = _compactGuidanceFor(
      advisoryForOperationCode(operation.operationCode),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(operation.label, style: AppTextStyles.titleLarge),
          const SizedBox(height: 2),
          Text(
            window == null
                ? 'Date conseillée : ${longDate(operation.startDate)}'
                : _operationWindowStatusLabel(window),
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 12),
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
          child: Text.rich(
            TextSpan(
              style: AppTextStyles.bodyMedium,
              children: [
                TextSpan(
                  text: '$title$separator',
                  style: AppTextStyles.titleMedium,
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
                Expanded(child: Text(sign, style: AppTextStyles.bodySmall)),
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
    final isLate = _isPlannedOperationLate(operation);
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isLate ? Icons.history_outlined : Icons.schedule_outlined,
                color: isLate ? AppColors.warning : AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLate ? 'Dernière tâche prévue' : 'Prochaine tâche',
                      style: AppTextStyles.bodySmall,
                    ),
                    Text(operation.label, style: AppTextStyles.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Prévue le ${longDate(operation.startDate)}',
                      style: AppTextStyles.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.onPropose, required this.onCreate});

  final VoidCallback onPropose;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        FilledButton(
          onPressed: onPropose,
          child: const Text('Proposer un itinéraire'),
        ),
        OutlinedButton(onPressed: onCreate, child: const Text('Créer le mien')),
      ],
    );
  }
}

/// Actions sur tout le calendrier, en bas de page.
class _CalendarEditorActionBar extends StatelessWidget {
  const _CalendarEditorActionBar({
    required this.canModify,
    required this.deleting,
    required this.onModify,
    required this.onDelete,
  });

  final bool canModify;
  final bool deleting;
  final VoidCallback onModify;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        if (canModify)
          TextButton.icon(
            onPressed: deleting ? null : onModify,
            icon: const Icon(Icons.edit_calendar_outlined, size: 20),
            label: const Text('Changer une date'),
          ),
        TextButton.icon(
          onPressed: deleting ? null : onDelete,
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          icon: deleting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline, size: 20),
          label: Text(deleting ? 'Suppression…' : 'Supprimer le calendrier'),
        ),
      ],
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
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${countLabel(operationCount, 'opération')} dans cette proposition',
                style: AppTextStyles.titleLarge,
              ),
              const SizedBox(height: 2),
              const Text(
                'Rien n’est encore enregistré. Vous pourrez changer chaque date ensuite.',
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: saving ? null : onSave,
                    child: Text(
                      saving ? 'Enregistrement…' : 'Enregistrer le calendrier',
                    ),
                  ),
                  TextButton(
                    onPressed: saving ? null : onCancel,
                    child: const Text('Ne pas enregistrer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Repère d'une catégorie d'opération, dans les listes et les fiches.
class _CategoryIcon extends StatelessWidget {
  const _CategoryIcon(this.category);

  final String category;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 40,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Icon(
        _iconForCategory(category),
        color: AppColors.primary,
        size: 22,
      ),
    ),
  );
}

/// Un conseil de la fiche : son titre, puis un texte ou des points.
class _Advice extends StatelessWidget {
  const _Advice(
    this.title, {
    this.text,
    this.points = const [],
    this.isWarning = false,
  });

  final String title;
  final String? text;
  final List<String> points;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(title, style: AppTextStyles.titleMedium),
        if (text != null)
          Text(text!, style: AppTextStyles.bodyMedium.copyWith(height: 1.45)),
        if (points.isNotEmpty) _Points(points, isWarning: isWarning),
      ],
    );
  }
}

/// Liste courte, un point par ligne.
class _Points extends StatelessWidget {
  const _Points(this.points, {this.isWarning = false});

  final List<String> points;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        for (final point in points)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  isWarning ? Icons.close : Icons.check,
                  size: 16,
                  color: isWarning ? AppColors.warning : AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(point, style: AppTextStyles.bodyMedium)),
            ],
          ),
      ],
    );
  }
}

/// Ajouter une opération au calendrier, ou corriger une opération prévue.
class _OperationForm extends StatefulWidget {
  const _OperationForm({
    required this.parcelName,
    required this.existing,
    required this.suggestedCode,
    required this.suggestedCategory,
    required this.suggestedTitle,
    required this.initialDate,
    required this.firstDate,
    required this.cropStart,
    required this.startLabel,
  });

  final String parcelName;
  final _PlanningOperation? existing;

  /// Opération choisie dans la liste proposée, quand on en ajoute une.
  final String suggestedCode;
  final String suggestedCategory;
  final String suggestedTitle;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime cropStart;
  final String startLabel;

  @override
  State<_OperationForm> createState() => _OperationFormState();
}

class _OperationFormState extends State<_OperationForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.existing?.title ?? widget.suggestedTitle,
  );
  late final _hours = TextEditingController(
    text: numberInput(widget.existing?.laborUserHoursPerHa),
  );
  late final _note = TextEditingController(
    text: _canEditNote ? widget.existing?.userNote ?? '' : '',
  );
  late String _category = _manualCategoryOf(
    widget.existing?.category ?? widget.suggestedCategory,
  );
  late DateTime _date = widget.existing?.startDate ?? widget.initialDate;
  late DateTime? _lastDay = switch (widget.existing?.endDate) {
    final end? when end.isAfter(_date) => end,
    _ => null,
  };

  /// Le nom et la catégorie d'une opération du modèle ne changent pas.
  bool get _canRename {
    final existing = widget.existing;
    if (existing == null) {
      return widget.suggestedCode.isEmpty ||
          widget.suggestedCode == 'CUSTOM_OPERATION';
    }
    return existing.sourceOperation == 'operation_personnalisee' ||
        existing.backendPlannedOperationId == null;
  }

  bool get _canEditNote =>
      widget.existing?.sourceOperation != 'suggeree_modele';

  bool get _isOutsideRecommendedWindow {
    final start = widget.existing?.recommendedStartDate;
    final end = widget.existing?.recommendedEndDate;
    if (start == null || end == null) return false;
    return DateUtils.dateOnly(_date).isBefore(start) || _date.isAfter(end);
  }

  @override
  void dispose() {
    _title.dispose();
    _hours.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!validateForm(_formKey)) return;
    final existing = widget.existing;
    final title = _title.text.trim();
    final lastDay = _lastDay;
    final period = lastDay == null
        ? _formatDate(_date)
        : '${_formatDate(_date)} - ${_formatDate(lastDay)}';
    final note = _canEditNote ? _note.text.trim() : existing?.userNote;
    final code = _canRename
        ? _fallbackOperationCode(title)
        : existing?.operationCode ?? widget.suggestedCode;
    final category = _canRename
        ? _category
        : existing?.category ?? widget.suggestedCategory;
    final base =
        existing ??
        _PlanningOperation(
          id: _newOperationId(title, _date),
          title: title,
          startDate: _date,
          endDate: null,
          intervalLabel: period,
          description: note ?? '',
          operationCode: code,
          category: category,
          justification: 'Opération ajoutée manuellement par l’utilisateur.',
          certainty: 'à confirmer au champ',
          color: _colorForOperation(title),
        );
    Navigator.of(context).pop(
      base.copyWith(
        title: title,
        startDate: _date,
        endDate: lastDay,
        intervalLabel: period,
        description: note ?? existing?.description ?? '',
        operationCode: code,
        category: category,
        color: _colorForOperation(title),
        userNote: note,
        laborUserHoursPerHa: parseNumber(_hours.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final suggested = existing?.suggestedDate;
    final reference = existing?.laborReferenceHoursPerHa;
    return Form(
      key: _formKey,
      child: AgriSheet(
        title: existing == null
            ? 'Ajouter une opération'
            : 'Modifier l’opération',
        subtitle: widget.parcelName,
        action: FilledButton(
          onPressed: _save,
          child: Text(existing == null ? 'Ajouter au planning' : 'Enregistrer'),
        ),
        children: [
          AgriTextField(
            controller: _title,
            label: 'Opération',
            hint: 'Exemple : fertilisation',
            readOnly: !_canRename,
            validator: checkRequired,
          ),
          if (_canRename)
            AgriSelect<String>(
              label: 'Catégorie',
              value: _category,
              options: {
                for (final category in _manualOperationCategories)
                  category: category,
              },
              onChanged: (category) => setState(() => _category = category!),
            ),
          AgriFieldRow([
            AgriDateField(
              label: 'Date prévue',
              value: _date,
              firstDate: widget.firstDate,
              onChanged: (date) => setState(() {
                _date = date!;
                if (_lastDay?.isAfter(_date) != true) _lastDay = null;
              }),
            ),
            AgriDateField(
              label: 'Au plus tard',
              value: _lastDay,
              optional: true,
              firstDate: DateUtils.addDaysToDate(_date, 1),
              onChanged: (date) => setState(() => _lastDay = date),
            ),
          ]),
          if (_isOutsideRecommendedWindow)
            AgriNotice(
              'Cette date est hors de la période conseillée, du ${_formatDate(existing!.recommendedStartDate!)} au ${_formatDate(existing.recommendedEndDate!)}.',
              tone: AgriNoticeTone.warning,
              action: suggested == null
                  ? null
                  : TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => setState(() {
                        _date = suggested;
                        _lastDay = null;
                      }),
                      child: Text('Prendre le ${longDate(suggested)}'),
                    ),
            )
          else if (DateUtils.dateOnly(
            _date,
          ).isBefore(DateUtils.dateOnly(widget.cropStart)))
            AgriNotice(
              'Cette opération a lieu avant la ${widget.startLabel.toLowerCase()}. C’est normal pour la préparation du sol ou la fumure de fond.',
            ),
          AgriTextField(
            controller: _hours,
            label: 'Temps de travail',
            unit: 'h/ha',
            optional: true,
            helper: reference == null
                ? 'Sert à répartir le coût de la main-d’œuvre.'
                : 'Référence ENA-AgriPilot : ${_formatCompactNumber(reference)} h par hectare.',
            validator: (value) =>
                checkOptionalNumber(value) ??
                (parseNumber(value!) == 0 ? 'Indiquez plus de 0 heure.' : null),
          ),
          if (_canEditNote)
            AgriTextField(
              controller: _note,
              label: 'Note',
              optional: true,
              maxLines: 3,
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
    final views = [
      _CalendarView.operations,
      _CalendarView.calendar,
      if (showStages) _CalendarView.stages,
    ];
    return AgriTabs(
      tabs: const [
        AgriTab('Tâches'),
        AgriTab('Calendrier'),
        AgriTab('Stades'),
      ].take(views.length).toList(),
      selected: math.max(0, views.indexOf(value)),
      onSelect: (index) => onChanged(views[index]),
    );
  }
}

class _PlanningLoader extends StatelessWidget {
  const _PlanningLoader();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 15),
          child: Row(
            children: [
              AgriSkeleton(width: 70, height: 14),
              SizedBox(width: 20),
              AgriSkeleton(width: 80, height: 14),
              SizedBox(width: 20),
              AgriSkeleton(width: 80, height: 14),
            ],
          ),
        ),
        SizedBox(height: 16),
        AgriListSkeleton(rows: 6),
      ],
    );
  }
}

/// Une partie du planning manque à l'écran : le dire évite de croire qu'il n'y
/// a rien à faire.
class _UnreadPlansNotice extends StatelessWidget {
  const _UnreadPlansNotice({required this.count, required this.onRetry});

  final int count;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AgriNotice(
      count == 1
          ? 'Le calendrier d’une parcelle n’a pas pu être chargé.'
          : 'Les calendriers de $count parcelles n’ont pas pu être chargés.',
      tone: AgriNoticeTone.warning,
      action: TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: onRetry,
        child: const Text('Réessayer'),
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
    return CropCatalog.labelOf(text);
  }

  String get varietyLabel {
    final text = variety?.trim();
    if (text == null || text.isEmpty) return 'Variété non définie';
    return CropCatalog.labelOf(text);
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

  /// Titre à afficher ; [title] repart au serveur tel quel.
  String get label => withAccents(title);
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
        return 'Suggestion ENA-AgriPilot';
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
        label: 'Arrière-saison',
        startMonth: 7,
        startDay: 15,
        endMonth: 9,
        endDay: 30,
        options: ['Arrière-saison'],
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
      'Arrière-saison',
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
            'Labour profond, ameublissement du sol et préparation d’une structure favorable au développement des tubercules.',
      ),
      _OperationDefinition(
        title: 'Fumure de fond',
        operationCode: 'POTATO_SOIL_PREPARATION_AND_BASE_FERTILIZATION',
        modelDate: _date(2026, 2, 1),
        modelIntervalStart: _date(2026, 1, 25),
        modelIntervalEnd: _date(2026, 2, 12),
        description:
            'Apport organique ou minéral avant plantation selon l’analyse du sol.',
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
        title: 'Levée et installation',
        modelDate: _date(2026, 3, 1),
        modelEndDate: _date(2026, 3, 15),
        modelIntervalStart: _date(2026, 2, 15),
        modelIntervalEnd: _date(2026, 3, 15),
        description:
            'Surveiller la levée, l’humidité du sol et les manques de reprise.',
      ),
      _OperationDefinition(
        title: 'Premier binage',
        operationCode: 'POTATO_FIRST_HOEING',
        modelDate: _date(2026, 3, 25),
        modelIntervalStart: _date(2026, 3, 20),
        modelIntervalEnd: _date(2026, 3, 30),
        description:
            'Éliminer les adventices et casser la croûte superficielle.',
      ),
      _OperationDefinition(
        title: 'Premier buttage',
        operationCode: 'POTATO_FIRST_HILLING',
        modelDate: _date(2026, 4, 1),
        modelIntervalStart: _date(2026, 3, 28),
        modelIntervalEnd: _date(2026, 4, 8),
        description:
            'Ramener la terre autour des plants pour protéger les tubercules.',
      ),
      _OperationDefinition(
        title: 'Irrigation mi-croissance',
        operationCode: 'POTATO_MID_GROWTH_IRRIGATION',
        modelDate: _date(2026, 3, 27),
        modelIntervalStart: _date(2026, 3, 20),
        modelIntervalEnd: _date(2026, 4, 5),
        description:
            'Maintenir une humidité régulière pendant l’installation végétative.',
      ),
      _OperationDefinition(
        title: 'Début tubérisation',
        modelDate: _date(2026, 4, 12),
        description:
            'Phase sensible au stress hydrique. Contrôler l’humidité et l’état sanitaire.',
      ),
      _OperationDefinition(
        title: 'Irrigation tubérisation',
        operationCode: 'POTATO_TUBERIZATION_IRRIGATION',
        modelDate: _date(2026, 4, 15),
        modelIntervalStart: _date(2026, 4, 12),
        modelIntervalEnd: _date(2026, 4, 25),
        description:
            'Apporter l’eau nécessaire pour accompagner la formation des tubercules.',
      ),
      _OperationDefinition(
        title: 'Deuxième buttage',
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
        title: 'Deuxième binage',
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
            'Début du grossissement actif. Suivre les besoins hydriques et nutritifs.',
      ),
      _OperationDefinition(
        title: 'Irrigation grossissement',
        operationCode: 'POTATO_BULKING_IRRIGATION',
        modelDate: _date(2026, 5, 5),
        modelIntervalStart: _date(2026, 5, 1),
        modelIntervalEnd: _date(2026, 5, 20),
        description:
            'Éviter les alternances sécheresse-excès d’eau pendant le grossissement.',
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
            'Observer les symptômes, la météo favorable aux maladies et la présence de ravageurs.',
      ),
      _OperationDefinition(
        title: 'Arrêt irrigation',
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
            'Récolter lorsque les tubercules sont formés et que la peau est suffisamment ferme.',
      ),
      _OperationDefinition(
        title: 'Tri et stockage',
        modelDate: _date(2026, 6, 18),
        modelEndDate: _date(2026, 6, 30),
        modelIntervalStart: _date(2026, 6, 15),
        modelIntervalEnd: _date(2026, 6, 30),
        description:
            'Trier, éliminer les tubercules abîmés et stocker dans un local propre et aéré.',
      ),
    ],
  ),
  _PlanningTemplate(
    cultureName: 'Betterave potagère',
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
            'Apporter la fumure de fond avant semis selon la fertilité du sol.',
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
            'Semer en lignes régulières avec une profondeur adaptée et un bon rappuyage.',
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
        title: 'Irrigation de levée',
        modelDate: _date(2026, 4, 15),
        modelEndDate: _date(2026, 4, 30),
        modelIntervalStart: _date(2026, 4, 15),
        modelIntervalEnd: _date(2026, 4, 30),
        description:
            'Maintenir le sol humide jusqu’à la levée sans provoquer de battance.',
      ),
      _OperationDefinition(
        title: 'Levée',
        modelDate: _date(2026, 4, 30),
        modelIntervalStart: _date(2026, 4, 25),
        modelIntervalEnd: _date(2026, 5, 5),
        description:
            'Vérifier la densité de levée et identifier les zones à surveiller.',
      ),
      _OperationDefinition(
        title: 'Premier éclaircissage',
        operationCode: 'BEET_FIRST_THINNING',
        modelDate: _date(2026, 5, 10),
        modelIntervalStart: _date(2026, 5, 5),
        modelIntervalEnd: _date(2026, 5, 15),
        description:
            'Réduire la densité pour laisser assez d’espace au grossissement des racines.',
      ),
      _OperationDefinition(
        title: 'Deuxième éclaircissage',
        operationCode: 'BEET_SECOND_THINNING',
        modelDate: _date(2026, 5, 25),
        modelIntervalStart: _date(2026, 5, 20),
        modelIntervalEnd: _date(2026, 5, 30),
        description:
            'Corriger la densité finale et supprimer les plants faibles.',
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
        title: 'Binage et désherbage',
        operationCode: 'BEET_HOEING_OR_HILLING',
        modelDate: _date(2026, 6, 1),
        modelIntervalStart: _date(2026, 5, 25),
        modelIntervalEnd: _date(2026, 6, 5),
        description:
            'Limiter la concurrence des adventices et aérer la surface du sol.',
      ),
      _OperationDefinition(
        title: 'Début grossissement racines',
        modelDate: _date(2026, 6, 15),
        description:
            'Surveiller l’alimentation hydrique et éviter les stress pendant la formation des racines.',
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
            'Intervenir si le risque de carence en bore est identifié.',
      ),
      _OperationDefinition(
        title: 'Grossissement actif',
        modelDate: _date(2026, 7, 1),
        modelEndDate: _date(2026, 8, 15),
        modelIntervalStart: _date(2026, 7, 1),
        modelIntervalEnd: _date(2026, 8, 15),
        description:
            'Maintenir une irrigation régulière et suivre le calibre des racines.',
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
            'Récolter les racines au calibre souhaité en limitant les blessures.',
      ),
      _OperationDefinition(
        title: 'Tri et conservation',
        modelDate: _date(2026, 8, 30),
        modelEndDate: _date(2026, 9, 5),
        modelIntervalStart: _date(2026, 8, 28),
        modelIntervalEnd: _date(2026, 9, 5),
        description:
            'Trier les racines, retirer les produits abîmés et stocker dans de bonnes conditions.',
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
        label: 'Repiquage d’automne',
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
            'Apporter les éléments de base avant repiquage selon les besoins de la parcelle.',
      ),
      _OperationDefinition(
        title: 'Repiquage',
        operationCode: 'ONION_TRANSPLANTING',
        modelDate: _date(2026, 11, 1),
        modelIntervalStart: _date(2026, 10, 15),
        modelIntervalEnd: _date(2026, 11, 30),
        description:
            'Repiquer les plants sains avec un espacement régulier et arroser après plantation.',
      ),
      _OperationDefinition(
        title: 'Irrigation reprise',
        operationCode: 'ONION_ESTABLISHMENT_IRRIGATION',
        modelDate: _date(2026, 11, 1),
        modelEndDate: _date(2026, 11, 20),
        modelIntervalStart: _date(2026, 11, 1),
        modelIntervalEnd: _date(2026, 11, 20),
        description:
            'Assurer la reprise par des irrigations légères et régulières.',
      ),
      _OperationDefinition(
        title: 'Premier binage',
        modelDate: _date(2026, 12, 1),
        modelIntervalStart: _date(2026, 11, 25),
        modelIntervalEnd: _date(2026, 12, 10),
        description:
            'Désherber et aérer la surface du sol sans blesser les racines.',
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
        title: 'Deuxième binage',
        modelDate: _date(2027, 1, 10),
        modelIntervalStart: _date(2027, 1, 5),
        modelIntervalEnd: _date(2027, 1, 20),
        description:
            'Maintenir la parcelle propre et limiter la compétition des adventices.',
      ),
      _OperationDefinition(
        title: 'Début bulbaison',
        modelDate: _date(2027, 3, 1),
        description:
            'Phase sensible : suivre l’eau, l’azote et l’état sanitaire.',
      ),
      _OperationDefinition(
        title: 'Irrigation bulbaison',
        modelDate: _date(2027, 3, 5),
        modelEndDate: _date(2027, 4, 20),
        modelIntervalStart: _date(2027, 3, 1),
        modelIntervalEnd: _date(2027, 4, 25),
        description:
            'Maintenir une humidité régulière pour favoriser le grossissement des bulbes.',
      ),
      _OperationDefinition(
        title: 'Surveillance thrips et mildiou',
        modelDate: _date(2027, 3, 10),
        modelEndDate: _date(2027, 5, 15),
        modelIntervalStart: _date(2027, 3, 1),
        modelIntervalEnd: _date(2027, 5, 15),
        description:
            'Observer les attaques de thrips, les taches foliaires et les conditions favorables au mildiou.',
      ),
      _OperationDefinition(
        title: 'Arrêt irrigation',
        operationCode: 'ONION_STOP_IRRIGATION_BEFORE_HARVEST',
        modelDate: _date(2027, 5, 20),
        description:
            'Réduire puis arrêter l’irrigation pour favoriser la maturation et le séchage.',
      ),
      _OperationDefinition(
        title: 'Récolte',
        operationCode: 'ONION_HARVEST',
        modelDate: _date(2027, 6, 4),
        modelIntervalStart: _date(2027, 5, 25),
        modelIntervalEnd: _date(2027, 6, 15),
        description:
            'Récolter lorsque les feuilles sont couchées et que les bulbes sont mûrs.',
      ),
      _OperationDefinition(
        title: 'Séchage et stockage',
        operationCode: 'ONION_CURING',
        modelDate: _date(2027, 6, 5),
        modelEndDate: _date(2027, 6, 20),
        modelIntervalStart: _date(2027, 6, 4),
        modelIntervalEnd: _date(2027, 6, 20),
        description:
            'Sécher les bulbes, trier et stocker dans un endroit sec et aéré.',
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
        description: 'Apporter une fumure équilibrée sans excès d’azote.',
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
            'Semer peu profond en lignes régulières et maintenir le sol humide.',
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
        title: 'Irrigation de levée',
        modelDate: _date(2026, 2, 15),
        modelEndDate: _date(2026, 3, 5),
        modelIntervalStart: _date(2026, 2, 15),
        modelIntervalEnd: _date(2026, 3, 5),
        description: 'Assurer une humidité constante pendant la germination.',
      ),
      _OperationDefinition(
        title: 'Levée',
        modelDate: _date(2026, 3, 5),
        modelIntervalStart: _date(2026, 3, 1),
        modelIntervalEnd: _date(2026, 3, 10),
        description:
            'Vérifier la levée, la densité et l’homogénéité des lignes.',
      ),
      _OperationDefinition(
        title: 'Premier éclaircissage',
        modelDate: _date(2026, 3, 20),
        modelIntervalStart: _date(2026, 3, 15),
        modelIntervalEnd: _date(2026, 3, 25),
        description: 'Éclaircir pour limiter la concurrence entre les racines.',
      ),
      _OperationDefinition(
        title: 'Désherbage',
        modelDate: _date(2026, 3, 25),
        modelIntervalStart: _date(2026, 3, 15),
        modelIntervalEnd: _date(2026, 4, 10),
        description: 'Maintenir la parcelle propre, surtout en début de cycle.',
      ),
      _OperationDefinition(
        title: 'Deuxième éclaircissage',
        modelDate: _date(2026, 4, 5),
        modelIntervalStart: _date(2026, 3, 30),
        modelIntervalEnd: _date(2026, 4, 10),
        description:
            'Ajuster la densité finale pour obtenir un calibre régulier.',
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
        title: 'Début grossissement racines',
        modelDate: _date(2026, 4, 15),
        description:
            'Surveiller l’humidité du sol et éviter les stress hydriques.',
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
            'Arroser régulièrement pour un grossissement homogène des racines.',
      ),
      _OperationDefinition(
        title: 'Surveillance alternariose et mouche',
        modelDate: _date(2026, 4, 20),
        modelEndDate: _date(2026, 5, 15),
        modelIntervalStart: _date(2026, 4, 1),
        modelIntervalEnd: _date(2026, 5, 15),
        description:
            'Observer le feuillage et les symptômes d’attaque de mouche de la carotte.',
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
            'Trier, laver si nécessaire et conserver dans des conditions fraîches.',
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
      'Alerte rotation : la carotte ne devrait pas revenir trop rapidement sur la même parcelle.',
    ];
  }

  if (culture.contains('carotte') && previous.contains('luzerne')) {
    return const [
      'Alerte agronomique : risque de cavités racinaires pour la carotte après luzerne.',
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

/// Nom d'une catégorie enregistrée sous forme de code : « semis_plantation ».
String _categoryLabel(String category) {
  final label = switch (_normalize(category)) {
    'preparation sol' || 'preparation du sol' => 'Préparation du sol',
    'semis plantation' => 'Semis et plantation',
    'traitement phyto' => 'Traitement phytosanitaire',
    'recolte' => 'Récolte',
    _ => category.replaceAll('_', ' ').trim(),
  };
  return label.isEmpty
      ? 'Non précisée'
      : '${label[0].toUpperCase()}${label.substring(1)}';
}

/// Choix du formulaire qui correspond à une catégorie enregistrée.
String _manualCategoryOf(String category) {
  final names = {_normalize(category), _normalize(_categoryLabel(category))};
  return _manualOperationCategories.firstWhere(
    (choice) => names.contains(_normalize(choice)),
    orElse: () => 'Autre',
  );
}

PlannedTask _plannedTask(_PlanningOperation operation) {
  final window = _operationExecutionWindow(operation);
  final hasWindow = window != null && !window.isSingleDay;
  return PlannedTask(
    id: operation.id,
    title: operation.label,
    category: _categoryLabel(operation.category),
    icon: _iconForOperationAdvisory(
      advisoryForOperationCode(operation.operationCode),
    ),
    date: operation.startDate,
    windowStart: hasWindow ? window.startDate : null,
    windowEnd: hasWindow ? window.endDate : null,
    isDone: operation.isExecuted,
    description: operation.description,
    doneOn: operation.executionDate,
    isOutsideWindow: operation.isOutsideRecommendedWindow,
  );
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
        name: 'Installation / levée',
        modelStart: _date(2026, 2, 15),
        modelEnd: _date(2026, 3, 10),
        description:
            'Mise en place de la culture et émergence progressive des parties aériennes.',
        precision: 'assez fiable',
      ),
      _StageDefinition(
        name: 'Croissance végétative',
        modelStart: _date(2026, 3, 11),
        modelEnd: _date(2026, 4, 10),
        description: 'Développement du feuillage et de l’appareil végétatif.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Tubérisation',
        modelStart: _date(2026, 4, 11),
        modelEnd: _date(2026, 4, 20),
        description: 'Début de formation des tubercules.',
        precision: 'assez fiable',
      ),
      _StageDefinition(
        name: 'Grossissement des tubercules',
        modelStart: _date(2026, 4, 21),
        modelEnd: _date(2026, 5, 31),
        description: 'Accumulation de matière dans les tubercules.',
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
        name: 'Reprise après repiquage',
        modelStart: _date(2026, 11, 1),
        modelEnd: _date(2026, 11, 20),
        description: 'Les plants se réinstallent au champ.',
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
        name: 'Germination / levée',
        modelStart: _date(2026, 2, 15),
        modelEnd: _date(2026, 3, 10),
        description: 'Sortie progressive des plantules.',
        precision: 'dépend fortement de la variété / météo',
      ),
      _StageDefinition(
        name: 'Développement foliaire jeune',
        modelStart: _date(2026, 3, 11),
        modelEnd: _date(2026, 4, 5),
        description: 'Mise en place des premières vraies feuilles.',
        precision: 'indicatif',
      ),
      _StageDefinition(
        name: 'Début grossissement des racines',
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
        description: 'Stade associé au premier éclaircissage.',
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
        description: 'Récolte possible selon le calibre recherché.',
        precision: 'indicatif',
      ),
    ];
  }
  return const [];
}

/// Dit si la date de départ convient à la culture.
AgriNotice? _dateSuitability(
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
    final suggested = validation.suggestedDate;
    return AgriNotice(
      suggested == null
          ? validation.message
          : '${validation.message}\nDate conseillée : ${longDate(suggested)}.',
      tone: AgriNoticeTone.warning,
    );
  }
  final window = validation.windows
      .where((window) => window.contains(startDate))
      .firstOrNull;
  return AgriNotice(
    'Bonne période pour cette culture : ${window?.displayLabel ?? _optimalWindowForStart(template, startDate)}.',
    tone: AgriNoticeTone.success,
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
          "ENA-AgriPilot n’a pas encore de période agronomique configurée pour ce choix. Essayez un autre type de campagne ou créez votre itinéraire manuellement.",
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
    return 'ENA-AgriPilot ne peut pas créer de calendrier avec cette date car aucune opération réalisable n’est disponible.';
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
  return '$base Attention, avant aujourd’hui : ${countLabel(summary.pastCount, 'tâche')}.';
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
    return 'Période conseillée ouverte aujourd’hui, jusqu’au ${longDate(window.endDate)}';
  }
  if (DateUtils.isSameDay(today, window.endDate)) {
    return 'Dernier jour de la période conseillée';
  }
  return 'Période conseillée ouverte jusqu’au ${longDate(window.endDate)}';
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
  if (days > 0) {
    return 'Réalisée ${countLabel(days, 'jour')} après la date planifiée';
  }
  return 'Réalisée ${countLabel(days.abs(), 'jour')} avant la date planifiée';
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
  if (normalized.contains('irrigation')) return AppColors.info;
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
