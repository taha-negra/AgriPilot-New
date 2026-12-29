import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/app_user.dart';
import '../models/crop_catalog.dart';
import '../models/farm_parcel.dart';
import '../navigation/main_navigation_screen.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/auth_layout.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/parcel_setup/outline_draft.dart';
import '../widgets/parcel_setup/outline_panel.dart';
import '../widgets/parcel_setup/parcel_form.dart';
import '../widgets/parcel_setup/setup_layout.dart';
import '../widgets/parcel_setup/setup_map.dart';
import 'setup_done_screen.dart';
import '../widgets/agri_fade.dart';

enum _Step { list, trace, details }

/// Tracer une parcelle, dire ce qui y pousse, puis passer à la suivante.
///
/// Sert de dernière étape à l'inscription ([isSignUp]) et à l'ajout d'une
/// parcelle depuis l'application. Chaque parcelle est enregistrée dès qu'elle
/// est remplie : une inscription interrompue reprend où elle s'est arrêtée.
class AddParcelsScreen extends StatefulWidget {
  const AddParcelsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.isSignUp = false,
    this.parcelleApi,
    this.exploitationApi,
    this.locate,
    this.tileLayers,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool isSignUp;

  final ParcelleApi? parcelleApi;
  final ExploitationApi? exploitationApi;
  final Locate? locate;
  final List<Widget>? tileLayers;

  @override
  State<AddParcelsScreen> createState() => _AddParcelsScreenState();
}

class _AddParcelsScreenState extends State<AddParcelsScreen> {
  late final _api = widget.parcelleApi ?? ParcelleApi();
  late final _exploitationApi = widget.exploitationApi ?? ExploitationApi();
  final _mapKey = GlobalKey();
  final _controller = MapController();
  final _draft = OutlineDraft();

  List<FarmParcel>? _parcels;
  bool _loadFailed = false;

  _Step _step = _Step.list;

  /// Parcelle déjà enregistrée dont on corrige le contour ou les réponses.
  FarmParcel? _edited;
  ParcelFormController? _form;

  /// Parcelles ajoutées pendant cette visite : les seules à pouvoir être
  /// supprimées d'ici, elles ne portent encore aucune opération.
  final _added = <int>{};

  bool _isSaving = false;
  String? _failure;

  List<FarmParcel> get _saved => _parcels ?? const [];
  List<FarmParcel> get _others => [
    for (final parcel in _saved)
      if (parcel.id != _edited?.id) parcel,
  ];
  FarmParcel? get _incomplete =>
      _saved.where((parcel) => !parcel.details.isComplete).firstOrNull;

  LatLng? get _farm {
    final CreatedExploitation(:latitude, :longitude) = widget.exploitation;
    return latitude == null || longitude == null
        ? null
        : LatLng(latitude, longitude);
  }

  @override
  void initState() {
    super.initState();
    _draft.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    _form?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final rows = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _parcels = [for (final row in rows) ?FarmParcel.fromBackend(row)];
        _step = widget.isSignUp && _saved.isNotEmpty ? _Step.list : _Step.trace;
      });
      _frame(_allPoints);
    } catch (error) {
      debugPrint('Parcelles non chargées : $error');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Iterable<LatLng> get _allPoints => _saved.expand((parcel) => parcel.points);

  /// Cadre la carte une fois la page redessinée à sa nouvelle taille.
  void _frame(Iterable<LatLng> points) {
    final shown = points.toList();
    if (shown.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SetupMap.show(_controller, shown, still: _step != _Step.trace);
    });
  }

  void _openList() {
    _form?.dispose();
    setState(() {
      _form = null;
      _edited = null;
      _failure = null;
      _step = _Step.list;
    });
    _draft.restart();
    _frame(_allPoints);
  }

  void _addParcel() {
    _form?.dispose();
    setState(() {
      _form = null;
      _edited = null;
      _failure = null;
      _step = _Step.trace;
    });
    _draft.restart();
    _frame(_allPoints);
  }

  void _edit(FarmParcel parcel, {bool outline = false}) {
    _form?.dispose();
    _form = null;
    _edited = parcel;
    _failure = null;
    _draft.restart(parcel.points);
    outline ? _openTrace() : _openDetails();
  }

  void _openTrace() {
    setState(() => _step = _Step.trace);
    _frame(_draft.points);
  }

  void _openDetails() {
    _form ??= _newForm();
    setState(() => _step = _Step.details);
    _frame(_draft.points);
  }

  ParcelFormController _newForm() {
    final edited = _edited;
    final names = {for (final parcel in _others) parcel.name};
    final grown = <GrownCrop>{
      for (final parcel in _saved.reversed)
        if (parcel.details case ParcelDetails(:final culture?, :final variety?))
          (crop: culture, variety: variety),
    }.take(4).toList();

    if (edited != null && edited.details.isComplete) {
      return ParcelFormController(
        name: edited.name,
        details: edited.details,
        takenNames: names,
        grownCrops: grown,
      );
    }

    // Deux champs voisins ont souvent le même sol et la même irrigation.
    final model = _saved.reversed
        .where(
          (parcel) =>
              parcel.id != edited?.id &&
              parcel.details.irrigationMethod != null,
        )
        .firstOrNull;
    var number = _saved.length + 1;
    while (names.contains('Parcelle $number')) {
      number += 1;
    }
    final known = edited?.details;
    return ParcelFormController(
      name: edited?.name ?? 'Parcelle $number',
      details: ParcelDetails(
        culture: known?.culture,
        variety: known?.variety,
        soilType: known?.soilType ?? model?.details.soilType,
        irrigationMethod:
            known?.irrigationMethod ?? model?.details.irrigationMethod,
        previousCrop: known?.previousCrop,
        sameCultureTreatment: known?.sameCultureTreatment,
        sameCultureGroupCode: known?.sameCultureGroupCode,
      ),
      takenNames: names,
      grownCrops: grown,
      reusedFrom: known?.irrigationMethod == null ? model?.name : null,
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final answers = _form!.submit();
    if (answers == null) return;
    if (!_draft.isValid) return _openTrace();

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _failure = null;
    });
    final edited = _edited;
    final parcel =
        (edited ??
                FarmParcel(
                  id: 'nouvelle',
                  name: '',
                  points: _draft.points,
                  areaHa: 0,
                  isSaved: false,
                ))
            .copyWith(
              name: answers.name,
              points: _draft.points,
              // Un contour intact garde la surface enregistrée avec lui.
              areaHa: edited != null && !_draft.canUndo
                  ? edited.areaHa
                  : _draft.areaHa,
              details: answers.details,
            );
    try {
      final saved = await _api.saveCompleteParcelle(
        exploitationId: widget.exploitation.id,
        parcel: parcel,
        onCreated: (created) {
          _added.add(created.backendId!);
          _edited = created;
        },
      );
      if (!mounted) return;
      _keep(saved);
      if (widget.isSignUp) {
        _openList();
      } else {
        AgriSnackBar.show(
          context,
          '${saved.name} ajoutée.',
          type: AgriSnackType.success,
        );
        _recordTotals();
        Navigator.of(context).pop(true);
      }
    } on ParcelleApiException catch (error) {
      _fail(error.message);
    } catch (error, stack) {
      debugPrint('Parcelle non enregistrée : $error\n$stack');
      _fail(
        'La parcelle n’a pas pu être enregistrée. Vérifiez votre connexion, '
        'puis réessayez : rien n’est perdu.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _failure = message);
  }

  void _keep(FarmParcel saved) {
    final index = _saved.indexWhere((parcel) => parcel.id == saved.id);
    _parcels = [..._saved];
    index < 0 ? _parcels!.add(saved) : _parcels![index] = saved;
  }

  Future<void> _delete(FarmParcel parcel) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer ${parcel.name} ?',
      message: 'Son contour et ses informations seront effacés.',
      confirmLabel: 'Supprimer',
    );
    if (confirmed != true || !mounted) return;
    try {
      await _api.deleteParcelle(parcel.backendId!);
      if (!mounted) return;
      setState(() => _parcels = [..._saved]..remove(parcel));
      _saved.isEmpty ? _addParcel() : _frame(_allPoints);
    } on ParcelleApiException catch (error) {
      if (mounted) {
        AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
      }
    } catch (_) {
      if (mounted) {
        AgriSnackBar.show(
          context,
          'La parcelle n’a pas pu être supprimée. Vérifiez votre connexion.',
          type: AgriSnackType.error,
        );
      }
    }
  }

  /// Nombre et surface des parcelles, repris par l'assistant. Sans eux, tout
  /// le reste fonctionne : un échec ne bloque donc personne.
  Future<void> _recordTotals() async {
    final farm = widget.exploitation;
    try {
      await _exploitationApi.updateExploitation(
        exploitationId: farm.id,
        exploitantId: widget.user.id,
        parcelCount: _saved.length,
        area: farm.area == null && widget.isSignUp ? _totalArea : null,
      );
    } catch (error) {
      debugPrint('Totaux de l’exploitation non mis à jour : $error');
    }
  }

  double get _totalArea => double.parse(
    _saved
        .fold<double>(0, (total, parcel) => total + parcel.areaHa)
        .toStringAsFixed(2),
  );

  Future<void> _finish() async {
    if (_incomplete case final parcel?) return _edit(parcel);
    if (_isSaving) return;
    setState(() => _isSaving = true);
    await _recordTotals();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      AgriFadeRoute<void>(
        SetupDoneScreen(
          user: widget.user,
          exploitation: widget.exploitation,
          parcels: _saved,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _skip() async {
    if (_hasUnsavedWork && !await _confirmLeaving()) return;
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      AgriFadeRoute<void>(
        MainNavigationScreen(
          user: widget.user,
          exploitation: widget.exploitation,
        ),
      ),
      (route) => false,
    );
  }

  bool get _hasUnsavedWork => switch (_step) {
    _Step.list => false,
    _Step.trace =>
      _edited == null ? !_draft.isEmpty : _draft.canUndo || _formChanged,
    _Step.details => _edited == null || _draft.canUndo || _formChanged,
  };
  bool get _formChanged => _form?.isChanged ?? false;

  /// La liste existe derrière le tracé et les questions.
  bool get _hasList => widget.isSignUp && _saved.isNotEmpty;

  Future<bool> _confirmLeaving() async {
    final leaves = await showConfirmDialog(
      context,
      title: 'Quitter sans enregistrer ?',
      message: _edited == null
          ? 'Le contour que vous venez de tracer sera perdu.'
          : 'Vos changements sur ${_edited!.name} seront perdus.',
      confirmLabel: 'Quitter',
      cancelLabel: 'Continuer',
    );
    return leaves == true;
  }

  Future<void> _goBack() async {
    if (_isSaving) return;
    if (_hasUnsavedWork && !await _confirmLeaving()) return;
    if (!mounted) return;
    if (_step != _Step.list && _hasList) return _openList();
    final navigator = Navigator.of(context);
    // Sans page derrière (reprise après connexion), il n'y a nulle part où
    // revenir.
    if (navigator.canPop()) navigator.pop();
  }

  Future<void> _addDevicePoint() async {
    final found = await locateOrExplain(context, widget.locate);
    if (found == null || !mounted || _draft.isClosed) return;
    _draft.add(found);
    _controller.move(found, 18);
  }

  bool get _isPhone =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) {
    final canGoBack = Navigator.of(context).canPop() || _hasList;
    final content = _parcels == null ? _waiting() : _layout();
    return PopScope(
      canPop:
          !_isSaving && !_hasUnsavedWork && !(_step != _Step.list && _hasList),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: widget.isSignUp
            ? Column(
                children: [
                  SetupHeader(
                    step: 2,
                    onBack: canGoBack ? _goBack : null,
                    onSkip: _isSaving ? null : _skip,
                  ),
                  Expanded(child: SafeArea(top: false, child: content)),
                ],
              )
            : SafeArea(
                child: Column(
                  children: [
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: AgriAppBar(
                        title: 'Ajouter une parcelle',
                        subtitle: widget.exploitation.name,
                        onBack: _goBack,
                      ),
                    ),
                    Expanded(child: content),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _waiting() {
    if (!_loadFailed) return const Center(child: CircularProgressIndicator());
    return AgriPageBody.plain(
      child: Center(
        child: AgriErrorState(
          message: 'Vos parcelles n’ont pas pu être chargées.',
          onRetry: _load,
        ),
      ),
    );
  }

  Widget _layout() {
    final edited = _edited;
    return SetupLayout(
      mapFirst: _step == _Step.trace,
      scrollKey: ValueKey((_step, edited?.id)),
      map: SetupMap(
        key: _mapKey,
        controller: _controller,
        initialCenter: _farm ?? SetupMap.country,
        initialZoom: _farm == null ? SetupMap.countryZoom : SetupMap.fieldZoom,
        parcels: _others,
        draft: _step == _Step.list ? null : _draft,
        isDraftLocked: _step == _Step.details,
        pin: _saved.isEmpty && _draft.isEmpty ? _farm : null,
        onParcelTap: _step == _Step.list ? _edit : null,
        onCloseOutline: _draft.close,
        locate: widget.locate,
        tileLayers: widget.tileLayers,
      ),
      panel: AgriFade(
        key: ValueKey((_step, edited?.id)),
        appears: true,
        child: switch (_step) {
          _Step.list => _ParcelList(
            parcels: _saved,
            added: _added,
            onAdd: _addParcel,
            onEdit: _edit,
            onEditOutline: (parcel) => _edit(parcel, outline: true),
            onDelete: _delete,
          ),
          _Step.trace => OutlinePanel(
            draft: _draft,
            title: edited != null
                ? 'Contour de « ${edited.name} »'
                : _saved.isEmpty
                ? 'Tracez votre première parcelle'
                : 'Tracez la parcelle',
            others: _others,
            onAddDevicePoint: _isPhone ? _addDevicePoint : null,
          ),
          _Step.details => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SetupTitle(
                title: 'Que cultivez-vous ici ?',
                text: '${formatHectares(_draft.areaHa)} mesurés sur la carte.',
              ),
              const SizedBox(height: 22),
              ParcelForm(controller: _form!),
              AuthFormError(_failure),
            ],
          ),
        },
      ),
      footer: switch (_step) {
        _Step.list => AuthSubmitButton(
          label: _incomplete == null
              ? 'Terminer l’inscription'
              : 'Compléter ${_incomplete!.name}',
          isLoading: _isSaving,
          onPressed: _finish,
        ),
        _Step.trace => OutlineAction(
          draft: _draft,
          label: 'Continuer',
          onDone: _openDetails,
        ),
        _Step.details => Row(
          spacing: 10,
          children: [
            OutlinedButton(
              onPressed: _isSaving ? null : _openTrace,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('Revoir le contour'),
            ),
            Expanded(
              child: AuthSubmitButton(
                label: 'Enregistrer',
                isLoading: _isSaving,
                onPressed: _save,
              ),
            ),
          ],
        ),
      },
    );
  }
}

class _ParcelList extends StatelessWidget {
  const _ParcelList({
    required this.parcels,
    required this.added,
    required this.onAdd,
    required this.onEdit,
    required this.onEditOutline,
    required this.onDelete,
  });

  final List<FarmParcel> parcels;
  final Set<int> added;
  final VoidCallback onAdd;
  final ValueChanged<FarmParcel> onEdit;
  final ValueChanged<FarmParcel> onEditOutline;
  final ValueChanged<FarmParcel> onDelete;

  @override
  Widget build(BuildContext context) {
    final area = parcels.fold<double>(0, (sum, parcel) => sum + parcel.areaHa);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetupTitle(
          title: 'Vos parcelles',
          text:
              '${countLabel(parcels.length, 'parcelle')}, '
              '${formatHectares(area)} au total.',
        ),
        const SizedBox(height: 12),
        for (final parcel in parcels)
          _ParcelRow(
            parcel: parcel,
            onTap: () => onEdit(parcel),
            actions: [
              AgriRowAction('Modifier les informations', () => onEdit(parcel)),
              AgriRowAction('Modifier le contour', () => onEditOutline(parcel)),
              if (added.contains(parcel.backendId))
                AgriRowAction(
                  'Supprimer',
                  () => onDelete(parcel),
                  danger: true,
                ),
            ],
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add, size: 19),
          label: const Text('Tracer une autre parcelle'),
        ),
      ],
    );
  }
}

class _ParcelRow extends StatelessWidget {
  const _ParcelRow({
    required this.parcel,
    required this.onTap,
    required this.actions,
  });

  final FarmParcel parcel;
  final VoidCallback onTap;
  final List<AgriRowAction> actions;

  @override
  Widget build(BuildContext context) {
    final phone = AppSpacing.isPhone(context);
    final ParcelDetails(:culture, :variety, :isComplete) = parcel.details;
    final crop = [
      if (culture != null) CropCatalog.labelOf(culture),
      if (variety != null) CropCatalog.labelOf(variety),
    ].join(' ');
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              ParcelThumbnail(points: parcel.points, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parcel.name,
                      maxLines: phone ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (phone) formatHectares(parcel.areaHa),
                        isComplete ? crop : 'À compléter',
                      ].join(', '),
                      maxLines: phone ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: isComplete
                            ? AppColors.textSecondary
                            : AppColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              if (!phone) ...[
                const SizedBox(width: 8),
                Text(
                  formatHectares(parcel.areaHa),
                  style: AppTextStyles.titleSmall,
                ),
              ],
              AgriRowMenu(actions),
            ],
          ),
        ),
      ),
    );
  }
}
