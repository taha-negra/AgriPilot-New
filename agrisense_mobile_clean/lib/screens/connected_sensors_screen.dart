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
import '../widgets/agri_card.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/app_top_bar.dart';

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
      _loading = true;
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
          'Donnees capteurs actualisees.',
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
        'Actualisation automatique activee toutes les 5 minutes.',
      );
    }
  }

  List<PdgSensor> get _visibleSensors {
    final query = _searchController.text.trim().toLowerCase();
    return _sensors.where((sensor) {
      final matchesSearch =
          query.isEmpty ||
          sensor.name.toLowerCase().contains(query) ||
          sensor.type.toLowerCase().contains(query) ||
          sensor.id.toString().contains(query);
      final matchesFilter = _filter == 'all' || sensor.category == _filter;
      return matchesSearch && matchesFilter;
    }).toList();
  }

  int _countByStatus(String code) {
    return _sensors.where((sensor) => sensor.status.code == code).length;
  }

  @override
  Widget build(BuildContext context) {
    final visibleSensors = _visibleSensors;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Capteurs connectes',
                  showBack: true,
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
                  child: RefreshIndicator(
                    onRefresh: () => _loadSensors(showSnack: true),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        _OverviewPanel(
                          total: _sensors.length,
                          active: _countByStatus('active'),
                          old: _countByStatus('old'),
                          inactive: _countByStatus('inactive'),
                          autoRefresh: _autoRefresh,
                          onAutoRefreshChanged: _toggleAutoRefresh,
                        ),
                        const SizedBox(height: 12),
                        _SearchAndFilters(
                          controller: _searchController,
                          selectedFilter: _filter,
                          onFilterChanged: (value) {
                            setState(() => _filter = value);
                          },
                        ),
                        const SizedBox(height: 14),
                        if (_loading)
                          const _LoadingCard(
                            label: 'Chargement des capteurs...',
                          )
                        else if (_error != null)
                          _MessageCard(
                            icon: Icons.error_outline,
                            title: 'Capteurs indisponibles',
                            message: _error!,
                          )
                        else if (visibleSensors.isEmpty)
                          const _MessageCard(
                            icon: Icons.sensors_off_outlined,
                            title: 'Aucun capteur trouve',
                            message:
                                'Modifiez la recherche ou le filtre de type.',
                          )
                        else ...[
                          Text(
                            '${visibleSensors.length} capteur(s) affiche(s)',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...visibleSensors.map(
                            (sensor) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _SensorCard(
                                sensor: sensor,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ConnectedSensorDetailScreen(
                                            api: _api,
                                            sensor: sensor,
                                          ),
                                    ),
                                  );
                                },
                              ),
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
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Detail capteur',
                  showBack: true,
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      AgriCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _RoundIcon(
                                  icon: _categoryIcon(sensor.category),
                                  color: _categoryColor(sensor.category),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sensor.name,
                                        style: const TextStyle(
                                          color: AppColors.text,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'sensor_id ${sensor.id} - ${sensor.type}',
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _InfoChip(
                                  icon: Icons.agriculture_outlined,
                                  label: sensor.farmName,
                                ),
                                _InfoChip(
                                  icon: Icons.access_time_rounded,
                                  label:
                                      'Derniere sync: ${_formatDateTime(sensor.latestTimestamp)}',
                                ),
                                _StatusChip(status: sensor.status),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_loading)
                        const _LoadingCard(label: 'Chargement des mesures...')
                      else if (_error != null)
                        _MessageCard(
                          icon: Icons.error_outline,
                          title: 'Mesures indisponibles',
                          message: _error!,
                        )
                      else if (_readings.isEmpty)
                        const _MessageCard(
                          icon: Icons.bar_chart_rounded,
                          title: 'Aucune mesure disponible',
                          message:
                              'Ce capteur ne retourne pas de mesure exploitable.',
                        )
                      else ...[
                        const _SectionTitle(title: 'Dernieres valeurs'),
                        const SizedBox(height: 8),
                        ..._readings.map(
                          (reading) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ReadingCard(
                              reading: reading,
                              onHistory: reading.id > 0
                                  ? () => _openHistory(reading)
                                  : null,
                            ),
                          ),
                        ),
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
        'Aucune donnee a exporter.',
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
        dialogTitle: 'Exporter les donnees historiques',
        fileName: fileName,
        bytes: Uint8List.fromList(utf8.encode(buffer.toString())),
      );
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Export CSV prepare.',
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
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              children: [
                AppTopBar(
                  title: 'Historique',
                  showBack: true,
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      AgriCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.reading.label,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.sensor.name} - sensor_id ${widget.sensor.id}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _PeriodSelector(
                              selected: _period,
                              onChanged: (period) async {
                                setState(() => _period = period);
                                await _loadHistory();
                              },
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _pickCustomDate(start: true),
                                  icon: const Icon(Icons.date_range_rounded),
                                  label: Text(
                                    'Debut: ${_formatDate(_customStart)}',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickCustomDate(start: false),
                                  icon: const Icon(Icons.event_available),
                                  label: Text(
                                    'Fin: ${_formatDate(_customEnd)}',
                                  ),
                                ),
                                DropdownButton<int>(
                                  value: _limit,
                                  items: const [
                                    DropdownMenuItem(
                                      value: 1000,
                                      child: Text('limit 1000'),
                                    ),
                                    DropdownMenuItem(
                                      value: 5000,
                                      child: Text('limit 5000'),
                                    ),
                                    DropdownMenuItem(
                                      value: 10000,
                                      child: Text('limit 10000'),
                                    ),
                                  ],
                                  onChanged: (value) async {
                                    if (value == null) return;
                                    setState(() => _limit = value);
                                    await _loadHistory();
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_loading)
                        const _LoadingCard(label: 'Chargement historique...')
                      else if (_error != null)
                        _MessageCard(
                          icon: Icons.error_outline,
                          title: 'Historique indisponible',
                          message: _error!,
                        )
                      else if (history == null || history.values.isEmpty)
                        const _MessageCard(
                          icon: Icons.timeline_outlined,
                          title: 'Aucune donnee',
                          message:
                              'Aucune valeur disponible pour cette periode.',
                        )
                      else ...[
                        _StatsGrid(
                          stats: history.stats,
                          unit: widget.reading.unit,
                        ),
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
        ),
      ),
    );
  }
}

class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({
    required this.total,
    required this.active,
    required this.old,
    required this.inactive,
    required this.autoRefresh,
    required this.onAutoRefreshChanged,
  });

  final int total;
  final int active;
  final int old;
  final int inactive;
  final bool autoRefresh;
  final ValueChanged<bool> onAutoRefreshChanged;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _RoundIcon(icon: Icons.sensors_rounded),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ferme ENA Meknes',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Visualisation directe des capteurs VisioGreen',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: autoRefresh,
                activeThumbColor: AppColors.primary,
                onChanged: onAutoRefreshChanged,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricPill(label: 'Total', value: '$total'),
              _MetricPill(label: 'Actifs', value: '$active'),
              _MetricPill(label: 'Anciens', value: '$old'),
              _MetricPill(label: 'Inactifs', value: '$inactive'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.controller,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  final TextEditingController controller;
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            controller: controller,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Rechercher un capteur...',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'Tous',
                  value: 'all',
                  selectedValue: selectedFilter,
                  onSelected: onFilterChanged,
                ),
                _FilterChip(
                  label: 'Station meteo',
                  value: 'weather_station',
                  selectedValue: selectedFilter,
                  onSelected: onFilterChanged,
                ),
                _FilterChip(
                  label: 'Pyranometre',
                  value: 'pyranometer',
                  selectedValue: selectedFilter,
                  onSelected: onFilterChanged,
                ),
                _FilterChip(
                  label: "Compteur d'eau",
                  value: 'water_meter',
                  selectedValue: selectedFilter,
                  onSelected: onFilterChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  const _SensorCard({required this.sensor, required this.onTap});

  final PdgSensor sensor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RoundIcon(
                icon: _categoryIcon(sensor.category),
                color: _categoryColor(sensor.category),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sensor.name,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sensor.type,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(icon: Icons.tag_rounded, label: 'ID ${sensor.id}'),
              _InfoChip(
                icon: Icons.agriculture_outlined,
                label: sensor.farmName,
              ),
              _InfoChip(
                icon: Icons.analytics_outlined,
                label: '${sensor.readingsCount} mesure(s)',
              ),
              _InfoChip(
                icon: Icons.access_time_rounded,
                label: _formatDateTime(sensor.latestTimestamp),
              ),
              _StatusChip(status: sensor.status),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.reading, required this.onHistory});

  final PdgReading reading;
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoundIcon(
            icon: reading.chartKind == 'bar'
                ? Icons.bar_chart_rounded
                : Icons.show_chart_rounded,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reading.label,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${reading.type} - ${_formatDateTime(reading.timestamp)}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${formatNumber(reading.value, decimals: 2)} ${reading.unit}',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onHistory,
            icon: const Icon(Icons.timeline_rounded),
            label: const Text('Historique'),
          ),
        ],
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.selected, required this.onChanged});

  final SensorPeriod selected;
  final ValueChanged<SensorPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: SensorPeriod.values.map((period) {
        final selectedChip = selected == period;
        return ChoiceChip(
          label: Text(sensorPeriodLabel(period)),
          selected: selectedChip,
          selectedColor: AppColors.primaryLight,
          labelStyle: TextStyle(
            color: selectedChip ? AppColors.primaryDark : AppColors.muted,
            fontWeight: FontWeight.w800,
          ),
          onSelected: (_) => onChanged(period),
        );
      }).toList(),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, required this.unit});

  final PdgHistoryStats stats;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Min', stats.min),
      ('Max', stats.max),
      ('Moyenne', stats.average),
      ('Derniere', stats.latest),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(title: 'Statistiques de la periode'),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width < 520 ? 2 : 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.65,
          children: [
            ...items.map(
              (item) => _StatCard(
                label: item.$1,
                value: '${formatNumber(item.$2, decimals: 2)} $unit',
              ),
            ),
            _StatCard(label: 'Enregistrements', value: '${stats.count}'),
            _StatCard(
              label: 'Premiere date',
              value: _formatDateTime(stats.firstTimestamp),
            ),
            _StatCard(
              label: 'Derniere date',
              value: _formatDateTime(stats.lastTimestamp),
            ),
          ],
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
    if (values.isEmpty) {
      return const _MessageCard(
        icon: Icons.timeline_outlined,
        title: 'Aucune donnee',
        message: 'Aucune valeur a afficher sur le graphique.',
      );
    }

    return AgriCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(title: 'Graphique historique'),
          const SizedBox(height: 12),
          SizedBox(
            height: 310,
            child: chartKind == 'bar' ? _buildBarChart() : _buildLineChart(),
          ),
        ],
      ),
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
                    fontWeight: FontWeight.w800,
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
            barWidth: 3,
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
                  fontWeight: FontWeight.w800,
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
                  color: AppColors.info,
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
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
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

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.value,
    required this.selectedValue,
    required this.onSelected,
  });

  final String label;
  final String value;
  final String selectedValue;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = value == selectedValue;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.primaryLight,
        labelStyle: TextStyle(
          color: selected ? AppColors.primaryDark : AppColors.muted,
          fontWeight: FontWeight.w800,
        ),
        onSelected: (_) => onSelected(value),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primaryDark),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final PdgSensorStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status.code) {
      'active' => AppColors.success,
      'old' => AppColors.warning,
      _ => AppColors.error,
    };
    final background = switch (status.code) {
      'active' => AppColors.successLight,
      'old' => AppColors.warningLight,
      _ => AppColors.errorLight,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 9, color: color),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, this.color = AppColors.primary});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.disabled),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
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

Color _categoryColor(String category) {
  return switch (category) {
    'weather_station' => AppColors.info,
    'pyranometer' => AppColors.wheat,
    'water_meter' => AppColors.sky,
    _ => AppColors.primary,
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
