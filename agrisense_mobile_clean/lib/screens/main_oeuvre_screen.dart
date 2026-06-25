import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/form_draft_storage.dart';
import '../services/main_oeuvre_api.dart';
import '../services/photo_picker.dart';
import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_text_field.dart';
import '../widgets/empty_state.dart';
import '../widgets/bottom_sheet_handle.dart';
import '../widgets/search_field.dart';
import 'profile_screen.dart';
import 'worker_detail_screen.dart';

class MainOeuvreScreen extends StatefulWidget {
  const MainOeuvreScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<MainOeuvreScreen> createState() => _MainOeuvreScreenState();
}

class _MainOeuvreScreenState extends State<MainOeuvreScreen>
    with SingleTickerProviderStateMixin {
  final _api = MainOeuvreApi();
  late final TabController _tabController;
  late AppUser _currentUser;

  var _isLoading = true;
  String? _error;
  var _workers = <WorkforcePerson>[];
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _tabController = TabController(length: 1, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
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
        _workers = rows;
        _isLoading = false;
      });
    } on MainOeuvreApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement de la main-d’œuvre impossible';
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

  Future<void> _openForm({WorkforcePerson? worker}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _WorkforceFormSheet(
        api: _api,
        exploitationId: widget.exploitation.id,
        worker: worker,
        defaultType: 'permanent',
      ),
    );
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _toggleActive(WorkforcePerson worker) async {
    try {
      await _api.setActive(worker.cin, !worker.active);
      await _load();
    } on MainOeuvreApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Changement de statut impossible');
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  List<WorkforcePerson> _tabWorkers(int index) {
    List<WorkforcePerson> base;
    if (index == 0) {
      base = _workers.where((worker) => worker.type == 'permanent').toList();
    } else if (index == 1) {
      base = _workers
          .where((worker) => worker.type == 'occasionnel_individuel')
          .toList();
    } else {
      base = _workers
          .where(
            (worker) =>
                worker.type == 'equipe_saisonniere' ||
                worker.type == 'prestataire',
          )
          .toList();
    }
    if (_searchQuery.isEmpty) return base;
    final q = _searchQuery.toLowerCase();
    return base.where((w) {
      final fullName = '${w.firstName ?? ''} ${w.name}'.toLowerCase().trim();
      return fullName.contains(q) ||
          (w.role?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Main-d’œuvre',
                  trailing: IconButton(
                    tooltip: 'Profil',
                    onPressed: _openProfile,
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                SearchField(
                  controller: _searchController,
                  hintText: 'Rechercher un ouvrier...',
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
                const SizedBox(height: 8),
                TabBar(
                  controller: _tabController,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.muted,
                  indicatorColor: AppColors.primary,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w900),
                  tabs: const [Tab(text: 'Permanents')],
                ),
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        )
                      : _error != null
                      ? _MainOeuvreError(message: _error!, onRetry: _load)
                      : TabBarView(
                          controller: _tabController,
                          children: [
                            _WorkforceList(
                              user: _currentUser,
                              workers: _tabWorkers(0),
                              emptyIcon: Icons.groups_2_outlined,
                              emptyMessage:
                                  'Aucun permanent enregistré pour le moment.',
                              onRefresh: _load,
                              onEdit: (worker) => _openForm(worker: worker),
                              onToggleActive: _toggleActive,
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
                  child: FilledButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      textStyle: const TextStyle(fontWeight: FontWeight.w900),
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

class _WorkforceFormSheet extends StatefulWidget {
  const _WorkforceFormSheet({
    required this.api,
    required this.exploitationId,
    required this.defaultType,
    this.worker,
  });

  final MainOeuvreApi api;
  final int exploitationId;
  final String defaultType;
  final WorkforcePerson? worker;

  @override
  State<_WorkforceFormSheet> createState() => _WorkforceFormSheetState();
}

class _WorkforceFormSheetState extends State<_WorkforceFormSheet> {
  final _draftStorage = const FormDraftStorage();
  final _nameController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _roleController = TextEditingController();
  final _functionOtherController = TextEditingController();
  final _hourlyController = TextEditingController();
  final _salaryController = TextEditingController();
  final _socialContributionsController = TextEditingController();
  final _hoursController = TextEditingController();
  final _cnssNumberController = TextEditingController();
  final _defaultTariffController = TextEditingController();
  final _usualTaskController = TextEditingController();
  final _remarkController = TextEditingController();

  late String _type;
  var _categoryValue = 'ouvriers_non_qualifies_saisonniers';
  var _functionValue = 'Ouvrier agricole polyvalent';
  var _costMode = 'automatique';
  var _defaultPaymentMode = 'horaire';
  var _declaredCnss = false;
  var _active = true;
  var _isSaving = false;
  DateTime? _startDate;
  DateTime? _cnssAffiliationDate;
  String? _photoUrl;
  Timer? _draftDebounce;
  bool _restoringDraft = false;
  bool _draftPersistenceEnabled = true;

  bool get _isEdit => widget.worker != null;
  bool get _isPermanent => _type == 'permanent';
  String get _draftKey =>
      'workforce.${widget.exploitationId}.${widget.defaultType}';
  double get _salaryValue => _parseNumber(_salaryController.text) ?? 0;
  double get _socialContributionsValue =>
      _parseNumber(_socialContributionsController.text) ?? 0;
  double get _monthlyTotal => _salaryValue + _socialContributionsValue;
  double get _calculatedHourlyCost => _monthlyTotal / 208;
  double? get _customHourlyCost => _parseNumber(_hourlyController.text);
  double? get _retainedHourlyCost =>
      _costMode == 'personnalise' ? _customHourlyCost : _calculatedHourlyCost;

  @override
  void initState() {
    super.initState();
    final worker = widget.worker;
    _type = worker?.type ?? widget.defaultType;
    if (worker != null) {
      _nameController.text = worker.name;
      _firstNameController.text = worker.firstName ?? '';
      _phoneController.text = worker.phone ?? '';
      final role = worker.role ?? '';
      _categoryValue =
          worker.category ?? _inferCategoryFromRole(role) ?? _categoryValue;
      final roleOptions = _roleOptionsForCategory(_categoryValue);
      if (roleOptions.containsKey(role)) {
        _functionValue = role;
      } else if (role.isNotEmpty) {
        _functionValue = 'Autre';
        _functionOtherController.text = role;
      } else {
        _functionValue = roleOptions.keys.first;
      }
      _roleController.text = role.isEmpty ? _functionValue : role;
      _hourlyController.text = worker.customHourlyCost == null
          ? ''
          : _formatNumber(worker.customHourlyCost!);
      _salaryController.text = worker.monthlySalary == null
          ? ''
          : _formatNumber(worker.monthlySalary!);
      _socialContributionsController.text =
          worker.monthlySocialContributions == null
          ? ''
          : _formatNumber(worker.monthlySocialContributions!);
      _hoursController.text = worker.monthlyHours == null
          ? ''
          : _formatNumber(worker.monthlyHours!);
      _declaredCnss = worker.declaredCnss ?? false;
      _cnssNumberController.text = worker.cnssNumber ?? '';
      _startDate = _parseDateString(worker.startDate);
      _cnssAffiliationDate = _parseDateString(worker.cnssAffiliationDate);
      _defaultPaymentMode =
          worker.defaultPaymentMode ??
          _paymentModesForWorkforceType(_type).keys.first;
      _defaultTariffController.text = worker.defaultTariff == null
          ? ''
          : _formatNumber(worker.defaultTariff!);
      _usualTaskController.text = worker.usualTask ?? '';
      _remarkController.text = worker.remark ?? '';
      _active = worker.active;
      _costMode = worker.hourlyCostMode == 'personnalise'
          ? 'personnalise'
          : 'automatique';
      _photoUrl = worker.photoUrl;
    } else {
      _defaultPaymentMode = _paymentModesForWorkforceType(_type).keys.first;
      _roleController.text = _functionValue;
    }
    _addCostListeners();
    _addDraftListeners();
    if (!_isEdit) {
      unawaited(_restoreDraftIfNeeded());
    }
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    if (!_isEdit && _draftPersistenceEnabled) {
      unawaited(_saveDraftNow());
    }
    _removeCostListeners();
    _removeDraftListeners();
    _nameController.dispose();
    _firstNameController.dispose();
    _phoneController.dispose();
    _roleController.dispose();
    _functionOtherController.dispose();
    _hourlyController.dispose();
    _salaryController.dispose();
    _socialContributionsController.dispose();
    _hoursController.dispose();
    _cnssNumberController.dispose();
    _defaultTariffController.dispose();
    _usualTaskController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  void _addCostListeners() {
    for (final controller in [
      _hourlyController,
      _salaryController,
      _socialContributionsController,
      _hoursController,
    ]) {
      controller.addListener(_refreshCostPreview);
    }
  }

  void _removeCostListeners() {
    for (final controller in [
      _hourlyController,
      _salaryController,
      _socialContributionsController,
      _hoursController,
    ]) {
      controller.removeListener(_refreshCostPreview);
    }
  }

  List<TextEditingController> get _draftControllers => [
    _nameController,
    _firstNameController,
    _phoneController,
    _roleController,
    _functionOtherController,
    _hourlyController,
    _salaryController,
    _socialContributionsController,
    _hoursController,
    _cnssNumberController,
    _defaultTariffController,
    _usualTaskController,
    _remarkController,
  ];

  void _addDraftListeners() {
    for (final controller in _draftControllers) {
      controller.addListener(_scheduleDraftSave);
    }
  }

  void _removeDraftListeners() {
    for (final controller in _draftControllers) {
      controller.removeListener(_scheduleDraftSave);
    }
  }

  void _refreshCostPreview() {
    if (mounted) setState(() {});
  }

  void _setDraftedState(VoidCallback update) {
    setState(update);
    _scheduleDraftSave();
  }

  Future<void> _restoreDraftIfNeeded() async {
    final draft = await _draftStorage.read(_draftKey);
    if (!mounted || draft == null) return;

    _restoringDraft = true;
    setState(() {
      _type = _draftText(draft, 'type', fallback: _type);
      _nameController.text = _draftText(draft, 'name');
      _firstNameController.text = _draftText(draft, 'firstName');
      _phoneController.text = _draftText(draft, 'phone');
      _roleController.text = _draftText(draft, 'role');
      _functionOtherController.text = _draftText(draft, 'functionOther');
      _hourlyController.text = _draftText(draft, 'hourly');
      _salaryController.text = _draftText(draft, 'salary');
      _socialContributionsController.text = _draftText(
        draft,
        'socialContributions',
      );
      _hoursController.text = _draftText(draft, 'hours');
      _cnssNumberController.text = _draftText(draft, 'cnssNumber');
      _defaultTariffController.text = _draftText(draft, 'defaultTariff');
      _usualTaskController.text = _draftText(draft, 'usualTask');
      _remarkController.text = _draftText(draft, 'remark');
      _categoryValue = _draftText(
        draft,
        'categoryValue',
        fallback: _categoryValue,
      );
      _functionValue = _draftText(
        draft,
        'functionValue',
        fallback: _functionValue,
      );
      _costMode = _draftText(draft, 'costMode', fallback: _costMode);
      _defaultPaymentMode = _draftText(
        draft,
        'defaultPaymentMode',
        fallback: _defaultPaymentMode,
      );
      _declaredCnss = _draftBool(draft, 'declaredCnss') ?? _declaredCnss;
      _active = _draftBool(draft, 'active') ?? _active;
      _startDate = _draftDate(draft, 'startDate');
      _cnssAffiliationDate = _draftDate(draft, 'cnssAffiliationDate');
      _photoUrl = _draftNullableText(draft, 'photoUrl');
    });
    _restoringDraft = false;

    if (!mounted) return;
    _showMessage('Brouillon de main-d’œuvre restauré.');
  }

  void _scheduleDraftSave() {
    if (_isEdit || _restoringDraft || !_draftPersistenceEnabled) return;
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveDraftNow());
    });
  }

  Future<void> _saveDraftNow() async {
    if (_isEdit || _restoringDraft || !_draftPersistenceEnabled) return;
    if (!_hasDraftContent) {
      await _draftStorage.clear(_draftKey);
      return;
    }

    await _draftStorage.save(_draftKey, {
      'type': _type,
      'name': _nameController.text,
      'firstName': _firstNameController.text,
      'phone': _phoneController.text,
      'role': _roleController.text,
      'functionOther': _functionOtherController.text,
      'hourly': _hourlyController.text,
      'salary': _salaryController.text,
      'socialContributions': _socialContributionsController.text,
      'hours': _hoursController.text,
      'cnssNumber': _cnssNumberController.text,
      'defaultTariff': _defaultTariffController.text,
      'usualTask': _usualTaskController.text,
      'remark': _remarkController.text,
      'categoryValue': _categoryValue,
      'functionValue': _functionValue,
      'costMode': _costMode,
      'defaultPaymentMode': _defaultPaymentMode,
      'declaredCnss': _declaredCnss,
      'active': _active,
      'startDate': _startDate?.toIso8601String(),
      'cnssAffiliationDate': _cnssAffiliationDate?.toIso8601String(),
      'photoUrl': _photoUrl,
    });
  }

  bool get _hasDraftContent {
    if (_draftControllers.any(
      (controller) => controller.text.trim().isNotEmpty,
    )) {
      return true;
    }
    final defaultPaymentMode = _paymentModesForWorkforceType(_type).keys.first;
    return _photoUrl != null ||
        _startDate != null ||
        _cnssAffiliationDate != null ||
        _declaredCnss ||
        !_active ||
        _costMode != 'automatique' ||
        _categoryValue != 'ouvriers_non_qualifies_saisonniers' ||
        _functionValue != 'Ouvrier agricole polyvalent' ||
        _defaultPaymentMode != defaultPaymentMode;
  }

  Future<void> _save() async {
    final validation = _validate();
    if (validation != null) {
      _showMessage(validation);
      return;
    }
    final payload = _payload();
    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        await widget.api.update(widget.worker!.cin, payload);
      } else {
        await widget.api.create(payload);
      }
      if (!mounted) return;
      if (!_isEdit) {
        _draftPersistenceEnabled = false;
        await _draftStorage.clear(_draftKey);
        if (!mounted) return;
      }
      Navigator.of(context).pop(true);
    } on MainOeuvreApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Enregistrement impossible');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _validate() {
    if (_nameController.text.trim().isEmpty) {
      return 'Saisissez le nom.';
    }
    if (_isPermanent && _firstNameController.text.trim().isEmpty) {
      return 'Saisissez le prénom du permanent.';
    }
    if (_isPermanent &&
        !_workforceCategoryOptions.containsKey(_categoryValue)) {
      return 'Choisissez la catégorie de main-d’œuvre.';
    }
    if (_isPermanent && _functionValue == 'Autre') {
      if (_functionOtherController.text.trim().isEmpty) {
        return 'Précisez la fonction du permanent.';
      }
    } else if (_isPermanent && _functionValue.trim().isEmpty) {
      return 'Choisissez le role du permanent.';
    }
    if (_isPermanent) {
      final salary = _parseNumber(_salaryController.text) ?? 0;
      final contributions =
          _parseNumber(_socialContributionsController.text) ?? 0;
      if (salary < 0) {
        return 'Le salaire mensuel doit être positif ou nul.';
      }
      if (contributions < 0) {
        return 'Les cotisations sociales doivent être positives ou nulles.';
      }
    }
    if (_isPermanent && _costMode == 'personnalise') {
      final cost = _parseNumber(_hourlyController.text);
      if (cost == null || cost <= 0) {
        return 'Saisissez un coût horaire supérieur à 0.';
      }
    }
    if (_isPermanent && _costMode == 'automatique') {
      if (_active && _calculatedHourlyCost <= 0) {
        return 'Saisissez un salaire ou des cotisations pour calculer un coût horaire.';
      }
    }
    if (!_isPermanent) {
      final tariff = _parseNumber(_defaultTariffController.text);
      if (tariff == null || tariff < 0) {
        return 'Saisissez un tarif habituel positif ou nul.';
      }
    }
    return null;
  }

  Map<String, dynamic> _payload() {
    final function = _functionValue == 'Autre'
        ? _functionOtherController.text.trim()
        : _functionValue;
    final salary = _parseNumber(_salaryController.text) ?? 0;
    final contributions =
        _parseNumber(_socialContributionsController.text) ?? 0;
    final payload = <String, dynamic>{
      'id_exploitation': widget.exploitationId,
      'type_main_oeuvre': _type,
      'categorie_main_oeuvre': _isPermanent ? _categoryValue : null,
      'nom': _nameController.text.trim(),
      'prenom': _blankToNull(_firstNameController.text),
      'telephone': _blankToNull(_phoneController.text),
      'fonction': _isPermanent ? function : _blankToNull(_roleController.text),
      'fonction_autre': _isPermanent && _functionValue == 'Autre'
          ? _blankToNull(_functionOtherController.text)
          : null,
      'poste_ou_role': _isPermanent
          ? function
          : _blankToNull(_roleController.text),
      'poste': _isPermanent ? function : _blankToNull(_roleController.text),
      'date_debut': _apiDate(_startDate),
      'date_entree': _apiDate(_startDate),
      'remarque': _blankToNull(_remarkController.text),
      'photo_url': _photoUrl,
      'actif': _active,
    };
    if (_isPermanent) {
      payload['declare_cnss'] = _declaredCnss;
      payload['numero_cnss'] = _declaredCnss
          ? _blankToNull(_cnssNumberController.text)
          : null;
      payload['date_affiliation_cnss'] = _declaredCnss
          ? _apiDate(_cnssAffiliationDate)
          : null;
      payload['salaire_mensuel'] = salary;
      payload['salaire_mensuel_mad'] = salary;
      payload['cotisations_sociales_mensuelles_mad'] = contributions;
      payload['heures_mensuelles_reference'] = 208;
      payload['mode_calcul_cout_horaire'] = _costMode;
      payload['cout_horaire_direct'] = _costMode == 'personnalise'
          ? _parseNumber(_hourlyController.text)
          : null;
      payload['cout_horaire_personnalise_mad_h'] = _costMode == 'personnalise'
          ? _parseNumber(_hourlyController.text)
          : null;
    } else {
      payload['mode_remuneration_defaut'] = _defaultPaymentMode;
      payload['tarif_defaut'] = _parseNumber(_defaultTariffController.text);
      payload['tache_habituelle'] = _blankToNull(_usualTaskController.text);
    }
    return payload;
  }

  Future<void> _pickWorkforceDate({
    required DateTime? initialDate,
    required ValueChanged<DateTime?> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime(2035),
      helpText: 'Choisir une date',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null) return;
    onPicked(picked);
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  static String _draftText(
    Map<String, dynamic> draft,
    String key, {
    String fallback = '',
  }) {
    final value = draft[key];
    if (value == null) return fallback;
    return '$value';
  }

  static String? _draftNullableText(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return null;
    final text = '$value';
    return text.isEmpty ? null : text;
  }

  static bool? _draftBool(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value is bool) return value;
    if (value == null) return null;
    return '$value' == 'true';
  }

  static DateTime? _draftDate(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return null;
    return DateTime.tryParse('$value');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 18, 22, bottomInset + 18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BottomSheetHandle(),
              Text(
                _isEdit
                    ? 'Modifier la main-d’œuvre'
                    : 'Ajouter une main-d’œuvre',
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 14),
              const _WorkforceSectionTitle('Photo (optionnelle)'),
              _PhotoPickerField(
                photoUrl: _photoUrl,
                onPicked: (dataUrl) =>
                    _setDraftedState(() => _photoUrl = dataUrl),
                onRemoved: () => _setDraftedState(() => _photoUrl = null),
                showSnackBar: (message) => _showMessage(message),
              ),
              const SizedBox(height: 18),
              const _WorkforceSectionTitle('Informations générales'),
              _WorkforceTextField(controller: _nameController, label: 'Nom'),
              const SizedBox(height: 12),
              _WorkforceTextField(
                controller: _firstNameController,
                label: 'Prénom',
              ),
              const SizedBox(height: 12),
              _WorkforceTextField(
                controller: _phoneController,
                label: 'Téléphone facultatif',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _WorkforceDropdown(
                label: 'Categorie / statut',
                value: _categoryValue,
                values: _workforceCategoryOptions,
                onChanged: (value) => _setDraftedState(() {
                  _categoryValue = value ?? _categoryValue;
                  final roleOptions = _roleOptionsForCategory(_categoryValue);
                  _functionValue = roleOptions.keys.first;
                  _functionOtherController.clear();
                  _roleController.text = _functionValue;
                }),
              ),
              const SizedBox(height: 12),
              _WorkforceDropdown(
                label: 'Role',
                value: _functionValue,
                values: _roleOptionsForCategory(_categoryValue),
                onChanged: (value) => _setDraftedState(() {
                  _functionValue = value ?? _functionValue;
                  _roleController.text = _functionValue == 'Autre'
                      ? _functionOtherController.text
                      : _functionValue;
                }),
              ),
              if (_functionValue == 'Autre') ...[
                const SizedBox(height: 12),
                _WorkforceTextField(
                  controller: _functionOtherController,
                  label: 'Libellé libre de la fonction',
                ),
              ],
              const SizedBox(height: 12),
              _WorkforceDateField(
                label: 'Date de début facultative',
                value: _startDate,
                onTap: () => _pickWorkforceDate(
                  initialDate: _startDate,
                  onPicked: (date) => _setDraftedState(() => _startDate = date),
                ),
              ),
              if (_isPermanent) ...[
                const SizedBox(height: 18),
                const _WorkforceSectionTitle('Protection sociale'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _declaredCnss,
                  activeThumbColor: AppColors.primary,
                  title: const Text(
                    'Déclaré à la CNSS ?',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onChanged: (value) =>
                      _setDraftedState(() => _declaredCnss = value),
                ),
                if (_declaredCnss) ...[
                  const SizedBox(height: 8),
                  _WorkforceTextField(
                    controller: _cnssNumberController,
                    label: 'Numéro CNSS facultatif',
                  ),
                  const SizedBox(height: 12),
                  _WorkforceDateField(
                    label: "Date d'affiliation facultative",
                    value: _cnssAffiliationDate,
                    onTap: () => _pickWorkforceDate(
                      initialDate: _cnssAffiliationDate,
                      onPicked: (date) =>
                          _setDraftedState(() => _cnssAffiliationDate = date),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const _WorkforceSectionTitle('Rémunération et coût horaire'),
                _WorkforceTextField(
                  controller: _salaryController,
                  label: 'Salaire mensuel versé (MAD)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 12),
                _WorkforceTextField(
                  controller: _socialContributionsController,
                  label: 'Cotisations sociales mensuelles (MAD)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Indiquez le montant mensuel des cotisations sociales patronales ou charges sociales liées à ce salarié, si vous souhaitez les intégrer au coût horaire.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 12),
                _CostModeSelector(
                  value: _costMode,
                  onChanged: (value) =>
                      _setDraftedState(() => _costMode = value),
                ),
                const SizedBox(height: 12),
                if (_costMode == 'personnalise')
                  _WorkforceTextField(
                    controller: _hourlyController,
                    label: 'Coût horaire personnalisé (MAD/h)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                const SizedBox(height: 10),
                _HourlyCostPreview(
                  salary: _salaryValue,
                  contributions: _socialContributionsValue,
                  calculatedHourly: _calculatedHourlyCost,
                  retainedHourly: _retainedHourlyCost,
                  customMode: _costMode == 'personnalise',
                ),
              ] else ...[
                const SizedBox(height: 12),
                _WorkforceDropdown(
                  label: 'Mode de rémunération habituel',
                  value: _defaultPaymentMode,
                  values: _paymentModesForWorkforceType(_type),
                  onChanged: (value) => _setDraftedState(
                    () => _defaultPaymentMode = value ?? _defaultPaymentMode,
                  ),
                ),
                const SizedBox(height: 12),
                _WorkforceTextField(
                  controller: _defaultTariffController,
                  label: 'Tarif habituel',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 12),
                _WorkforceTextField(
                  controller: _usualTaskController,
                  label: 'Tâche habituelle facultative',
                ),
              ],
              const SizedBox(height: 12),
              _WorkforceTextField(
                controller: _remarkController,
                label: 'Remarque facultative',
                minLines: 2,
                maxLines: 3,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _active,
                activeThumbColor: AppColors.primary,
                title: const Text(
                  'Actif',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                onChanged: (value) => _setDraftedState(() => _active = value),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(_isSaving ? 'Enregistrement...' : 'Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkforceList extends StatelessWidget {
  const _WorkforceList({
    required this.user,
    required this.workers,
    required this.emptyMessage,
    required this.onRefresh,
    required this.onEdit,
    required this.onToggleActive,
    this.emptyIcon = Icons.groups_2_outlined,
  });

  final AppUser user;
  final List<WorkforcePerson> workers;
  final String emptyMessage;
  final IconData emptyIcon;
  final Future<void> Function() onRefresh;
  final ValueChanged<WorkforcePerson> onEdit;
  final ValueChanged<WorkforcePerson> onToggleActive;

  @override
  Widget build(BuildContext context) {
    if (workers.isEmpty) {
      return EmptyState(icon: emptyIcon, title: emptyMessage);
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        itemCount: workers.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final worker = workers[index];
          return _WorkforceCard(
            worker: worker,
            onEdit: () => onEdit(worker),
            onToggleActive: () => onToggleActive(worker),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => WorkerDetailScreen(user: user, worker: worker),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WorkforceCard extends StatelessWidget {
  const _WorkforceCard({
    required this.worker,
    required this.onEdit,
    required this.onToggleActive,
    required this.onTap,
  });

  final WorkforcePerson worker;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hourly = worker.hourlyCost == null
        ? 'Non renseigné'
        : '${_formatNumber(worker.hourlyCost!)} MAD/h';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _WorkforceAvatar(
                  photoUrl: worker.photoUrl,
                  icon: worker.type == 'prestataire'
                      ? Icons.handshake_outlined
                      : Icons.groups_2_outlined,
                  radius: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        worker.role ?? worker.categoryLabel,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                _StatusPill(active: worker.active),
              ],
            ),
            const SizedBox(height: 10),
            _MiniLine(label: 'Categorie', value: worker.categoryLabel),
            _MiniLine(
              label: worker.type == 'permanent' ? 'Coût' : 'Tarif',
              value: worker.type == 'permanent' ? hourly : worker.paymentLabel,
            ),
            if (worker.type == 'permanent')
              _MiniLine(
                label: 'CNSS',
                value: worker.declaredCnss == true ? 'Déclaré' : 'Non déclaré',
              ),
            if (worker.type == 'permanent' &&
                worker.monthlySocialContributions != null)
              _MiniLine(
                label: 'Charges',
                value:
                    '${_formatNumber(worker.monthlySocialContributions!)} MAD/mois',
              ),
            if (worker.type != 'permanent' && worker.usualTask != null)
              _MiniLine(label: 'Tâche', value: worker.usualTask!),
            if (worker.phone != null)
              _MiniLine(label: 'Téléphone', value: worker.phone!),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Modifier'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.primary,
                      side: BorderSide(
                        color: scheme.outline.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onToggleActive,
                    icon: Icon(
                      worker.active
                          ? Icons.pause_circle_outline
                          : Icons.check_circle_outline,
                      size: 17,
                    ),
                    label: Text(worker.active ? 'Désactiver' : 'Réactiver'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: worker.active
                          ? scheme.error
                          : scheme.primary,
                      side: BorderSide(
                        color: scheme.outline.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MainOeuvreError extends StatelessWidget {
  const _MainOeuvreError({required this.message, required this.onRetry});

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
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFC0392B),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}

class _PhotoPickerField extends StatefulWidget {
  const _PhotoPickerField({
    required this.photoUrl,
    required this.onPicked,
    required this.onRemoved,
    required this.showSnackBar,
  });

  final String? photoUrl;
  final ValueChanged<String> onPicked;
  final VoidCallback onRemoved;
  final void Function(String) showSnackBar;

  @override
  State<_PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends State<_PhotoPickerField> {
  final _picker = PhotoPicker();
  bool _loading = false;

  Future<void> _pick() async {
    if (_loading) return;
    try {
      setState(() => _loading = true);
      final picked = await _picker.pick();
      if (picked == null) return;
      if (!mounted) return;
      widget.onPicked(picked.dataUrl);
      widget.showSnackBar('Photo ajoutee (${picked.sizeKb} Ko)');
    } on PhotoPickerException catch (e) {
      if (!mounted) return;
      widget.showSnackBar(e.message);
    } catch (_) {
      widget.showSnackBar('Échec de la sélection de la photo');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = widget.photoUrl != null && widget.photoUrl!.isNotEmpty;
    return Row(
      children: [
        _WorkforceAvatar(
          photoUrl: widget.photoUrl,
          icon: Icons.person_outline,
          radius: 42,
          elevated: hasPhoto,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FilledButton.icon(
                onPressed: _loading ? null : _pick,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(
                  hasPhoto ? 'Changer la photo' : 'Ajouter une photo',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(38),
                ),
              ),
              if (hasPhoto)
                TextButton.icon(
                  onPressed: _loading ? null : widget.onRemoved,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Retirer'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFD64545),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkforceAvatar extends StatelessWidget {
  const _WorkforceAvatar({
    required this.photoUrl,
    required this.icon,
    required this.radius,
    this.elevated = false,
  });

  final String? photoUrl;
  final IconData icon;
  final double radius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primary.withValues(alpha: 0.12),
        foregroundColor: scheme.primary,
        foregroundImage: hasPhoto ? _imageProviderFromUrl(photoUrl!) : null,
        onForegroundImageError: hasPhoto ? (_, _) {} : null,
        child: Icon(icon, size: radius * 0.78),
      ),
    );
  }
}

ImageProvider _imageProviderFromUrl(String url) {
  if (url.startsWith('data:')) {
    final commaIdx = url.indexOf(',');
    if (commaIdx > 0) {
      try {
        return MemoryImage(base64Decode(url.substring(commaIdx + 1)));
      } catch (_) {}
    }
  }
  return NetworkImage(url);
}

class _WorkforceSectionTitle extends StatelessWidget {
  const _WorkforceSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _WorkforceDateField extends StatelessWidget {
  const _WorkforceDateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: _workforceDecoration(label),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value == null ? 'Non renseignée' : _formatDate(value!),
                style: TextStyle(
                  color: value == null
                      ? AppColors.muted
                      : AppColors.primaryDark,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(
              Icons.calendar_today_outlined,
              color: AppColors.primary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _CostModeSelector extends StatelessWidget {
  const _CostModeSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'automatique', label: Text('Calcul auto')),
        ButtonSegment(value: 'personnalise', label: Text('Personnalisé')),
      ],
      selected: {value},
      onSelectionChanged: (selection) => onChanged(selection.first),
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primaryDark
              : AppColors.muted,
        ),
      ),
    );
  }
}

class _HourlyCostPreview extends StatelessWidget {
  const _HourlyCostPreview({
    required this.salary,
    required this.contributions,
    required this.calculatedHourly,
    required this.retainedHourly,
    required this.customMode,
  });

  final double salary;
  final double contributions;
  final double calculatedHourly;
  final double? retainedHourly;
  final bool customMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF6FBF8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MiniLine(
            label: 'Salaire',
            value: '${_formatNumber(salary)} MAD/mois',
          ),
          _MiniLine(
            label: 'Cotisations',
            value: '${_formatNumber(contributions)} MAD/mois',
          ),
          _MiniLine(
            label: 'Total mensuel',
            value: '${_formatNumber(salary + contributions)} MAD',
          ),
          _MiniLine(
            label: 'Calculé',
            value: '${_formatNumber(calculatedHourly)} MAD/h',
          ),
          _MiniLine(
            label: customMode ? 'Retenu manuel' : 'Retenu',
            value: retainedHourly == null
                ? '-- MAD/h'
                : '${_formatNumber(retainedHourly!)} MAD/h',
          ),
        ],
      ),
    );
  }
}

class _WorkforceDropdown extends StatelessWidget {
  const _WorkforceDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final Map<String, String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final orderedEntries = mapEntriesWithOtherChoicesLast(values);
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: _workforceDecoration(label),
      items: [
        for (final entry in orderedEntries)
          DropdownMenuItem(
            value: entry.key,
            child: Text(
              entry.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selectedItemBuilder: (context) => [
        for (final entry in orderedEntries)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              entry.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _WorkforceTextField extends StatelessWidget {
  const _WorkforceTextField({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.minLines = 1,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return AgriTextField(
      controller: controller,
      label: label,
      keyboardType: keyboardType,
      minLines: minLines,
      maxLines: maxLines,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? scheme.primary.withValues(alpha: 0.15)
            : scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? 'Actif' : 'Inactif',
        style: TextStyle(
          color: active ? scheme.primary : scheme.error,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MiniLine extends StatelessWidget {
  const _MiniLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: scheme.onSurface,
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

InputDecoration _workforceDecoration(String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(
      color: AppColors.primaryDark,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    ),
    filled: true,
    fillColor: const Color(0xFFF1F2F3),
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.fieldBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.fieldBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
    ),
  );
}

double? _parseNumber(String value) {
  final normalized = value.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}

String _formatNumber(double value) {
  if (value.truncateToDouble() == value) return value.toStringAsFixed(0);
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
}

String _formatDate(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}

String? _apiDate(DateTime? value) {
  if (value == null) return null;
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

DateTime? _parseDateString(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  return DateTime.tryParse(value);
}

const _workforceCategoryOptions = {
  'ingenieurs_cadres': 'Ingenieurs / Cadres',
  'techniciens': 'Techniciens',
  'ouvriers_qualifies': 'Ouvriers qualifies',
  'ouvriers_non_qualifies_saisonniers': 'Ouvriers non qualifies / saisonniers',
  'autre': 'Autre',
};

const _rolesByCategory = <String, List<String>>{
  'ingenieurs_cadres': [
    'Ingenieur agronome (production vegetale)',
    'Ingenieur agroeconomiste',
    "Directeur d'exploitation agricole",
    'Responsable technique de production',
    'Responsable de cultures (chef de culture)',
    'Responsable irrigation',
    'Responsable fertilisation et nutrition des plantes',
    'Responsable protection des cultures (phytosanitaire)',
    'Responsable qualite et certification agricole',
    'Responsable planification et suivi des campagnes agricoles',
    'Responsable logistique agricole',
    'Responsable maintenance et parc materiel',
    'Responsable serre / production sous abri',
    'Responsable recherche et innovation agricole',
    'Autre',
  ],
  'techniciens': [
    'Technicien de production vegetale',
    'Technicien agronomique terrain',
    'Technicien irrigation et fertigation',
    'Technicien analyse des sols',
    'Technicien fertilisation',
    'Technicien phytosanitaire (traitements)',
    'Technicien lutte integree (IPM)',
    'Technicien semences et pepinieres',
    'Technicien arboriculture',
    'Technicien maraichage',
    'Technicien grandes cultures',
    'Technicien cultures sous serre',
    'Technicien mecanisation agricole',
    'Technicien maintenance des équipements agricoles',
    'Technicien GPS / agriculture de precision',
    'Technicien météorologie agricole',
    'Technicien post-recolte et stockage',
    'Technicien qualité et traçabilité',
    'Technicien conditionnement',
    'Technicien planification agricole',
    'Autre',
  ],
  'ouvriers_qualifies': [
    'Tractoriste',
    'Conducteur de moissonneuse',
    "Conducteur d'atomiseur / pulverisateur",
    'Ouvrier labour et travail du sol',
    'Ouvrier preparation des parcelles',
    'Ouvrier semis',
    'Ouvrier plantation',
    'Ouvrier irrigation (goutte-a-goutte, pivot, manuel)',
    'Ouvrier fertilisation',
    'Ouvrier desherbage manuel',
    'Ouvrier desherbage mecanique',
    'Ouvrier taille (arboriculture)',
    'Ouvrier greffage',
    'Ouvrier recolte mecanisee',
    'Ouvrier recolte manuelle specialisee',
    'Ouvrier traitement phytosanitaire',
    'Ouvrier serre agricole',
    'Ouvrier conditionnement primaire',
    'Ouvrier stockage et manutention',
    'Ouvrier entretien des cultures',
    'Autre',
  ],
  'ouvriers_non_qualifies_saisonniers': [
    'Ouvrier agricole polyvalent',
    'Ouvrier saisonnier plantation',
    'Ouvrier saisonnier recolte',
    'Manoeuvre agricole',
    'Ouvrier arrosage manuel',
    'Ouvrier desherbage simple',
    'Ouvrier nettoyage des parcelles',
    'Ouvrier collecte des produits',
    'Ouvrier transport interne',
    'Ouvrier aide agricole (support general)',
    'Autre',
  ],
  'autre': ['Autre'],
};

Map<String, String> _roleOptionsForCategory(String category) {
  final roles =
      _rolesByCategory[category] ??
      _rolesByCategory['ouvriers_non_qualifies_saisonniers']!;
  return {for (final role in roles) role: role};
}

String? _inferCategoryFromRole(String? role) {
  final value = role?.trim();
  if (value == null || value.isEmpty) return null;
  for (final entry in _rolesByCategory.entries) {
    if (entry.value.contains(value)) return entry.key;
  }
  return null;
}

Map<String, String> _paymentModesForWorkforceType(String type) {
  switch (type) {
    case 'occasionnel_individuel':
      return const {
        'horaire': 'Horaire',
        'journalier': 'Journalier',
        'forfaitaire': 'Forfaitaire',
      };
    case 'equipe_saisonniere':
      return const {
        'personne_heure': 'Par personne / heure',
        'personne_jour': 'Par personne / jour',
        'forfait_global': 'Forfait global',
      };
    case 'prestataire':
      return const {
        'forfait_global': 'Forfait global',
        'hectare': 'Par hectare',
        'journee': 'Par journee',
        'tonne': 'Par tonne récoltee',
      };
  }
  return const {'horaire': 'Horaire'};
}

String? _blankToNull(String value) {
  final text = value.trim();
  return text.isEmpty ? null : text;
}
