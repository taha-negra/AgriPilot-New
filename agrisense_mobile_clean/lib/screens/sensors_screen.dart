import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/sensor_api_source_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_card.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/app_top_bar.dart';

class SensorsScreen extends StatefulWidget {
  const SensorsScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  final _api = SensorApiSourceApi();

  var _sources = <SensorApiSource>[];
  var _sensors = <SensorDataItem>[];
  SensorApiSource? _selectedSource;
  bool _loadingSources = true;
  bool _loadingSensors = false;
  bool _syncing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSources();
  }

  Future<void> _loadSources() async {
    setState(() {
      _loadingSources = true;
      _error = null;
    });
    try {
      final sources = await _api.findAll(
        exploitationId: widget.exploitation.id,
        userId: widget.user.id,
      );
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _selectedSource = sources.isEmpty ? null : sources.first;
        _loadingSources = false;
      });
      await _loadSensors();
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loadingSources = false;
      });
    }
  }

  Future<void> _loadSensors() async {
    final source = _selectedSource;
    if (source == null) {
      setState(() => _sensors = const []);
      return;
    }
    setState(() => _loadingSensors = true);
    try {
      final sensors = await _api.sensors(source.id);
      if (!mounted) return;
      setState(() {
        _sensors = sensors;
        _loadingSensors = false;
      });
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _sensors = const [];
        _loadingSensors = false;
      });
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    }
  }

  Future<void> _openSourceForm({SensorApiSource? source}) async {
    final saved = await showModalBottomSheet<SensorApiSource>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SourceApiForm(
        api: _api,
        user: widget.user,
        exploitation: widget.exploitation,
        source: source,
      ),
    );
    if (saved == null || !mounted) return;
    await _loadSources();
    SensorApiSource? selected;
    for (final item in _sources) {
      if (item.id == saved.id) {
        selected = item;
        break;
      }
    }
    if (selected != null) {
      setState(() => _selectedSource = selected);
      await _loadSensors();
    }
  }

  Future<void> _deleteSource(SensorApiSource source) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la source ?'),
        content: Text(
          'La source "${source.sourceName}" sera retiree de cette exploitation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _api.delete(source.id);
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Source capteurs supprimee.',
        type: AgriSnackType.success,
      );
      await _loadSources();
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    }
  }

  Future<void> _syncLatest() async {
    final source = _selectedSource;
    if (source == null) return;
    setState(() => _syncing = true);
    try {
      final result = await _api.syncLatest(source.id);
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        '${result.message} (${result.valuesInserted} valeur(s) ajoutee(s)).',
        type: AgriSnackType.success,
      );
      await _loadSensors();
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = _selectedSource;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Capteurs IoT',
                  showBack: true,
                  actions: [
                    IconButton(
                      tooltip: 'Actualiser',
                      onPressed: _loadingSources ? null : _loadSources,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadSources,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        _IntroPanel(onAdd: () => _openSourceForm()),
                        const SizedBox(height: 14),
                        if (_loadingSources)
                          const _LoadingPanel(
                            label: 'Chargement des sources...',
                          )
                        else if (_error != null)
                          _MessagePanel(
                            icon: Icons.error_outline,
                            title: 'Sources indisponibles',
                            message: _error!,
                          )
                        else if (_sources.isEmpty)
                          _MessagePanel(
                            icon: Icons.sensors_off_outlined,
                            title: 'Aucune source API capteurs',
                            message:
                                'Ajoutez une source pour connecter les capteurs de cette exploitation.',
                            actionLabel: 'Connecter une API capteurs',
                            onAction: () => _openSourceForm(),
                          )
                        else ...[
                          _SectionHeader(
                            title: 'Sources API',
                            actionLabel: 'Ajouter',
                            onAction: () => _openSourceForm(),
                          ),
                          const SizedBox(height: 8),
                          ..._sources.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _SourceCard(
                                source: item,
                                selected: item.id == source?.id,
                                onSelect: () async {
                                  setState(() => _selectedSource = item);
                                  await _loadSensors();
                                },
                                onEdit: () => _openSourceForm(source: item),
                                onDelete: () => _deleteSource(item),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SensorsToolbar(
                            source: source,
                            loading: _loadingSensors,
                            syncing: _syncing,
                            onRefresh: _loadSensors,
                            onSync: _syncLatest,
                          ),
                          const SizedBox(height: 10),
                          if (_loadingSensors)
                            const _LoadingPanel(
                              label: 'Chargement des capteurs...',
                            )
                          else if (_sensors.isEmpty)
                            const _MessagePanel(
                              icon: Icons.search_off_rounded,
                              title: 'Aucun capteur exploitable',
                              message:
                                  'Testez la connexion ou verifiez le farm_id et les endpoints.',
                            )
                          else
                            ..._sensors.map(
                              (sensor) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SensorCard(sensor: sensor),
                              ),
                            ),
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

class _IntroPanel extends StatelessWidget {
  const _IntroPanel({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      backgroundColor: AppColors.primaryLight,
      borderColor: AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.sensors_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Connecter une API capteurs',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'La cle API est envoyee seulement au backend. Elle est chiffree, jamais affichee apres sauvegarde, et Flutter appelle uniquement les endpoints internes.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_link_rounded),
            label: const Text('Ajouter une source'),
          ),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.source,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final SensorApiSource source;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final success = source.lastTestStatus == 'SUCCESS';
    return AgriCard(
      onTap: onSelect,
      borderRadius: 14,
      borderColor: selected ? AppColors.primary : AppColors.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                success ? Icons.check_circle : Icons.radio_button_unchecked,
                color: success ? AppColors.success : AppColors.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  source.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: AppColors.text,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Modifier',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Supprimer',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${source.providerName} - ferme ${source.farmExternalId.isEmpty ? '-' : source.farmExternalId}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            source.lastTestMessage.isEmpty
                ? 'Connexion non testee'
                : source.lastTestMessage,
            style: TextStyle(
              color: success ? AppColors.success : AppColors.muted,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorsToolbar extends StatelessWidget {
  const _SensorsToolbar({
    required this.source,
    required this.loading,
    required this.syncing,
    required this.onRefresh,
    required this.onSync,
  });

  final SensorApiSource? source;
  final bool loading;
  final bool syncing;
  final VoidCallback onRefresh;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      borderRadius: 14,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              source == null ? 'Capteurs' : 'Capteurs - ${source!.sourceName}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: loading ? null : onRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          FilledButton.icon(
            onPressed: syncing || source == null ? null : onSync,
            icon: syncing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            label: const Text('Synchroniser'),
          ),
        ],
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  const _SensorCard({required this.sensor});

  final SensorDataItem sensor;

  @override
  Widget build(BuildContext context) {
    final available = sensor.status == 'ok';
    return AgriCard(
      borderRadius: 14,
      padding: const EdgeInsets.all(14),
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
                  color: available ? AppColors.primaryLight : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  available
                      ? Icons.sensors_rounded
                      : Icons.sensors_off_outlined,
                  color: available ? AppColors.primary : AppColors.muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sensor.sensorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        sensor.sensorType,
                        sensor.readingLabel,
                        sensor.readingType,
                      ].where((item) => item.trim().isNotEmpty).join(' - '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusPill(available: available),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniMetric(label: 'Valeur', value: sensor.displayValue),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniMetric(
                  label: 'Derniere lecture',
                  value: formatDateTimeFr(sensor.measuredAt),
                ),
              ),
            ],
          ),
          if (sensor.location.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              sensor.location,
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.available});

  final bool available;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: available ? AppColors.successLight : AppColors.warningLight,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        available ? 'OK' : 'A verifier',
        style: TextStyle(
          color: available ? AppColors.success : AppColors.warning,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _SourceApiForm extends StatefulWidget {
  const _SourceApiForm({
    required this.api,
    required this.user,
    required this.exploitation,
    this.source,
  });

  final SensorApiSourceApi api;
  final AppUser user;
  final CreatedExploitation exploitation;
  final SensorApiSource? source;

  @override
  State<_SourceApiForm> createState() => _SourceApiFormState();
}

class _SourceApiFormState extends State<_SourceApiForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _provider;
  late final TextEditingController _baseUrl;
  late final TextEditingController _farmId;
  late final TextEditingController _farmParam;
  late final TextEditingController _authHeader;
  late final TextEditingController _apiKey;
  late final TextEditingController _latestEndpoint;
  late final TextEditingController _sensorsEndpoint;
  late final TextEditingController _readingsEndpoint;
  late final TextEditingController _readingValuesEndpoint;
  var _authType = 'api_key_header';
  bool _testing = false;
  bool _saving = false;
  SensorConnectionTestResult? _testResult;

  bool get _editing => widget.source != null;

  @override
  void initState() {
    super.initState();
    final source = widget.source;
    _name = TextEditingController(
      text: source?.sourceName ?? 'VisioGreen ENA Meknes',
    );
    _provider = TextEditingController(
      text: source?.providerName ?? 'VisioGreen',
    );
    _baseUrl = TextEditingController(
      text:
          source?.baseUrl ?? 'https://api.visiogreenafrica.com/api/clients/pdg',
    );
    _farmId = TextEditingController(text: source?.farmExternalId ?? '18');
    _farmParam = TextEditingController(
      text: source?.farmParamName ?? 'farm_id',
    );
    _authType = source?.authType ?? 'api_key_header';
    _authHeader = TextEditingController(
      text: source?.authHeaderName ?? 'x-api-key',
    );
    _apiKey = TextEditingController();
    _latestEndpoint = TextEditingController(
      text: source?.latestEndpoint ?? '/latest',
    );
    _sensorsEndpoint = TextEditingController(
      text: source?.sensorsEndpoint ?? '/sensors',
    );
    _readingsEndpoint = TextEditingController(
      text: source?.readingsEndpoint ?? '/readings',
    );
    _readingValuesEndpoint = TextEditingController(
      text: source?.readingValuesEndpoint ?? '/reading-values',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _provider.dispose();
    _baseUrl.dispose();
    _farmId.dispose();
    _farmParam.dispose();
    _authHeader.dispose();
    _apiKey.dispose();
    _latestEndpoint.dispose();
    _sensorsEndpoint.dispose();
    _readingsEndpoint.dispose();
    _readingValuesEndpoint.dispose();
    super.dispose();
  }

  void _applyVisioGreenPreset() {
    setState(() {
      _provider.text = 'VisioGreen';
      _baseUrl.text = 'https://api.visiogreenafrica.com/api/clients/pdg';
      _farmId.text = '18';
      _farmParam.text = 'farm_id';
      _authType = 'api_key_header';
      _authHeader.text = 'x-api-key';
      _latestEndpoint.text = '/latest';
      _sensorsEndpoint.text = '/sensors';
      _readingsEndpoint.text = '/readings';
      _readingValuesEndpoint.text = '/reading-values';
    });
  }

  Map<String, dynamic> _payload({bool includeSourceId = false}) {
    final payload = <String, dynamic>{
      'user_id': widget.user.id,
      'exploitation_id': widget.exploitation.id,
      'source_name': _name.text.trim(),
      'provider_name': _provider.text.trim(),
      'base_url': _baseUrl.text.trim(),
      'farm_external_id': _farmId.text.trim(),
      'farm_param_name': _farmParam.text.trim(),
      'auth_type': _authType,
      'auth_header_name': _authHeader.text.trim(),
      'latest_endpoint': _latestEndpoint.text.trim(),
      'sensors_endpoint': _sensorsEndpoint.text.trim(),
      'readings_endpoint': _readingsEndpoint.text.trim(),
      'reading_values_endpoint': _readingValuesEndpoint.text.trim(),
      'parameter_names': const [
        'farm_id',
        'sensor_id',
        'reading_id',
        'date_start',
        'date_end',
      ],
      'is_active': true,
    };
    final key = _apiKey.text.trim();
    if (key.isNotEmpty) payload['api_key'] = key;
    if (includeSourceId && widget.source != null) {
      payload['source_id'] = widget.source!.id;
    }
    return payload;
  }

  Future<void> _test() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final result = await widget.api.testConnection(
        _payload(includeSourceId: true),
      );
      if (!mounted) return;
      setState(() => _testResult = result);
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _testResult = SensorConnectionTestResult(
          success: false,
          status: 'ERROR',
          message: error.message,
        ),
      );
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_editing && _apiKey.text.trim().isEmpty) {
      setState(
        () => _testResult = const SensorConnectionTestResult(
          success: false,
          status: 'MISSING_API_KEY',
          message: 'La cle API est obligatoire pour enregistrer une source.',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = _editing
          ? await widget.api.update(widget.source!.id, _payload())
          : await widget.api.create(_payload());
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      setState(
        () => _testResult = SensorConnectionTestResult(
          success: false,
          status: 'SAVE_ERROR',
          message: error.message,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.92,
        minChildSize: 0.55,
        maxChildSize: 0.97,
        builder: (context, controller) => Form(
          key: _formKey,
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ajouter une source de donnees capteurs',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: Navigator.of(context).pop,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _applyVisioGreenPreset,
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: const Text('Remplir pour VisioGreen'),
              ),
              const SizedBox(height: 12),
              _Field(controller: _name, label: 'Nom de la source API'),
              _Field(controller: _provider, label: 'Fournisseur'),
              _Field(
                controller: _baseUrl,
                label: 'URL de base de l API',
                keyboardType: TextInputType.url,
              ),
              Row(
                children: [
                  Expanded(
                    child: _Field(
                      controller: _farmId,
                      label: 'ID ferme externe',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Field(
                      controller: _farmParam,
                      label: 'Parametre ferme',
                    ),
                  ),
                ],
              ),
              DropdownButtonFormField<String>(
                initialValue: _authType,
                decoration: const InputDecoration(
                  labelText: 'Methode d authentification',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'api_key_header',
                    child: Text('Cle API dans le header'),
                  ),
                  DropdownMenuItem(
                    value: 'api_key_query',
                    child: Text('Cle API dans l URL'),
                  ),
                  DropdownMenuItem(
                    value: 'bearer',
                    child: Text('Bearer token'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _authType = value ?? 'api_key_header'),
              ),
              const SizedBox(height: 10),
              _Field(
                controller: _authHeader,
                label: _authType == 'api_key_query'
                    ? 'Nom du parametre de cle'
                    : 'Nom du header',
              ),
              _Field(
                controller: _apiKey,
                label: _editing
                    ? 'Cle API (laisser vide pour conserver ********)'
                    : 'Cle API',
                obscureText: true,
                required: !_editing,
              ),
              const SizedBox(height: 4),
              const Text(
                'Endpoints',
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _Field(
                      controller: _sensorsEndpoint,
                      label: 'Capteurs',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Field(
                      controller: _latestEndpoint,
                      label: 'Dernieres valeurs',
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _Field(
                      controller: _readingsEndpoint,
                      label: 'Lectures',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Field(
                      controller: _readingValuesEndpoint,
                      label: 'Historique',
                    ),
                  ),
                ],
              ),
              if (_testResult != null) ...[
                const SizedBox(height: 10),
                _TestResultPanel(result: _testResult!),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _testing ? null : _test,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.network_check_rounded),
                      label: const Text('Tester'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Enregistrer'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.obscureText = false,
    this.required = true,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (!required) return null;
          if (value == null || value.trim().isEmpty) {
            return 'Champ obligatoire';
          }
          return null;
        },
      ),
    );
  }
}

class _TestResultPanel extends StatelessWidget {
  const _TestResultPanel({required this.result});

  final SensorConnectionTestResult result;

  @override
  Widget build(BuildContext context) {
    final color = result.success ? AppColors.success : AppColors.error;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: result.success ? AppColors.successLight : AppColors.errorLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            result.success ? Icons.check_circle_outline : Icons.error_outline,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              result.message.isEmpty ? result.status : result.message,
              style: TextStyle(
                color: color,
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.add),
            label: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
