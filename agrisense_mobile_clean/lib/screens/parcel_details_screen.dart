import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../navigation/main_navigation_screen.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_map_controls.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/satellite_map_layers.dart';

import 'final_campaign_bilan_screen.dart';
import 'onboarding_step_screen.dart';
import 'profile_screen.dart';

enum _SameCultureTreatment {
  sameBloc('bloc_cultural_unique'),
  distinctParcels('parcelles_distinctes');

  const _SameCultureTreatment(this.apiValue);

  final String apiValue;
}

class _SameCultureGroup {
  const _SameCultureGroup({
    required this.key,
    required this.culture,
    required this.parcelNames,
  });

  final String key;
  final String culture;
  final List<String> parcelNames;
}

class _ClosureDialogResult {
  const _ClosureDialogResult({this.comment});

  final String? comment;
}

class ParcelDetailsScreen extends StatefulWidget {
  const ParcelDetailsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcels,
    this.initialIndex = 0,
    this.showCompletionMessage = false,
    this.singleParcelEdit = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final List<FarmParcel> parcels;
  final int initialIndex;
  final bool showCompletionMessage;
  final bool singleParcelEdit;

  @override
  State<ParcelDetailsScreen> createState() => _ParcelDetailsScreenState();
}

class _ParcelDetailsScreenState extends State<ParcelDetailsScreen> {
  static const _otherOption = 'Autre';

  static const _cultureVarieties = <String, List<String>>{
    'Oignon': ['Rouge des doukkala', 'Jaune espagnol', 'Blanc local'],
    'Tomate': ['Roma VF', 'Marmande', 'Saint Pierre'],
    'Pomme de terre': ['Spunta', 'Desiree', 'Kondor'],
    'Ble tendre': ['Amal', 'Arrehane', 'Kanz', 'Massira'],
    'Ble dur': ['Karim', 'Marzak', 'Tomouh', 'Yasmine'],
    'Orge': ['Taffa', 'Amira', 'Massine', 'Local'],
    'Mais': ['Hybride precoce', 'Hybride tardif', 'Local'],
    'Riz': ['Ariete', 'Elio', 'Local'],
    'Sorgho': ['Grain', 'Fourrager', 'Local'],
    'Luzerne': ['Moapa', 'Siriver', 'Local'],
    'Pois chiche': ['Farihane', 'Zahour', 'Local'],
    'Lentille': ['Bakria', 'Hamria', 'Local'],
    'Feve': ['Aguadulce', 'Luz de Otono', 'Local'],
    'Haricot': ['Nain', 'Grimpant', 'Local'],
    'Petit pois': ['Douce Provence', 'Merveille de Kelvedon', 'Local'],
    'Arachide': ['Virginia', 'Spanish', 'Local'],
    'Tournesol': ['Oleique', 'Classique', 'Hybride'],
    'Colza': ['Canola', 'Hybride', 'Local'],
    'Betterave sucriere': ['Monogerm', 'Polygerme', 'Hybride'],
    'Canne à sucre': ['CP', 'Local', 'Industrielle'],
    'Carotte': ['Nantaise', 'Touchon', 'Kuroda'],
    'Navet': ['Blanc globe', 'Violet', 'Local'],
    'Betterave rouge': ['Detroit', 'Crapaudine', 'Local'],
    'Courgette': ['Verte maraichere', 'Ronde de Nice', 'Hybride'],
    'Concombre': ['Marketmore', 'Long vert', 'Hybride'],
    'Melon': ['Ananas', 'Galia', 'Cantaloup'],
    'Pasteque': ['Sugar baby', 'Crimson sweet', 'Charleston gray'],
    'Poivron': ['California wonder', 'Lamuyo', 'Marconi'],
    'Piment': ['Fort', 'Doux', 'Beldi'],
    'Aubergine': ['Black beauty', 'Longue violette', 'Beldi'],
    'Laitue': ['Batavia', 'Romaine', 'Iceberg'],
    'Chou': ['Cabus', 'Rouge', 'Milan'],
    'Chou-fleur': ['Snowball', 'Flora blanca', 'Hybride'],
    'Brocoli': ['Calabrese', 'Marathon', 'Hybride'],
    'Artichaut': ['Violet de Provence', 'Blanc', 'Local'],
    'Fraise': ['Festival', 'Fortuna', 'San Andreas'],
    'Olivier': ['Picholine marocaine', 'Arbequina', 'Dahbia'],
    'Vigne': ['Sultanine', 'Muscat', 'Dattier de Beyrouth'],
    'Oranger': ['Navel', 'Valencia late', 'Salustiana'],
    'Mandarinier': ['Nadorcott', 'Clementine', 'Afourer'],
    'Citronnier': ['Eureka', 'Lisbon', 'Beldi'],
    'Pommier': ['Golden delicious', 'Gala', 'Anna'],
    'Poirier': ['William', 'Coscia', 'Conference'],
    'Pecher': ['Redhaven', 'Springcrest', 'Local'],
    'Abricotier': ['Canino', 'Bulida', 'Local'],
    'Prunier': ['Santa rosa', 'Stanley', 'Local'],
    'Amandier': ['Marcona', 'Ferragnes', 'Fournat de Brezenaud'],
    'Figuier': ['Bakor', 'Kadota', 'Local'],
    'Grenadier': ['Wonderful', 'Sefri', 'Local'],
    'Avocatier': ['Hass', 'Fuerte', 'Bacon'],
    'Dattier': ['Mejhoul', 'Boufeggous', 'Bouskri'],
    'Arganier': ['Local', 'Sélection améliorée'],
    'Cumin': ['Beldi', 'Industriel', 'Local'],
    'Coriandre': ['Beldi', 'Maraichere', 'Local'],
    'Persil': ['Plat', 'Frise', 'Beldi'],
    'Menthe': ['Nanah', 'Poivree', 'Verte'],
    'Basilic': ['Grand vert', 'Citron', 'Pourpre'],
  };

  static const _soilTypes = [
    'Hamri',
    'Tirs',
    'Rmel',
    'Argileux',
    'Limono-argileux',
  ];

  static const _irrigationMethods = [
    'Goutte-à-goutte',
    'Aspersion',
    'Gravitaire',
    'Pivot',
    'Manuelle',
  ];

  static const _previousCropOptions = [
    'Cereales',
    'Legumineuses',
    'Pomme de terre',
    'Tomate / poivron / aubergine',
    'Oignon / ail',
    'Carotte',
    'Betterave',
    'Luzerne',
    'Jachere',
    'Autre',
    'Je ne sais pas',
  ];

  final _api = ParcelleApi();
  final _customCultureController = TextEditingController();
  final _customVarietyController = TextEditingController();

  late final List<FarmParcel> _parcels;
  late AppUser _currentUser;
  late int _currentIndex;
  bool _isSaving = false;
  bool _isClosingCampaign = false;
  bool _sameCultureChoiceConfirmed = false;

  late String _culture;
  late String _variety;
  late String _soilType;
  late String _irrigationMethod;
  late String _previousCrop;

  FarmParcel get _currentParcel => _parcels[_currentIndex];
  List<String> get _cultureOptions => [..._cultureVarieties.keys, _otherOption];
  List<String> get _varietyOptions {
    if (_culture == _otherOption) return [_otherOption];
    return [...?_cultureVarieties[_culture], _otherOption];
  }

  String get _effectiveCulture => _culture == _otherOption
      ? _customCultureController.text.trim()
      : _culture;
  String get _effectiveVariety => _variety == _otherOption
      ? _customVarietyController.text.trim()
      : _variety;

  @override
  void initState() {
    super.initState();
    _parcels = List<FarmParcel>.from(widget.parcels);
    _currentUser = widget.user;
    final lastIndex = _parcels.isEmpty ? 0 : _parcels.length - 1;
    _currentIndex = widget.initialIndex.clamp(0, lastIndex).toInt();
    _loadCurrentDetails();
  }

  @override
  void dispose() {
    _customCultureController.dispose();
    _customVarietyController.dispose();
    super.dispose();
  }

  void _loadCurrentDetails() {
    final details = _currentParcel.details;
    final savedCulture = details.culture?.trim();
    if (savedCulture != null && _cultureVarieties.containsKey(savedCulture)) {
      _culture = savedCulture;
      _customCultureController.clear();
    } else if (savedCulture != null && savedCulture.isNotEmpty) {
      _culture = _otherOption;
      _customCultureController.text = savedCulture;
    } else {
      _culture = _cultureVarieties.keys.first;
      _customCultureController.clear();
    }

    final savedVariety = details.variety?.trim();
    final varieties = _cultureVarieties[_culture] ?? const <String>[];
    if (savedVariety != null && varieties.contains(savedVariety)) {
      _variety = savedVariety;
      _customVarietyController.clear();
    } else if (savedVariety != null && savedVariety.isNotEmpty) {
      _variety = _otherOption;
      _customVarietyController.text = savedVariety;
    } else {
      _variety = varieties.isEmpty ? _otherOption : varieties.first;
      _customVarietyController.clear();
    }

    _soilType = _optionOrDefault(details.soilType, _soilTypes);
    _irrigationMethod = _optionOrDefault(
      details.irrigationMethod,
      _irrigationMethods,
    );
    _previousCrop = _optionOrDefault(
      details.previousCrop,
      _previousCropOptions,
    );
  }

  String _optionOrDefault(String? value, List<String> options) {
    if (value != null && options.contains(value)) return value;
    return options.first;
  }

  bool _storeCurrentDetails() {
    if (_effectiveCulture.isEmpty) {
      _showMessage('Veuillez saisir la culture');
      return false;
    }
    if (_effectiveVariety.isEmpty) {
      _showMessage('Veuillez saisir la variété');
      return false;
    }

    final previousCulture = _currentParcel.details.culture?.trim();
    if (previousCulture != _effectiveCulture) {
      _sameCultureChoiceConfirmed = false;
    }

    _parcels[_currentIndex] = _currentParcel.copyWith(
      details: ParcelDetails(
        culture: _effectiveCulture,
        variety: _effectiveVariety,
        soilType: _soilType,
        irrigationMethod: _irrigationMethod,
        previousCrop: _previousCrop,
        sameCultureTreatment: _currentParcel.details.sameCultureTreatment,
        sameCultureGroupCode: _currentParcel.details.sameCultureGroupCode,
      ),
    );
    return true;
  }

  void _goToParcel(int delta) {
    if (_isSaving || _parcels.length <= 1) return;
    if (!_storeCurrentDetails()) return;
    final nextIndex = (_currentIndex + delta)
        .clamp(0, _parcels.length - 1)
        .toInt();
    if (nextIndex == _currentIndex) return;
    setState(() {
      _currentIndex = nextIndex;
      _loadCurrentDetails();
    });
    _announceCurrentParcel();
  }

  void _announceCurrentParcel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showMessage(
        'Vous renseignez maintenant ${_currentParcel.name} '
        '(${_currentIndex + 1}/${_parcels.length}).',
      );
    });
  }

  int? _firstIncompleteParcelIndex() {
    for (var index = 0; index < _parcels.length; index += 1) {
      if (!_parcels[index].details.isComplete) return index;
    }
    return null;
  }

  Future<bool> _confirmSameCultureHandlingIfNeeded() async {
    final groups = _sameCultureGroups();
    if (groups.isEmpty) {
      _applySameCultureTreatment(groups, null);
      _sameCultureChoiceConfirmed = true;
      return true;
    }
    if (_sameCultureChoiceConfirmed) return true;

    final treatment = await showDialog<_SameCultureTreatment>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Parcelles avec la meme culture'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Certaines parcelles ont la meme culture. Comment souhaitez-vous les traiter dans AgriPilot ?',
                ),
                const SizedBox(height: 12),
                ...groups.map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${group.culture} : ${group.parcelNames.join(', ')}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Un seul bloc cultural garde les parcelles separees sur la carte, mais les marque comme un meme groupe de gestion.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Revoir les parcelles'),
            ),
            TextButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(_SameCultureTreatment.distinctParcels),
              child: const Text('Differentes parcelles'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(_SameCultureTreatment.sameBloc),
              child: const Text('Un seul bloc cultural'),
            ),
          ],
        );
      },
    );

    if (treatment == null) return false;
    _applySameCultureTreatment(groups, treatment);
    _sameCultureChoiceConfirmed = true;
    return true;
  }

  List<_SameCultureGroup> _sameCultureGroups() {
    final parcelsByCulture = <String, List<FarmParcel>>{};
    final cultureLabels = <String, String>{};
    for (final parcel in _parcels) {
      final culture = parcel.details.culture?.trim();
      if (culture == null || culture.isEmpty) continue;
      final key = _normalizeCulture(culture);
      parcelsByCulture.putIfAbsent(key, () => []).add(parcel);
      cultureLabels.putIfAbsent(key, () => culture);
    }

    return parcelsByCulture.entries
        .where((entry) => entry.value.length > 1)
        .map(
          (entry) => _SameCultureGroup(
            key: entry.key,
            culture: cultureLabels[entry.key] ?? entry.key,
            parcelNames: entry.value.map((parcel) => parcel.name).toList(),
          ),
        )
        .toList();
  }

  void _applySameCultureTreatment(
    List<_SameCultureGroup> groups,
    _SameCultureTreatment? treatment,
  ) {
    final groupKeys = groups.map((group) => group.key).toSet();
    final groupLabels = {for (final group in groups) group.key: group.culture};
    for (var index = 0; index < _parcels.length; index += 1) {
      final parcel = _parcels[index];
      final details = parcel.details;
      final culture = details.culture?.trim();
      final key = culture == null || culture.isEmpty
          ? ''
          : _normalizeCulture(culture);
      final isDuplicateCulture = groupKeys.contains(key);
      final groupCode =
          treatment == _SameCultureTreatment.sameBloc && isDuplicateCulture
          ? _sameCultureGroupCode(groupLabels[key] ?? culture ?? key)
          : null;

      _parcels[index] = parcel.copyWith(
        details: ParcelDetails(
          culture: details.culture,
          variety: details.variety,
          soilType: details.soilType,
          irrigationMethod: details.irrigationMethod,
          previousCrop: details.previousCrop,
          sameCultureTreatment: isDuplicateCulture ? treatment?.apiValue : null,
          sameCultureGroupCode: groupCode,
        ),
      );
    }
  }

  String _normalizeCulture(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String _sameCultureGroupCode(String culture) {
    final slug = _normalizeCulture(
      culture,
    ).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    return 'exp-${widget.exploitation.id}-culture-${slug.isEmpty ? 'groupe' : slug}';
  }

  Future<bool> _confirmClosedCampaignModification() async {
    if (!_currentParcel.isCampaignClosed) return true;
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

  Future<void> _openCampaignClosure() async {
    if (_isClosingCampaign) return;
    final parcelleCultureId = _currentParcel.parcelleCultureId;
    if (parcelleCultureId == null) {
      _showMessage('Aucune campagne active trouvee pour cette parcelle.');
      return;
    }

    setState(() => _isClosingCampaign = true);
    Map<String, dynamic> diagnostic;
    try {
      diagnostic = await _api.campaignClosureDiagnostic(parcelleCultureId);
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
      return;
    } catch (_) {
      if (!mounted) return;
      _showMessage('Diagnostic de cloture impossible');
      return;
    } finally {
      if (mounted) setState(() => _isClosingCampaign = false);
    }

    if (!mounted) return;
    final decision = await _showCampaignClosureDialog(diagnostic);
    if (decision == null || !mounted) return;

    setState(() => _isClosingCampaign = true);
    try {
      final result = await _api.closeCampaign(
        parcelleCultureId: parcelleCultureId,
        closedBy: _currentUser.fullName,
        comment: decision.comment,
      );
      if (!mounted) return;
      _markCurrentCampaignClosed(result);
      _showMessage(
        'Campagne cloturee. Les resultats sont maintenant finaux ou partiels selon les donnees.',
        type: AgriSnackType.success,
      );
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Cloture de campagne impossible');
    } finally {
      if (mounted) setState(() => _isClosingCampaign = false);
    }
  }

  Future<_ClosureDialogResult?> _showCampaignClosureDialog(
    Map<String, dynamic> diagnostic,
  ) async {
    final commentController = TextEditingController();
    final counters = diagnostic['compteurs'] is Map
        ? (diagnostic['compteurs'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final margin = diagnostic['margeProvisoireActuelle'] is Map
        ? (diagnostic['margeProvisoireActuelle'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final warnings = diagnostic['avertissements'] is List
        ? (diagnostic['avertissements'] as List)
        : const <dynamic>[];

    final result = await showDialog<_ClosureDialogResult>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cloturer la campagne ?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${diagnostic['libelleCampagne'] ?? _currentParcel.name}',
                style: const TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Apres cloture, les marges et la main-d oeuvre permanente seront considerees comme finales. Les modifications futures afficheront un avertissement.',
              ),
              const SizedBox(height: 14),
              _ClosureMetricLine(
                label: 'Operations planifiees',
                value: '${_int(counters['operationsPlanifiees'])}',
              ),
              _ClosureMetricLine(
                label: 'Operations realisees',
                value: '${_int(counters['operationsRealisees'])}',
              ),
              _ClosureMetricLine(
                label: 'Ventes',
                value: '${_int(counters['ventesEnregistrees'])}',
              ),
              _ClosureMetricLine(
                label: 'Marge actuelle',
                value: '${_money(margin['marge'])} MAD',
              ),
              if (warnings.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Verifications',
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                ...warnings.map((warning) {
                  final map = warning is Map
                      ? warning.cast<String, dynamic>()
                      : <String, dynamic>{};
                  final level = '${map['niveau'] ?? ''}';
                  final isWarning = level == 'AVERTISSEMENT';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isWarning
                              ? Icons.warning_amber_rounded
                              : Icons.info_outline,
                          color: isWarning ? AppColors.warning : AppColors.info,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${map['message'] ?? ''}',
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Commentaire de cloture',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(_ClosureDialogResult(comment: commentController.text.trim())),
            child: const Text('Cloturer quand meme'),
          ),
        ],
      ),
    );
    commentController.dispose();
    return result;
  }

  void _markCurrentCampaignClosed(Map<String, dynamic> response) {
    final raw = response['parcelleCulture'];
    final row = raw is Map ? raw.cast<String, dynamic>() : <String, dynamic>{};
    setState(() {
      _parcels[_currentIndex] = _currentParcel.copyWith(
        campaignStatus: 'CLOTUREE',
        campaignClosureDate: _dateText(row['date_cloture']),
        closureDataStatus: _stringOrNull(row['statut_donnees_cloture']),
        resultsNeedRecalculation: true,
      );
    });
  }

  void _openEconomicBilan() {
    if (!_currentParcel.isCampaignClosed) {
      _showMessage(
        'Le bilan economique sera disponible apres cloture de la campagne.',
        type: AgriSnackType.warning,
      );
      return;
    }
    if (_currentParcel.backendId == null) {
      _showMessage(
        'Cette parcelle doit etre synchronisee avant le bilan economique.',
        type: AgriSnackType.warning,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FinalCampaignBilanScreen(parcel: _currentParcel),
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_storeCurrentDetails()) return;

    if (widget.singleParcelEdit) {
      final canContinue = await _confirmClosedCampaignModification();
      if (!canContinue || !mounted) return;
      setState(() => _isSaving = true);
      try {
        await _api.saveCompleteParcelle(
          exploitationId: widget.exploitation.id,
          parcel: _currentParcel,
        );
        if (!mounted) return;
        _showMessage('Parcelle enregistrée.', type: AgriSnackType.success);
        Navigator.of(context).pop(true);
      } on ParcelleApiException catch (error) {
        if (!mounted) return;
        _showMessage(error.message);
      } catch (_) {
        if (!mounted) return;
        _showMessage('Impossible de sauvegarder les informations');
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
      return;
    }

    final earlierIncompleteIndex = _firstIncompleteParcelIndex();
    if (earlierIncompleteIndex != null &&
        earlierIncompleteIndex < _currentIndex) {
      setState(() {
        _currentIndex = earlierIncompleteIndex;
        _loadCurrentDetails();
      });
      _showMessage(
        'Completez d abord ${_currentParcel.name} avant de continuer.',
        type: AgriSnackType.warning,
      );
      return;
    }

    if (_currentIndex < _parcels.length - 1) {
      setState(() {
        _currentIndex += 1;
        _loadCurrentDetails();
      });
      _announceCurrentParcel();
      return;
    }

    final incompleteIndex = _firstIncompleteParcelIndex();
    if (incompleteIndex != null) {
      setState(() {
        _currentIndex = incompleteIndex;
        _loadCurrentDetails();
      });
      _showMessage(
        'Completez d abord ${_currentParcel.name} avant de terminer l inscription.',
        type: AgriSnackType.warning,
      );
      return;
    }

    final canContinue = await _confirmSameCultureHandlingIfNeeded();
    if (!canContinue || !mounted) return;

    setState(() => _isSaving = true);
    try {
      for (final parcel in _parcels) {
        await _api.saveCompleteParcelle(
          exploitationId: widget.exploitation.id,
          parcel: parcel,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => widget.showCompletionMessage
              ? OnboardingCompletionGuideScreen(
                  user: _currentUser,
                  exploitation: widget.exploitation,
                )
              : MainNavigationScreen(
                  user: _currentUser,
                  exploitation: widget.exploitation,
                ),
        ),
        (route) => false,
      );
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Impossible de sauvegarder les informations');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  Future<void> _renameParcel() async {
    final controller = TextEditingController(text: _currentParcel.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Renommer la parcelle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 150,
          decoration: const InputDecoration(
            labelText: 'Nouveau nom',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Renommer'),
          ),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || !mounted) return;
    if (newName == _currentParcel.name) return;

    final previousParcel = _currentParcel;
    setState(() {
      _parcels[_currentIndex] = previousParcel.copyWith(name: newName);
    });

    final backendId = previousParcel.backendId;
    if (backendId == null) {
      _showMessage(
        'Renommée localement, sera sauvegardée à l\'enregistrement.',
      );
      return;
    }

    try {
      await _api.updateParcelle(
        parcelId: backendId,
        exploitationId: widget.exploitation.id,
        name: newName,
        area: previousParcel.areaHa,
        soilType: previousParcel.details.soilType,
        irrigationMethod: previousParcel.details.irrigationMethod,
      );
      if (!mounted) return;
      _showMessage('Parcelle renommée.');
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      // Revert local change on failure
      setState(() => _parcels[_currentIndex] = previousParcel);
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _parcels[_currentIndex] = previousParcel);
      _showMessage('Impossible de renommer la parcelle');
    }
  }

  Future<void> _openProfile() async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updatedUser == null || !mounted) return;
    setState(() => _currentUser = updatedUser);
  }

  @override
  Widget build(BuildContext context) {
    final varieties = _varietyOptions;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _DetailsTopBar(onProfileTap: _openProfile),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'Détails ${_currentParcel.name}',
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Renommer la parcelle',
                  onPressed: _renameParcel,
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primaryDark,
                    size: 20,
                  ),

                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${_currentIndex + 1}/${_parcels.length} - ${_currentParcel.areaHa.toStringAsFixed(2)} ha',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (_parcels.length > 1) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _ParcelTransitionNotice(
                  parcel: _currentParcel,
                  currentIndex: _currentIndex,
                  totalCount: _parcels.length,
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _ParcelStepControls(
                  canGoPrevious: _currentIndex > 0,
                  canGoNext: _currentIndex < _parcels.length - 1,
                  onPrevious: () => _goToParcel(-1),
                  onNext: () => _goToParcel(1),
                ),
              ),
            ],
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(32, 24, 32, 20),
                children: [
                  _ParcelLocationPreview(
                    key: ValueKey('parcel-preview-${_currentParcel.id}'),
                    parcel: _currentParcel,
                  ),
                  const SizedBox(height: 18),
                  _DetailsSearchSelect(
                    label: 'Culture',
                    value: _culture,
                    items: _cultureOptions,
                    onChanged: (value) {
                      setState(() {
                        _culture = value;
                        _variety = _varietyOptions.first;
                        _customVarietyController.clear();
                      });
                    },
                  ),
                  if (_culture == _otherOption) ...[
                    const SizedBox(height: 10),
                    _DetailsTextField(
                      label: 'Nom de la culture',
                      controller: _customCultureController,
                      hint: 'Ecrire la culture',
                    ),
                  ],
                  const SizedBox(height: 20),
                  _DetailsSearchSelect(
                    label: 'Variété',
                    value: _variety,
                    items: varieties,
                    onChanged: (value) {
                      setState(() => _variety = value);
                    },
                  ),
                  if (_variety == _otherOption) ...[
                    const SizedBox(height: 10),
                    _DetailsTextField(
                      label: 'Nom de la variété',
                      controller: _customVarietyController,
                      hint: 'Écrire la variété',
                    ),
                  ],
                  const SizedBox(height: 20),
                  _DetailsDropdown(
                    label: 'Type de sol',
                    value: _soilType,
                    items: _soilTypes,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _soilType = value);
                    },
                  ),
                  const SizedBox(height: 20),
                  _DetailsDropdown(
                    label: "Méthode d’irrigation",
                    value: _irrigationMethod,
                    items: _irrigationMethods,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _irrigationMethod = value);
                    },
                  ),
                  const SizedBox(height: 20),
                  _DetailsDropdown(
                    label: 'Précédent cultural',
                    value: _previousCrop,
                    items: _previousCropOptions,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _previousCrop = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  const _PreviousCropHelp(),
                  if (widget.singleParcelEdit &&
                      _currentParcel.parcelleCultureId != null) ...[
                    const SizedBox(height: 18),
                    _CampaignStatusPanel(
                      parcel: _currentParcel,
                      busy: _isClosingCampaign,
                      onClose: _openCampaignClosure,
                      onOpenBilan: _openEconomicBilan,
                    ),
                  ],
                  const SizedBox(height: 46),
                  AgriPillButton(
                    label: widget.singleParcelEdit
                        ? 'Enregistrer'
                        : _currentIndex < _parcels.length - 1
                        ? 'Enregistrer et passer a la suivante'
                        : 'Terminer l inscription',
                    icon: widget.singleParcelEdit
                        ? Icons.save_outlined
                        : _currentIndex < _parcels.length - 1
                        ? Icons.arrow_forward
                        : Icons.check_circle_outline,
                    busy: _isSaving,
                    onPressed: _isSaving ? null : _save,
                    height: 52,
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

class _CampaignStatusPanel extends StatelessWidget {
  const _CampaignStatusPanel({
    required this.parcel,
    required this.busy,
    required this.onClose,
    required this.onOpenBilan,
  });

  final FarmParcel parcel;
  final bool busy;
  final VoidCallback onClose;
  final VoidCallback onOpenBilan;

  @override
  Widget build(BuildContext context) {
    final closed = parcel.isCampaignClosed;
    final label = _campaignStatusLabel(parcel.campaignStatus);
    final dataStatus = _campaignDataStatusLabel(parcel.closureDataStatus);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: closed ? AppColors.primaryLight : AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: closed
              ? AppColors.border
              : AppColors.warning.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                closed ? Icons.verified_outlined : Icons.pending_actions,
                color: closed ? AppColors.primaryDark : AppColors.warning,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      closed
                          ? 'Les couts de main-d oeuvre permanente sont consideres comme finaux. $dataStatus'
                          : 'Les couts de main-d oeuvre permanente restent provisoires tant que la campagne n est pas cloturee.',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (parcel.resultsNeedRecalculation) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Resultats a recalculer apres modification ou cloture.',
                        style: TextStyle(
                          color: AppColors.warning,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (!closed) ...[
            const SizedBox(height: 12),
            AgriPillButton.outlined(
              label: 'Cloturer la campagne',
              icon: Icons.lock_outline,
              busy: busy,
              onPressed: busy ? null : onClose,
              height: 44,
            ),
          ] else ...[
            const SizedBox(height: 12),
            AgriPillButton.outlined(
              label: 'Bilan economique',
              icon: Icons.assessment_outlined,
              onPressed: onOpenBilan,
              height: 44,
            ),
          ],
        ],
      ),
    );
  }

  static String _campaignStatusLabel(String? value) {
    switch (value) {
      case 'CLOTUREE':
        return 'Campagne cloturee';
      case 'PLANIFIEE':
        return 'Campagne planifiee';
      case 'A_VERIFIER':
        return 'Campagne a verifier';
      case 'EN_COURS':
      default:
        return 'Campagne en cours';
    }
  }

  static String _campaignDataStatusLabel(String? value) {
    if (value == 'DONNEES_INCOMPLETES') {
      return 'Certaines donnees reelles sont manquantes.';
    }
    if (value == 'COMPLET') return 'Donnees completes.';
    return '';
  }
}

class _ClosureMetricLine extends StatelessWidget {
  const _ClosureMetricLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

int _int(dynamic value) {
  final parsed = int.tryParse('${value ?? ''}');
  return parsed ?? 0;
}

String _money(dynamic value) {
  final parsed = double.tryParse('${value ?? ''}') ?? 0;
  return parsed.toStringAsFixed(2);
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

class _ParcelTransitionNotice extends StatelessWidget {
  const _ParcelTransitionNotice({
    required this.parcel,
    required this.currentIndex,
    required this.totalCount,
  });

  final FarmParcel parcel;
  final int currentIndex;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final progress = totalCount <= 0 ? 0.0 : (currentIndex + 1) / totalCount;
    final isLast = currentIndex == totalCount - 1;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey('parcel-step-${parcel.id}'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        decoration: BoxDecoration(
          color: const Color(0xFFF2FAF6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD7ECE2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.landscape_outlined,
                    color: AppColors.primaryDark,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Parcelle ${currentIndex + 1} sur $totalCount',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        parcel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  isLast ? 'Derniere' : 'Suivante apres validation',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: Colors.white,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParcelStepControls extends StatelessWidget {
  const _ParcelStepControls({
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
  });

  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFFF2FAF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD7ECE2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: canGoPrevious ? onPrevious : null,
              icon: const Icon(Icons.chevron_left),
              label: const Text('Precedente'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                disabledForegroundColor: AppColors.muted.withValues(
                  alpha: 0.45,
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          Container(width: 1, height: 24, color: const Color(0xFFD7ECE2)),
          Expanded(
            child: TextButton.icon(
              onPressed: canGoNext ? onNext : null,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Suivante'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                disabledForegroundColor: AppColors.muted.withValues(
                  alpha: 0.45,
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParcelLocationPreview extends StatelessWidget {
  const _ParcelLocationPreview({super.key, required this.parcel});

  final FarmParcel parcel;

  CameraFit? get _fit {
    if (parcel.points.length < 3) return null;
    return CameraFit.coordinates(
      coordinates: parcel.points,
      padding: const EdgeInsets.all(28),
      maxZoom: 18,
      minZoom: agriMapMinZoom,
      forceIntegerZoomLevel: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final center = parcel.points.isEmpty
        ? const LatLng(33.895, -5.5547)
        : parcel.center;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Emplacement de cette parcelle',
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 148,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 17,
                initialCameraFit: _fit,
                minZoom: agriMapMinZoom,
                maxZoom: agriMapMaxZoom,
                interactionOptions: agriMapInteractionOptions,
              ),
              children: [
                ...satelliteMapLayers(),
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: parcel.points,
                      color: AppColors.primary.withValues(alpha: 0.28),
                      borderColor: Colors.white,
                      borderStrokeWidth: 3,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 36,
                      height: 36,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_on,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailsTopBar extends StatelessWidget {
  const _DetailsTopBar({required this.onProfileTap});

  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      child: SizedBox(
        height: 35,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: Navigator.of(context).maybePop,
                icon: const Icon(
                  Icons.arrow_back,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Profil',
                onPressed: onProfileTap,
                icon: const Icon(
                  Icons.account_circle_outlined,
                  color: AppColors.primaryDark,
                  size: 25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsSearchSelect extends StatelessWidget {
  const _DetailsSearchSelect({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  Future<void> _openSelector(BuildContext context) async {
    final controller = TextEditingController();
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = controller.text.trim().toLowerCase();
            final filtered = query.isEmpty
                ? items
                : items
                      .where((item) => item.toLowerCase().contains(query))
                      .toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  18 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: SizedBox(
                  height: 430,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        autofocus: true,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Rechercher',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: const Color(0xFFF4F6F5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text(
                                  'Aucun resultat',
                                  style: TextStyle(
                                    color: AppColors.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (context, index) =>
                                    const Divider(
                                      height: 1,
                                      color: Color(0xFFE7ECEA),
                                    ),
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  final selected = item == value;
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      item,
                                      style: TextStyle(
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.primaryDark,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    trailing: selected
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: AppColors.primary,
                                          )
                                        : null,
                                    onTap: () =>
                                        Navigator.of(context).pop(item),
                                  );
                                },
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
    controller.dispose();

    if (selected == null) return;
    onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: const Color(0xFFEDEFF0),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () => _openSelector(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.primary, width: 1.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.search, color: AppColors.primary, size: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailsDropdown extends StatelessWidget {
  const _DetailsDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final orderedItems = withOtherChoicesLast(items, labelOf: (item) => item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFEDEFF0),
            borderRadius: BorderRadius.circular(10),
            border: const Border(
              bottom: BorderSide(color: AppColors.primary, width: 1.3),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.primary,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              items: orderedItems
                  .map(
                    (item) => DropdownMenuItem<String>(
                      value: item,
                      child: Text(
                        item,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _PreviousCropHelp extends StatelessWidget {
  const _PreviousCropHelp();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FCFA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFDDE9E3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: AppColors.primary, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cette information servira aux alertes de rotation dans la planification.',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsTextField extends StatelessWidget {
  const _DetailsTextField({
    required this.label,
    required this.controller,
    required this.hint,
  });

  final String label;
  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFEDEFF0),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            enabledBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: AppColors.primary, width: 0),
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            focusedBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: AppColors.primary, width: 1.3),
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
          ),
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
