import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/sensor_api_source_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_row_menu.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/agri_tabs.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/live_server_data.dart';
import 'sensor_source_form_screen.dart';
import '../widgets/agri_fade.dart';

/// Capteurs posés sur l'exploitation et leurs dernières mesures.
class SensorsScreen extends StatefulWidget {
  const SensorsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.api,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final SensorApiSourceApi? api;

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  late final _api = widget.api ?? SensorApiSourceApi();

  List<SensorApiSource>? _sources;
  String? _sourcesError;
  int _selected = 0;

  List<SensorDataItem>? _sensors;
  String? _sensorsError;
  bool _isSyncing = false;

  SensorApiSource? get _source => _sources?.elementAtOrNull(_selected);

  @override
  void initState() {
    super.initState();
    _loadSources();
  }

  Future<void> _loadSources({int? selectId}) async {
    try {
      final sources = await _api.findAll(
        exploitationId: widget.exploitation.id,
        userId: widget.user.id,
      );
      if (!mounted) return;
      final wanted = selectId ?? _source?.id;
      final index = sources.indexWhere((source) => source.id == wanted);
      setState(() {
        _sources = sources;
        _sourcesError = null;
        _selected = index < 0 ? 0 : index;
      });
      await _loadSensors();
    } on SensorApiSourceApiException catch (error) {
      if (mounted) setState(() => _sourcesError = error.message);
    }
  }

  Future<void> _loadSensors() async {
    final source = _source;
    if (source == null) return;
    List<SensorDataItem>? sensors;
    String? failure;
    try {
      sensors = await _api.sensors(source.id);
    } on SensorApiSourceApiException catch (error) {
      failure = error.message;
    }
    // Une réponse arrivée après un changement d'onglet ne compte plus.
    if (!mounted || _source?.id != source.id) return;
    setState(() {
      _sensors = sensors;
      _sensorsError = failure;
    });
  }

  void _select(int index) {
    setState(() {
      _selected = index;
      _sensors = null;
      _sensorsError = null;
    });
    _loadSensors();
  }

  Future<void> _openForm({SensorApiSource? source}) async {
    final saved = await Navigator.of(context).push<SensorApiSource>(
      MaterialPageRoute(
        builder: (_) => SensorSourceFormScreen(
          api: _api,
          user: widget.user,
          exploitation: widget.exploitation,
          source: source,
        ),
      ),
    );
    if (saved != null && mounted) await _loadSources(selectId: saved.id);
  }

  Future<void> _delete(SensorApiSource source) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Retirer ces capteurs ?',
      message:
          'AgriPilot ne recevra plus les mesures de « ${source.sourceName} ».',
      confirmLabel: 'Retirer',
    );
    if (confirmed != true) return;
    try {
      await _api.delete(source.id);
      _say('Capteurs retirés.', AgriSnackType.success);
      await _loadSources();
    } on SensorApiSourceApiException catch (error) {
      _say(error.message, AgriSnackType.error);
    }
  }

  Future<void> _sync(SensorApiSource source) async {
    setState(() => _isSyncing = true);
    try {
      final result = await _api.syncLatest(source.id);
      _say(
        result.valuesInserted == 0
            ? 'Aucune nouvelle mesure.'
            : '${countLabel(result.valuesInserted, 'nouvelle mesure', 'nouvelles mesures')}.',
        AgriSnackType.success,
      );
      await _loadSensors();
    } on SensorApiSourceApiException catch (error) {
      _say(error.message, AgriSnackType.error);
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _say(String message, AgriSnackType type) {
    if (mounted) AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    final hasSources = _sources?.isNotEmpty ?? false;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Mes capteurs',
              primaryAction: hasSources
                  ? AgriPageAction(
                      label: 'Connecter d’autres capteurs',
                      onPressed: _openForm,
                    )
                  : null,
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadSources,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(step: _sources == null, children: _content()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content() {
    final sources = _sources;
    if (sources == null) {
      return [
        if (_sourcesError case final error?)
          AgriErrorState(
            message: error,
            onRetry: () {
              setState(() => _sourcesError = null);
              _loadSources();
            },
          )
        else
          const AgriListSkeleton(),
      ];
    }
    final source = _source;
    if (source == null) {
      return [
        EmptyState(
          icon: Icons.sensors_outlined,
          title: 'Aucun capteur connecté',
          subtitle:
              'Reliez vos capteurs pour suivre ici l’humidité du sol, la température et vos autres mesures.',
          actionLabel: 'Connecter des capteurs',
          onAction: _openForm,
        ),
      ];
    }
    final sensors = _sensors;
    return [
      if (sources.length > 1) ...[
        AgriTabs(
          tabs: [for (final source in sources) AgriTab(source.sourceName)],
          selected: _selected,
          onSelect: _select,
        ),
        const SizedBox(height: 16),
      ],
      AgriFade.list(
        step: _selected,
        slides: true,
        children: [
          _SourcePanel(
            source: source,
            isSyncing: _isSyncing,
            onSync: () => _sync(source),
            onEdit: () => _openForm(source: source),
            onDelete: () => _delete(source),
          ),
          const SizedBox(height: 28),
          AgriPanelTitle(
            'Dernières mesures',
            detail: sensors == null || sensors.isEmpty
                ? null
                : countLabel(sensors.length, 'capteur'),
          ),
          if (_sensorsError case final error?)
            AgriErrorState(message: error, onRetry: () => _select(_selected))
          else if (sensors == null)
            const AgriListSkeleton()
          else if (sensors.isEmpty)
            const EmptyState(
              icon: Icons.sensors_off_outlined,
              title: 'Aucune mesure reçue',
              subtitle:
                  'Vérifiez le numéro de la ferme et la clé d’accès, puis relevez les capteurs.',
            )
          else
            AgriPanel(
              dividerIndent: AgriMenuRow.textIndent,
              children: [for (final sensor in sensors) _SensorRow(sensor)],
            ),
        ],
      ),
    ];
  }
}

class _SourcePanel extends StatelessWidget {
  const _SourcePanel({
    required this.source,
    required this.isSyncing,
    required this.onSync,
    required this.onEdit,
    required this.onDelete,
  });

  final SensorApiSource source;
  final bool isSyncing;
  final VoidCallback onSync;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isTested = source.lastTestStatus.isNotEmpty;
    final works = source.lastTestStatus == 'SUCCESS';
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          source.sourceName,
                          style: AppTextStyles.titleLarge,
                        ),
                        Text(
                          [
                            if (source.providerName != source.sourceName)
                              source.providerName,
                            if (source.farmExternalId.isNotEmpty)
                              'ferme ${source.farmExternalId}',
                          ].join(', '),
                          style: AppTextStyles.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  AgriStatusBadge(
                    label: works
                        ? 'Connecté'
                        : isTested
                        ? 'À vérifier'
                        : 'Non testé',
                    tone: works
                        ? AgriBadgeTone.success
                        : isTested
                        ? AgriBadgeTone.warning
                        : AgriBadgeTone.neutral,
                  ),
                  AgriRowMenu([
                    AgriRowAction('Modifier la connexion', onEdit),
                    AgriRowAction('Retirer', onDelete, danger: true),
                  ]),
                ],
              ),
              if (isTested && !works && source.lastTestMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(source.lastTestMessage, style: AppTextStyles.bodyMedium),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: isSyncing ? null : onSync,
                child: Text(
                  isSyncing ? 'Relevé en cours…' : 'Relever les capteurs',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow(this.sensor);

  final SensorDataItem sensor;

  @override
  Widget build(BuildContext context) {
    final works = sensor.status == 'ok';
    final kind = sensor.readingLabel.isEmpty
        ? sensor.sensorType
        : sensor.readingLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Icon(
            works ? Icons.sensors_outlined : Icons.sensors_off_outlined,
            size: 22,
            color: works ? AppColors.primary : AppColors.muted,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sensor.sensorName, style: AppTextStyles.titleMedium),
                const SizedBox(height: 2),
                Text(
                  [
                    kind,
                    sensor.location,
                  ].where((text) => text.trim().isNotEmpty).join(', '),
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (works)
                Text(
                  sensor.displayValue,
                  style: AppTextStyles.figure.copyWith(fontSize: 18),
                )
              else
                const AgriStatusBadge(
                  label: 'À vérifier',
                  tone: AgriBadgeTone.warning,
                ),
              if (sensor.measuredAt != null)
                Text(
                  formatDateTimeFr(sensor.measuredAt),
                  style: AppTextStyles.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
