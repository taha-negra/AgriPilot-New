import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/auth_layout.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/parcel_setup/outline_draft.dart';
import '../widgets/parcel_setup/outline_panel.dart';
import '../widgets/parcel_setup/parcel_form.dart';
import '../widgets/parcel_setup/setup_layout.dart';
import '../widgets/parcel_setup/setup_map.dart';
import 'cost_details_screen.dart';
import 'final_campaign_bilan_screen.dart';
import 'margins_screen.dart';
import 'planning_screen.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/parcel_setup/campaign_closure_sheet.dart';
import '../models/crop_catalog.dart';
import '../utils/french_text.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/parcel_setup/crop_picker.dart';
import '../widgets/parcel_setup/delete_parcel_sheet.dart';
import '../widgets/parcel_setup/new_campaign_sheet.dart';

/// Une parcelle de l'exploitation : ses informations, son contour, sa campagne.
///
/// Renvoie `true` quand quelque chose a été enregistré.
class ParcelDetailsScreen extends StatefulWidget {
  const ParcelDetailsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcel,
    this.neighbours = const [],
    this.nextTask,
    this.api,
    this.locate,
    this.tileLayers,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel parcel;

  /// Les autres parcelles, montrées autour de celle-ci.
  final List<FarmParcel> neighbours;

  /// Prochain travail prévu et sa date, si la page précédente les connaît.
  final String? nextTask;

  final ParcelleApi? api;
  final Locate? locate;
  final List<Widget>? tileLayers;

  @override
  State<ParcelDetailsScreen> createState() => _ParcelDetailsScreenState();
}

class _ParcelDetailsScreenState extends State<ParcelDetailsScreen> {
  late final _api = widget.api ?? ParcelleApi();
  final _mapKey = GlobalKey();
  final _controller = MapController();

  late FarmParcel _parcel = widget.parcel;
  late final _draft = OutlineDraft(widget.parcel.points);
  late ParcelFormController _form = _formOf(_parcel);
  List<ParcelCampaign> _pastCampaigns = const [];

  bool _isTracing = false;
  bool _isSaving = false;
  bool _isBusy = false;

  /// Une campagne a changé : la page précédente doit se recharger.
  bool _hasSavedChange = false;
  late String? _nextTask = widget.nextTask;
  String? _failure;

  bool get _isChanged => _form.isChanged || _draft.canUndo;

  @override
  void initState() {
    super.initState();
    _draft.addListener(_refresh);
    _frame();
    _loadPastCampaigns();
  }

  ParcelFormController _formOf(FarmParcel parcel) => ParcelFormController(
    name: parcel.name,
    details: parcel.details,
    takenNames: [for (final other in widget.neighbours) other.name],
  )..addListener(_refresh);

  Future<void> _loadPastCampaigns() async {
    final parcelId = _parcel.backendId;
    if (parcelId == null) return;
    try {
      final campaigns = await _api.findCampaigns(parcelId);
      if (!mounted) return;
      setState(
        () => _pastCampaigns = [
          for (final campaign in campaigns)
            if (campaign.isClosed && campaign.id != _parcel.parcelleCultureId)
              campaign,
        ],
      );
    } catch (error) {
      // La fiche reste utilisable sans ses anciennes campagnes.
      debugPrint('Anciennes campagnes non chargées : $error');
    }
  }

  /// Reprend la parcelle telle que le serveur la connaît maintenant.
  Future<void> _reloadParcel() async {
    final rows = await _api.findByExploitation(widget.exploitation.id);
    final fresh = rows
        .map(FarmParcel.fromBackend)
        .nonNulls
        .where((parcel) => parcel.backendId == _parcel.backendId)
        .firstOrNull;
    if (!mounted || fresh == null) return;
    final old = _form;
    setState(() {
      _parcel = fresh;
      _form = _formOf(fresh);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    await _loadPastCampaigns();
  }

  @override
  void dispose() {
    _draft.dispose();
    _form.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _frame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    SetupMap.show(_controller, _draft.points, still: !_isTracing);
  });

  void _setTracing(bool value) {
    setState(() => _isTracing = value);
    _draft.select(null);
    _frame();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final answers = _form.submit();
    if (answers == null) return;
    if (!_draft.isValid) return _setTracing(true);
    // Rien à enregistrer : inutile de demander confirmation.
    if (!_isChanged) return Navigator.of(context).pop(_hasSavedChange);
    if (!await _confirmClosedCampaignModification() || !mounted) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _failure = null;
    });
    try {
      await _api.saveCompleteParcelle(
        exploitationId: widget.exploitation.id,
        parcel: _parcel.copyWith(
          name: answers.name,
          details: answers.details,
          points: _draft.points,
          // Un contour intact garde la surface enregistrée avec lui.
          areaHa: _draft.canUndo ? _draft.areaHa : _parcel.areaHa,
        ),
      );
      if (!mounted) return;
      _showMessage('Parcelle enregistrée.', type: AgriSnackType.success);
      Navigator.of(context).pop(true);
    } on ParcelleApiException catch (error) {
      if (mounted) setState(() => _failure = error.message);
    } catch (error, stack) {
      debugPrint('Parcelle non enregistrée : $error\n$stack');
      if (!mounted) return;
      setState(
        () => _failure =
            'La parcelle n’a pas pu être enregistrée. Vérifiez votre '
            'connexion, puis réessayez.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _goBack() async {
    if (_isSaving) return;
    if (_isChanged) {
      final leaves = await showConfirmDialog(
        context,
        title: 'Quitter sans enregistrer ?',
        message: 'Vos changements sur ${_parcel.name} seront perdus.',
        confirmLabel: 'Quitter',
        cancelLabel: 'Continuer',
      );
      if (leaves != true || !mounted) return;
    }
    Navigator.of(context).pop(_hasSavedChange);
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

  Future<bool> _confirmClosedCampaignModification() async {
    if (!_parcel.isCampaignClosed) return true;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Modifier une campagne clôturée ?',
      message:
          'Cette modification peut changer les coûts et la marge de votre bilan final.',
      confirmLabel: 'Modifier',
      destructive: false,
    );
    return confirmed == true;
  }

  Future<void> _openCampaignClosure() async {
    if (_isBusy) return;
    final parcelleCultureId = _parcel.parcelleCultureId;
    if (parcelleCultureId == null) {
      _showMessage('Aucune campagne active trouvée pour cette parcelle.');
      return;
    }

    setState(() => _isBusy = true);
    Map<String, dynamic> diagnostic;
    try {
      diagnostic = await _api.campaignClosureDiagnostic(parcelleCultureId);
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
      return;
    } catch (_) {
      if (!mounted) return;
      _showMessage('Diagnostic de clôture impossible');
      return;
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    if (!mounted) return;
    final comment = await showAgriSheet<String>(
      context,
      isForm: true,
      builder: (_) =>
          CampaignClosureSheet(parcelName: _parcel.name, check: diagnostic),
    );
    if (comment == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final result = await _api.closeCampaign(
        parcelleCultureId: parcelleCultureId,
        closedBy: widget.user.fullName,
        comment: comment,
      );
      if (!mounted) return;
      _markCurrentCampaignClosed(result);
      _showMessage('Campagne clôturée.', type: AgriSnackType.success);
      _openEconomicBilan();
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Clôture de campagne impossible');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Les changements en cours de saisie seraient perdus au rechargement.
  bool _refusesUnsavedChanges() {
    if (!_isChanged) return false;
    _showMessage(
      'Enregistrez d’abord vos changements sur cette parcelle.',
      type: AgriSnackType.warning,
    );
    return true;
  }

  Future<void> _startCampaign() async {
    if (_isBusy || _refusesUnsavedChanges()) return;
    final started = await showAgriSheet<bool>(
      context,
      isForm: true,
      builder: (_) => NewCampaignSheet(
        parcel: _parcel,
        grownCrops: {
          for (final other in widget.neighbours)
            if (other.details case ParcelDetails(
              culture: final crop?,
              variety: final variety?,
            ))
              (crop: crop, variety: variety),
        }.toList(),
        onStart: (grown, start) => _api.startCampaign(
          parcelId: _parcel.backendId!,
          culture: grown.crop,
          variety: grown.variety,
          start: start,
          previousCrop: _parcel.details.culture,
        ),
      ),
    );
    if (started != true) return;
    await _showCampaignChange('Nouvelle campagne commencée.');
  }

  Future<void> _reopenCampaign() async {
    if (_isBusy || _refusesUnsavedChanges()) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Rouvrir cette campagne ?',
      message:
          'Ses coûts et sa marge redeviennent provisoires. Vous pourrez la clôturer à nouveau quand tout sera juste.',
      confirmLabel: 'Rouvrir',
      destructive: false,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await _api.reopenCampaign(parcelleCultureId: _parcel.parcelleCultureId!);
      await _showCampaignChange('Campagne rouverte.');
    } on ParcelleApiException catch (error) {
      if (mounted) {
        _showMessage(withAccents(error.message), type: AgriSnackType.error);
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          'La campagne n’a pas pu être rouverte. Vérifiez votre connexion.',
          type: AgriSnackType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showCampaignChange(String message) async {
    if (!mounted) return;
    setState(() => _hasSavedChange = true);
    try {
      await _reloadParcel();
    } catch (error) {
      // Enregistré, mais la fiche affichée est dépassée : on revient.
      debugPrint('Fiche non rechargée : $error');
      if (mounted) Navigator.of(context).pop(true);
    }
    if (mounted) _showMessage(message, type: AgriSnackType.success);
  }

  Future<void> _delete() async {
    if (_isBusy || _isSaving) return;
    final confirmed = await showAgriSheet<bool>(
      context,
      builder: (_) => DeleteParcelSheet(parcelName: _parcel.name),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await _api.deleteParcelle(_parcel.backendId!);
      if (!mounted) return;
      _showMessage('Parcelle supprimée.', type: AgriSnackType.success);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      _showMessage(
        error is ParcelleApiException
            ? withAccents(error.message)
            : 'La parcelle n’a pas pu être supprimée. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  void _markCurrentCampaignClosed(Map<String, dynamic> response) {
    final raw = response['parcelleCulture'];
    final row = raw is Map ? raw.cast<String, dynamic>() : <String, dynamic>{};
    setState(() {
      _hasSavedChange = true;
      _parcel = _parcel.copyWith(
        campaignStatus: 'CLOTUREE',
        campaignClosureDate: _dateText(row['date_cloture']),
        closureDataStatus: _stringOrNull(row['statut_donnees_cloture']),
      );
    });
  }

  Future<void> _openPage(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _openPlanning() async {
    await _openPage(
      PlanningScreen(
        user: widget.user,
        exploitation: widget.exploitation,
        initialParcelId: _parcel.backendId,
      ),
    );
    if (!mounted) return;
    // Le travail annoncé a pu être fait ou déplacé entre-temps.
    setState(() => _nextTask = null);
  }

  void _openCosts() => _openPage(
    CostDetailsScreen(
      user: widget.user,
      exploitation: widget.exploitation,
      parcel: _parcel,
      availableParcels: [_parcel],
    ),
  );

  void _openMargin() => _openPage(
    MarginsScreen(
      user: widget.user,
      exploitation: widget.exploitation,
      parcel: _parcel,
      availableParcels: [_parcel],
    ),
  );

  void _openPastBilan(ParcelCampaign campaign) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FinalCampaignBilanScreen(
        parcel: _parcel.copyWith(
          parcelleCultureId: campaign.id,
          campaignStatus: 'CLOTUREE',
        ),
      ),
    ),
  );

  void _openEconomicBilan() {
    if (!_parcel.isCampaignClosed) {
      _showMessage(
        'Le bilan économique sera disponible après clôture de la campagne.',
        type: AgriSnackType.warning,
      );
      return;
    }
    if (_parcel.backendId == null) {
      _showMessage(
        'Cette parcelle doit être synchronisée avant le bilan économique.',
        type: AgriSnackType.warning,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FinalCampaignBilanScreen(parcel: _parcel),
      ),
    );
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isChanged && !_isSaving && !_hasSavedChange,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: AgriAppBar(
                  title: _parcel.name,
                  subtitle: '${formatHectares(_draft.areaHa)} sur la carte',
                  onBack: _goBack,
                  actions: [
                    if (_parcel.backendId != null)
                      AgriRowMenu([
                        AgriRowAction(
                          'Supprimer la parcelle',
                          _delete,
                          danger: true,
                        ),
                      ]),
                  ],
                ),
              ),
              Expanded(child: _layout()),
            ],
          ),
        ),
      ),
    );
  }

  /// Ce qu'on vient voir le plus souvent sur une parcelle.
  Widget _followUp() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AgriPanelTitle('Suivi'),
      AgriPanel(
        dividerIndent: AgriMenuRow.textIndent,
        children: [
          AgriMenuRow(
            icon: Icons.event_note_outlined,
            title: 'Travaux',
            subtitle: _nextTask ?? 'Prévus et terminés sur cette parcelle',
            onTap: _openPlanning,
          ),
          AgriMenuRow(
            icon: Icons.receipt_long_outlined,
            title: 'Coûts',
            subtitle: 'Ce que chaque opération a coûté',
            onTap: _openCosts,
          ),
          AgriMenuRow(
            icon: Icons.trending_up_outlined,
            title: 'Marge',
            subtitle: 'Recettes, charges et résultat',
            onTap: _openMargin,
          ),
        ],
      ),
    ],
  );

  Widget _campaignPanel() => _CampaignStatusPanel(
    parcel: _parcel,
    busy: _isBusy,
    onClose: _openCampaignClosure,
    onOpenBilan: _openEconomicBilan,
    onStart: _startCampaign,
    onReopen: _reopenCampaign,
  );

  Widget _layout() {
    return SetupLayout(
      mapFirst: _isTracing,
      // Après la clôture, la fiche repart du haut, où se trouve le bilan.
      scrollKey: ValueKey((_isTracing, _parcel.isCampaignClosed)),
      map: SetupMap(
        key: _mapKey,
        controller: _controller,
        initialCenter: _parcel.center,
        initialZoom: SetupMap.fieldZoom,
        parcels: widget.neighbours,
        draft: _draft,
        isDraftLocked: !_isTracing,
        onCloseOutline: _draft.close,
        locate: widget.locate,
        tileLayers: widget.tileLayers,
      ),
      panel: _isTracing
          ? OutlinePanel(
              draft: _draft,
              title: 'Contour de la parcelle',
              others: widget.neighbours,
              onAddDevicePoint: _isPhone ? _addDevicePoint : null,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Campagne finie : le bilan passe avant la fiche.
                if (_parcel.isCampaignClosed) ...[
                  _campaignPanel(),
                  const SizedBox(height: 28),
                ],
                if (_parcel.backendId != null) ...[
                  _followUp(),
                  const SizedBox(height: 28),
                  const AgriPanelTitle('Informations'),
                ],
                ParcelForm(controller: _form),
                if (_parcel.parcelleCultureId != null &&
                    !_parcel.isCampaignClosed) ...[
                  const SizedBox(height: 28),
                  _campaignPanel(),
                ],
                if (_pastCampaigns.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _PastCampaigns(_pastCampaigns, onOpen: _openPastBilan),
                ],
                AuthFormError(_failure),
              ],
            ),
      footer: _isTracing
          ? OutlineAction(
              draft: _draft,
              label: 'Valider le contour',
              onDone: () => _setTracing(false),
            )
          : Row(
              spacing: 10,
              children: [
                OutlinedButton(
                  onPressed: _isSaving ? null : () => _setTracing(true),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  child: Text(
                    MediaQuery.sizeOf(context).width <
                            MediaQuery.textScalerOf(context).scale(350)
                        ? 'Contour'
                        : 'Modifier le contour',
                  ),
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
    );
  }
}

/// Où en est la campagne, et ce qu'on peut faire ensuite.
class _CampaignStatusPanel extends StatelessWidget {
  const _CampaignStatusPanel({
    required this.parcel,
    required this.busy,
    required this.onClose,
    required this.onOpenBilan,
    required this.onStart,
    required this.onReopen,
  });

  final FarmParcel parcel;
  final bool busy;
  final VoidCallback onClose;
  final VoidCallback onOpenBilan;
  final VoidCallback onStart;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final closed = parcel.isCampaignClosed;
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Campagne', style: AppTextStyles.titleLarge),
                  ),
                  AgriStatusBadge(
                    label: switch (parcel.campaignStatus) {
                      'CLOTUREE' => 'Clôturée',
                      'PLANIFIEE' => 'Planifiée',
                      'A_VERIFIER' => 'À vérifier',
                      _ => 'En cours',
                    },
                    tone: closed
                        ? AgriBadgeTone.success
                        : parcel.campaignStatus == 'A_VERIFIER'
                        ? AgriBadgeTone.warning
                        : AgriBadgeTone.primary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (closed)
                    'Vos coûts et votre marge sont définitifs.'
                  else
                    'Clôturez-la après la dernière récolte et la dernière vente pour obtenir votre bilan final.',
                  if (closed &&
                      parcel.closureDataStatus == 'DONNEES_INCOMPLETES')
                    'Certaines données manquaient au moment de la clôture.',
                ].join(' '),
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: 14),
              if (closed) ...[
                FilledButton(
                  onPressed: onOpenBilan,
                  child: const Text('Voir le bilan de campagne'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: busy ? null : onStart,
                  child: Text(
                    AppSpacing.isPhone(context)
                        ? 'Nouvelle campagne'
                        : 'Commencer une nouvelle campagne',
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: busy ? null : onReopen,
                  child: const Text('Rouvrir cette campagne'),
                ),
              ] else
                OutlinedButton(
                  onPressed: busy ? null : onClose,
                  child: Text(busy ? 'Vérification…' : 'Clôturer la campagne'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Les campagnes finies de la parcelle, chacune avec son bilan.
class _PastCampaigns extends StatelessWidget {
  const _PastCampaigns(this.campaigns, {required this.onOpen});

  final List<ParcelCampaign> campaigns;
  final ValueChanged<ParcelCampaign> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AgriPanelTitle('Campagnes précédentes'),
        AgriPanel(
          children: [
            for (final campaign in campaigns)
              AgriListRow(
                leading: CropSwatch(crop: campaign.culture),
                title: [
                  CropCatalog.labelOf(campaign.culture ?? 'Culture'),
                  if (campaign.variety case final variety?)
                    CropCatalog.labelOf(variety),
                ].join(', '),
                subtitle: _dates(campaign),
                onTap: () => onOpen(campaign),
              ),
          ],
        ),
      ],
    );
  }

  static String _dates(ParcelCampaign campaign) {
    final end = campaign.end ?? campaign.closedOn;
    return switch ((campaign.start, end)) {
      (final start?, final end?) => periodLabel(start, end),
      (null, final end?) => 'Terminée le ${longDate(end)}',
      _ => 'Voir son bilan',
    };
  }
}

String? _stringOrNull(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}

String? _dateText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text.length >= 10 ? text.substring(0, 10) : text;
}
