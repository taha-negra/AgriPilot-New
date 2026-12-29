import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/pdg_sensors_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../utils/sensor_date_ranges.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_snackbar.dart';
import '../utils/french_text.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_choice_button.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_filter_chips.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/detail/detail_info_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/search_field.dart';
import '../widgets/live_server_data.dart';
import 'sensors_screen.dart';
import '../widgets/agri_fade.dart';

class ConnectedSensorsScreen extends StatefulWidget {
  const ConnectedSensorsScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<ConnectedSensorsScreen> createState() => _ConnectedSensorsScreenState();
}

class _ConnectedSensorsScreenState extends State<ConnectedSensorsScreen> {
  final _api = PdgSensorsApi();
  final _searchController = TextEditingController();

  List<PdgSensor> _sensors = const [];
  bool _loading = true;
  bool _autoRefresh = false;
  String? _error;
  String _filter = 'all';
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _loadSensors();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSensors({bool showSnack = false}) async {
    setState(() {
      _loading = _sensors.isEmpty;
      _error = null;
    });
    try {
      final sensors = await _api.getSensors();
      if (!mounted) return;
      setState(() {
        _sensors = sensors;
        _loading = false;
      });
      if (showSnack) {
        AgriSnackBar.show(
          context,
          'Données capteurs actualisées.',
          type: AgriSnackType.success,
        );
      }
    } on PdgSensorsApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
      if (showSnack) {
        AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
      }
    }
  }

  void _toggleAutoRefresh(bool enabled) {
    setState(() => _autoRefresh = enabled);
    _refreshTimer?.cancel();
    if (enabled) {
      _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        if (mounted) _loadSensors();
      });
      AgriSnackBar.show(
        context,
        'Actualisation automatique toutes les 5 minutes.',
      );
    }
  }

  List<PdgSensor> get _visibleSensors {
    return [
      for (final sensor in _sensors)
        if ((_filter == 'all' || sensor.category == _filter) &&
            normalizedSearchContains(
              '${sensor.name} ${sensor.type} ${sensor.id}',
              _searchController.text.trim(),
            ))
          sensor,
    ];
  }

  int _countByStatus(String code) {
    return _sensors.where((sensor) => sensor.status.code == code).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Capteurs',
              primaryAction: AgriPageAction(
                label: 'Mes capteurs',
                icon: Icons.sensors_outlined,
                onPressed: _openMine,
              ),
              actions: [
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _loading
                      ? null
                      : () => _loadSensors(showSnack: true),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: () => _loadSensors(showSnack: true),
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: _loading && _sensors.isEmpty,
                      children: _buildContent(),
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

  List<Widget> _buildContent() {
    if (_loading && _sensors.isEmpty) return const [AgriListSkeleton()];
    if (_error != null) {
      return [
        AgriErrorState(message: withAccents(_error!), onRetry: _loadSensors),
        Center(
          child: TextButton(
            onPressed: _openMine,
            child: const Text('Connecter mes capteurs'),
          ),
        ),
      ];
    }
    if (_sensors.isEmpty) {
      return [
        EmptyState(
          icon: Icons.sensors_off_outlined,
          title: 'Aucun capteur relié',
          subtitle:
              'Les mesures apparaîtront ici dès qu’un capteur sera relié à votre ferme.',
          actionLabel: 'Connecter mes capteurs',
          onAction: _openMine,
        ),
      ];
    }
    final sensors = _visibleSensors;
    return [
      AgriFigures([
        AgriFigure(label: 'Capteurs', value: '${_sensors.length}'),
        AgriFigure(label: 'Actifs', value: '${_countByStatus('active')}'),
        AgriFigure(label: 'Anciens', value: '${_countByStatus('old')}'),
        AgriFigure(label: 'Inactifs', value: '${_countByStatus('inactive')}'),
      ]),
      const SizedBox(height: 16),
      SearchField(
        controller: _searchController,
        hintText: 'Rechercher un capteur',
      ),
      const SizedBox(height: 12),
      AgriFilterChips<String>(
        values: const ['all', 'weather_station', 'pyranometer', 'water_meter'],
        selected: _filter,
        labelOf: (category) => switch (category) {
          'weather_station' => 'Station météo',
          'pyranometer' => 'Pyranomètre',
          'water_meter' => 'Compteur d’eau',
          _ => 'Tous',
        },
        onSelect: (category) => setState(() => _filter = category),
      ),
      const SizedBox(height: 16),
      if (sensors.isEmpty)
        const EmptyState(
          icon: Icons.search_off,
          title: 'Aucun capteur ne correspond',
          subtitle: 'Essayez un autre nom ou un autre type.',
        )
      else
        _SensorsTable(sensors: sensors, onOpen: _openSensor),
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(
          'Actualiser toutes les 5 minutes',
          style: AppTextStyles.titleSmall,
        ),
        value: _autoRefresh,
        onChanged: _toggleAutoRefresh,
      ),
    ];
  }

  void _openMine() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SensorsScreen(user: widget.user, exploitation: widget.exploitation),
      ),
    );
  }

  void _openSensor(PdgSensor sensor) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConnectedSensorDetailScreen(api: _api, sensor: sensor),
      ),
    );
  }
}

class ConnectedSensorDetailScreen extends StatefulWidget {
  const ConnectedSensorDetailScreen({
    super.key,
    required this.api,
    required this.sensor,
  });

  final PdgSensorsApi api;
  final PdgSensor sensor;

  @override
  State<ConnectedSensorDetailScreen> createState() =>
      _ConnectedSensorDetailScreenState();
}

class _ConnectedSensorDetailScreenState
    extends State<ConnectedSensorDetailScreen> {
  List<PdgReading> _readings = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _readings = widget.sensor.readings;
    _loadReadings();
  }

  Future<void> _loadReadings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final readings = await widget.api.getReadings(sensorId: widget.sensor.id);
      if (!mounted) return;
      setState(() {
        _readings = readings.isEmpty ? widget.sensor.readings : readings;
        _loading = false;
      });
    } on PdgSensorsApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  void _openHistory(PdgReading reading) {
    // Une mesure sans numéro n'a pas d'historique à demander.
    if (reading.id <= 0) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SensorHistoryScreen(
          api: widget.api,
          sensor: widget.sensor,
          reading: reading,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sensor = widget.sensor;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Capteur',
              actions: [
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _loading ? null : _loadReadings,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: AppSpacing.page,
                children: [
                  DetailHeader(
                    leading: _SensorIcon(_categoryIcon(sensor.category)),
                    title: sensor.name,
                    subtitle: '${sensor.type}, ${sensor.farmName}',
                    trailing: _StatusChip(status: sensor.status),
                  ),
                  const SizedBox(height: 16),
                  AgriFade.list(
                    step: _loading && _readings.isEmpty,
                    children: [
                      if (_loading && _readings.isEmpty)
                        const AgriListSkeleton()
                      else if (_error != null)
                        AgriErrorState(
                          message: withAccents(_error!),
                          onRetry: _loadReadings,
                        )
                      else if (_readings.isEmpty)
                        const EmptyState(
                          icon: Icons.bar_chart_rounded,
                          title: 'Aucune mesure disponible',
                          subtitle: 'Ce capteur n’a encore rien envoyé.',
                        )
                      else
                        _ReadingsTable(
                          readings: _readings,
                          onOpen: _openHistory,
                        ),
                    ],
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

class SensorHistoryScreen extends StatefulWidget {
  const SensorHistoryScreen({
    super.key,
    required this.api,
    required this.sensor,
    required this.reading,
  });

  final PdgSensorsApi api;
  final PdgSensor sensor;
  final PdgReading reading;

  @override
  State<SensorHistoryScreen> createState() => _SensorHistoryScreenState();
}

class _SensorHistoryScreenState extends State<SensorHistoryScreen> {
  SensorPeriod _period = SensorPeriod.last24h;
  DateTime? _customStart;
  DateTime? _customEnd;
  int _limit = 1000;
  PdgHistoryResponse? _history;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializePeriodFromLatestReading();
    _loadHistory();
  }

  void _initializePeriodFromLatestReading() {
    final latest = widget.reading.timestamp?.toLocal();
    if (latest == null) return;

    final now = DateTime.now();
    if (now.difference(latest).inHours <= 24) return;

    final endCandidate = latest.add(const Duration(hours: 6));
    final end = endCandidate.isAfter(now) ? now : endCandidate;
    _period = SensorPeriod.custom;
    _customStart = latest.subtract(const Duration(days: 30));
    _customEnd = end;
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final range = getDateRange(
        _period,
        customStart: _customStart,
        customEnd: _customEnd,
      );
      final history = await widget.api.getReadingValues(
        sensorId: widget.sensor.id,
        readingId: widget.reading.id,
        startDate: range.start,
        endDate: range.end,
        limit: _limit,
      );
      if (!mounted) return;
      setState(() {
        _history = history;
        _loading = false;
      });
    } on ArgumentError catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on PdgSensorsApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _pickCustomDate({required bool start}) async {
    final initial = start
        ? (_customStart ?? DateTime.now().subtract(const Duration(days: 7)))
        : (_customEnd ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    setState(() {
      _period = SensorPeriod.custom;
      if (start) {
        _customStart = DateTime(picked.year, picked.month, picked.day);
        _customEnd ??= DateTime.now();
      } else {
        _customEnd = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
          59,
        );
        _customStart ??= DateTime.now().subtract(const Duration(days: 7));
      }
    });
    await _loadHistory();
  }

  Future<void> _exportCsv() async {
    final values = _history?.values ?? const <PdgReadingValue>[];
    if (values.isEmpty) {
      AgriSnackBar.show(
        context,
        'Aucune donnée à exporter.',
        type: AgriSnackType.warning,
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln(
      'sensor_id;sensor_name;reading_id;reading_label;value;unit;timestamp',
    );
    for (final value in values) {
      buffer.writeln(
        [
          widget.sensor.id,
          _csv(widget.sensor.name),
          widget.reading.id,
          _csv(widget.reading.label),
          value.value ?? '',
          _csv(value.unit),
          value.timestamp?.toIso8601String() ?? '',
        ].join(';'),
      );
    }

    try {
      final fileName =
          'capteur_${widget.sensor.id}_mesure_${widget.reading.id}.csv';
      await FilePicker.platform.saveFile(
        dialogTitle: 'Exporter les données historiques',
        fileName: fileName,
        bytes: Uint8List.fromList(utf8.encode(buffer.toString())),
      );
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Export CSV préparé.',
        type: AgriSnackType.success,
      );
    } catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Export impossible sur cet appareil.',
        type: AgriSnackType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Historique',
              actions: [
                IconButton(
                  tooltip: 'Exporter CSV',
                  onPressed: _loading ? null : _exportCsv,
                  icon: const Icon(Icons.download_rounded),
                ),
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _loading ? null : _loadHistory,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: AppSpacing.page,
                children: [
                  DetailHeader(
                    leading: _SensorIcon(_categoryIcon(widget.sensor.category)),
                    title: widget.reading.label,
                    subtitle: widget.sensor.name,
                  ),
                  const SizedBox(height: 16),
                  AgriFilterChips<SensorPeriod>(
                    values: SensorPeriod.values,
                    selected: _period,
                    labelOf: sensorPeriodLabel,
                    onSelect: (period) {
                      setState(() => _period = period);
                      _loadHistory();
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (_period == SensorPeriod.custom) ...[
                        OutlinedButton.icon(
                          onPressed: () => _pickCustomDate(start: true),
                          icon: const Icon(Icons.date_range_rounded, size: 18),
                          label: Text('Du ${_formatDate(_customStart)}'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickCustomDate(start: false),
                          icon: const Icon(Icons.date_range_rounded, size: 18),
                          label: Text('Au ${_formatDate(_customEnd)}'),
                        ),
                      ],
                      AgriChoiceButton<int>(
                        tooltip: 'Nombre de mesures à charger',
                        value: _limit,
                        values: const [1000, 5000, 10000],
                        labelOf: (count) =>
                            '${formatNumber(count.toDouble(), decimals: 0)} mesures au plus',
                        onChanged: (count) {
                          setState(() => _limit = count);
                          _loadHistory();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const AgriListSkeleton()
                  else if (_error != null)
                    AgriErrorState(
                      message: withAccents(_error!),
                      onRetry: _loadHistory,
                    )
                  else if (history == null || history.values.isEmpty)
                    const EmptyState(
                      icon: Icons.timeline_outlined,
                      title: 'Aucune mesure sur cette période',
                      subtitle: 'Choisissez une période plus longue.',
                    )
                  else ...[
                    _StatsGrid(stats: history.stats, unit: widget.reading.unit),
                    const SizedBox(height: 14),
                    _HistoryChart(
                      values: history.values,
                      unit: widget.reading.unit,
                      chartKind: widget.reading.chartKind,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorsTable extends StatelessWidget {
  const _SensorsTable({required this.sensors, required this.onOpen});

  final List<PdgSensor> sensors;
  final ValueChanged<PdgSensor> onOpen;

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<PdgSensor>(
      rows: sensors,
      onOpen: onOpen,
      columns: [
        AgriTableColumn(
          label: 'Capteur',
          flex: 4,
          cell: (sensor) => AgriNameCell(
            sensor.name,
            leading: _SensorIcon(_categoryIcon(sensor.category)),
            detail: sensor.type,
          ),
        ),
        AgriTableColumn(
          label: 'Ferme',
          flex: 3,
          cell: (sensor) => AgriTextCell(sensor.farmName),
        ),
        AgriTableColumn(
          label: 'Mesures',
          numeric: true,
          cell: (sensor) => AgriTextCell('${sensor.readingsCount}'),
        ),
        AgriTableColumn(
          label: 'Dernière mesure',
          flex: 3,
          cell: (sensor) =>
              AgriTextCell(_formatDateTime(sensor.latestTimestamp)),
        ),
        AgriTableColumn(
          label: 'Statut',
          cell: (sensor) => _StatusChip(status: sensor.status),
        ),
      ],
      trailingWidth: 32,
      trailing: (_) => const AgriRowChevron(),
      compact: (sensor) => AgriListRow(
        leading: _SensorIcon(_categoryIcon(sensor.category)),
        title: sensor.name,
        subtitle: _formatDateTime(sensor.latestTimestamp),
        trailing: _StatusChip(status: sensor.status),
        onTap: () => onOpen(sensor),
      ),
    );
  }
}

/// Dernière valeur de chaque mesure ; une ligne ouvre son historique.
class _ReadingsTable extends StatelessWidget {
  const _ReadingsTable({required this.readings, required this.onOpen});

  final List<PdgReading> readings;
  final ValueChanged<PdgReading> onOpen;

  static String _value(PdgReading reading) =>
      '${formatNumber(reading.value, decimals: 2)}\u00a0${reading.unit}';

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<PdgReading>(
      rows: readings,
      onOpen: onOpen,
      columns: [
        AgriTableColumn(
          label: 'Mesure',
          flex: 4,
          cell: (reading) => AgriNameCell(reading.label, detail: reading.type),
        ),
        AgriTableColumn(
          label: 'Reçue le',
          flex: 3,
          cell: (reading) => AgriTextCell(_formatDateTime(reading.timestamp)),
        ),
        AgriTableColumn(
          label: 'Valeur',
          numeric: true,
          cell: (reading) => AgriTextCell(_value(reading), strong: true),
        ),
      ],
      trailingWidth: 32,
      trailing: (reading) =>
          reading.id > 0 ? const AgriRowChevron() : const SizedBox.shrink(),
      compact: (reading) => AgriListRow(
        title: reading.label,
        subtitle: _formatDateTime(reading.timestamp),
        value: _value(reading),
        onTap: () => onOpen(reading),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, required this.unit});

  final PdgHistoryStats stats;
  final String unit;

  @override
  Widget build(BuildContext context) {
    AgriFigure figure(String label, double? value) => AgriFigure(
      label: label,
      value: value == null
          ? '—'
          : '${formatNumber(value, decimals: 2)}\u00a0$unit',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AgriFigures([
          figure('Dernière valeur', stats.latest),
          figure('Moyenne', stats.average),
          figure('Minimum', stats.min),
          figure('Maximum', stats.max),
        ]),
        const SizedBox(height: 10),
        Text(
          '${countLabel(stats.count, 'mesure')}, du ${_formatDateTime(stats.firstTimestamp)} au ${_formatDateTime(stats.lastTimestamp)}',
          style: AppTextStyles.bodySmall,
        ),
      ],
    );
  }
}

class _HistoryChart extends StatelessWidget {
  const _HistoryChart({
    required this.values,
    required this.unit,
    required this.chartKind,
  });

  final List<PdgReadingValue> values;
  final String unit;
  final String chartKind;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Évolution sur la période, en $unit',
                style: AppTextStyles.labelLarge,
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 310,
                child: chartKind == 'bar'
                    ? _buildBarChart()
                    : _buildLineChart(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLineChart() {
    final spots = <FlSpot>[];
    for (var i = 0; i < values.length; i++) {
      spots.add(FlSpot(i.toDouble(), values[i].value ?? 0));
    }
    final bounds = _bounds();

    return LineChart(
      LineChartData(
        minY: bounds.$1,
        maxY: bounds.$2,
        gridData: const FlGridData(show: true),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (items) {
              return items.map((item) {
                final index = item.x.round().clamp(0, values.length - 1);
                final value = values[index];
                return LineTooltipItem(
                  '${formatNumber(value.value, decimals: 2)} $unit\n${_formatDateTime(value.timestamp)}',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
        ),
        titlesData: _titlesData(),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart() {
    final bounds = _bounds();
    return BarChart(
      BarChartData(
        minY: math.min(0, bounds.$1),
        maxY: bounds.$2,
        alignment: BarChartAlignment.spaceBetween,
        gridData: const FlGridData(show: true),
        borderData: FlBorderData(show: false),
        titlesData: _titlesData(),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.primaryDark,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final index = group.x.clamp(0, values.length - 1);
              final value = values[index];
              return BarTooltipItem(
                '${formatNumber(value.value, decimals: 2)} $unit\n${_formatDateTime(value.timestamp)}',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: values[i].value ?? 0,
                  color: AppColors.primary,
                  width: values.length > 60 ? 3 : 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }

  FlTitlesData _titlesData() {
    final interval = math.max(1, (values.length / 4).ceil()).toDouble();
    return FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: const AxisTitles(
        sideTitles: SideTitles(showTitles: true, reservedSize: 44),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: interval,
          reservedSize: 42,
          getTitlesWidget: (value, meta) {
            final index = value.round();
            if (index < 0 || index >= values.length) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _shortDate(values[index].timestamp),
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  (double, double) _bounds() {
    final nums = values.map((value) => value.value ?? 0).toList();
    var minValue = nums.reduce(math.min);
    var maxValue = nums.reduce(math.max);
    if (minValue == maxValue) {
      minValue -= 1;
      maxValue += 1;
    }
    final padding = (maxValue - minValue).abs() * 0.12;
    return (minValue - padding, maxValue + padding);
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final PdgSensorStatus status;

  @override
  Widget build(BuildContext context) => AgriStatusBadge(
    label: status.label,
    tone: switch (status.code) {
      'active' => AgriBadgeTone.success,
      'old' => AgriBadgeTone.warning,
      _ => AgriBadgeTone.danger,
    },
    compact: true,
  );
}

class _SensorIcon extends StatelessWidget {
  const _SensorIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Icon(icon, color: AppColors.primary, size: 22),
    );
  }
}

IconData _categoryIcon(String category) {
  return switch (category) {
    'weather_station' => Icons.cloud_queue_rounded,
    'pyranometer' => Icons.wb_sunny_outlined,
    'water_meter' => Icons.water_drop_outlined,
    _ => Icons.sensors_rounded,
  };
}

String _formatDate(DateTime? date) {
  if (date == null) return '--';
  final dd = date.day.toString().padLeft(2, '0');
  final mm = date.month.toString().padLeft(2, '0');
  return '$dd/$mm/${date.year}';
}

String _formatDateTime(DateTime? date) {
  if (date == null) return '--';
  final local = date.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$dd/$mm/${local.year} $hh:$min';
}

String _shortDate(DateTime? date) {
  if (date == null) return '--';
  final local = date.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  return '$dd/$mm $hh h';
}

String _csv(Object? value) {
  final text = (value ?? '').toString().replaceAll('"', '""');
  return '"$text"';
}
