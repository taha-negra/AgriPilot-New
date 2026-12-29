import 'dart:async';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_figures.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_skeleton.dart';
import '../models/app_user.dart';
import '../models/weather_alert.dart';

import '../services/exploitation_api.dart';
import '../services/home_api.dart';
import '../theme/app_colors.dart';

import '../widgets/weather/agri_weather_icon.dart';
import '../widgets/weather/empty_weather_text.dart';
import '../widgets/weather/weather_error.dart';
import '../widgets/weather/weather_format.dart';
import '../widgets/weather/weather_group_title.dart';
import '../theme/app_fonts.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_panel.dart';
import '../widgets/live_server_data.dart';
import '../widgets/agri_fade.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({
    super.key,
    required this.user,
    required this.exploitation,
  });

  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> with LiveServerData {
  final _api = HomeApi();

  bool _isLoading = true;
  String? _error;
  _CurrentWeather? _current;
  List<_HourlyWeather> _forecasts = const [];
  List<WeatherAlert> _alerts = const [];
  late AppUser _currentUser;

  @override
  List<String> get serverData => const ['/meteo/exploitation/'];

  @override
  Future<void> reloadQuietly() => _loadWeather();

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    setState(() {
      _isLoading = _current == null && _forecasts.isEmpty;
      _error = null;
    });

    try {
      final farmId = widget.exploitation.id;
      var (latest, forecastRows, alerts) = await (
        _api.latestWeather(farmId),
        _api.forecasts(farmId),
        _loadAlertsSafely(),
      ).wait;
      if (latest == null || forecastRows.isEmpty) {
        latest = await _api.importWeather(farmId) ?? latest;
        forecastRows = await _api.forecasts(farmId);
        alerts = await _loadAlertsSafely();
      }

      if (!mounted) return;
      setState(() {
        _current = latest == null ? null : _CurrentWeather.fromJson(latest);
        _forecasts = forecastRows.map(_HourlyWeather.fromJson).toList();
        _alerts = alerts;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      // Les lectures parties ensemble réunissent leurs erreurs.
      final cause = error is ParallelWaitError
          ? (error.errors as (AsyncError?, AsyncError?, AsyncError?)).$1?.error
          : error;
      setState(() {
        _error = cause is HomeApiException
            ? cause.message
            : 'Impossible de charger la météo';
        _isLoading = false;
      });
    }
  }

  Future<List<WeatherAlert>> _loadAlertsSafely() async {
    try {
      return await _api.weatherAlerts(widget.exploitation.id);
    } catch (_) {
      return const [];
    }
  }

  List<_HourlyWeather> get _todayRows {
    final reference = _current?.measuredAt ?? DateTime.now();
    return _forecasts
        .where((row) => _sameDay(row.dateTime, reference))
        .toList();
  }

  List<_DayForecast> get _dailyForecasts {
    final today = DateUtils.dateOnly(DateTime.now());
    final grouped = <DateTime, List<_HourlyWeather>>{};
    for (final row in _forecasts) {
      final key = DateUtils.dateOnly(row.dateTime);
      if (key.isBefore(today)) continue;
      grouped.putIfAbsent(key, () => []).add(row);
    }

    return grouped.entries.map((entry) {
      final rows = entry.value;
      rows.sort((a, b) => a.dateTime.compareTo(b.dateTime));
      final temperatures = rows.map((row) => row.temperature).whereType<num>();
      final codes = rows.map((row) => row.code).whereType<int>().toList();
      final dayCode = codes.isEmpty ? null : codes[codes.length ~/ 2];
      return _DayForecast(
        date: entry.key,
        minTemperature: temperatures.isEmpty
            ? null
            : temperatures.reduce(math.min),
        maxTemperature: temperatures.isEmpty
            ? null
            : temperatures.reduce(math.max),
        code: dayCode,
        rows: rows,
      );
    }).toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  _TodayDetails get _details {
    final current = _current;
    final rows = _todayRows;
    final temperatures = rows
        .map((row) => row.temperature)
        .whereType<num>()
        .toList();
    final winds = rows.map((row) => row.windSpeed).whereType<num>().toList();
    final precipitations = rows
        .map((row) => row.precipitation)
        .whereType<num>()
        .toList();
    final humidities = rows
        .map((row) => row.humidity)
        .whereType<num>()
        .toList();
    final pressures = [
      if (current?.pressure != null) current!.pressure!,
      ...rows.map((row) => row.pressure).whereType<num>(),
    ];

    return _TodayDetails(
      maxTemperature: temperatures.isEmpty
          ? current?.temperature
          : temperatures.reduce(math.max),
      minTemperature: temperatures.isEmpty
          ? current?.temperature
          : temperatures.reduce(math.min),
      windSpeed: winds.isEmpty ? current?.windSpeed : winds.reduce(math.max),
      precipitation: precipitations.isEmpty
          ? current?.precipitation
          : precipitations.fold<num>(0, (total, value) => total + value),
      humidity: humidities.isEmpty
          ? current?.humidity
          : (humidities.fold<num>(0, (total, value) => total + value) /
                humidities.length),
      pressure: pressures.isEmpty
          ? null
          : (pressures.fold<num>(0, (total, value) => total + value) /
                pressures.length),
    );
  }

  void _openTodayList() {
    final rows = _todayRows;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _WeatherRowsScreen(
          title: "Aujourd’hui",
          subtitle: 'Toutes les prévisions horaires',
          rows: rows,
          grouped: false,
          user: _currentUser,
        ),
      ),
    );
  }

  void _openForecastList() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            _ForecastDaysScreen(days: _dailyForecasts, user: _currentUser),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todayRows = _todayRows;
    final dailyForecasts = _dailyForecasts;
    final details = _details;

    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Météo',
              actions: [
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _loadWeather,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadWeather,
                child: ListView(
                  padding: AppSpacing.page,
                  children: [
                    AgriFade.list(
                      step: _isLoading,
                      children: [
                        if (_isLoading)
                          const _WeatherLoading()
                        else if (_error != null)
                          WeatherError(message: _error!, onRetry: _loadWeather)
                        else ...[
                          if (_current != null) ...[
                            _CurrentSituationBanner(current: _current!),
                            const SizedBox(height: 14),
                          ],
                          _WeatherAlertsCard(alerts: _alerts),
                          const SizedBox(height: 14),
                          _TodayForecastCard(
                            date: _current?.measuredAt ?? DateTime.now(),
                            rows: todayRows,
                            onTap: _openTodayList,
                          ),
                          const SizedBox(height: 14),
                          _ForecastDaysCard(
                            days: dailyForecasts,
                            onTap: _openForecastList,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Mesures du jour',
                            style: AppTextStyles.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          _DetailsGrid(details: details),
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
}

class _TodayForecastCard extends StatelessWidget {
  const _TodayForecastCard({
    required this.date,
    required this.rows,
    required this.onTap,
  });

  final DateTime date;
  final List<_HourlyWeather> rows;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcomingRows = rows
        .where((row) => row.dateTime.hour >= now.hour)
        .take(8)
        .toList();
    final visibleRows = upcomingRows.isNotEmpty
        ? upcomingRows
        : rows.take(8).toList();
    final highlightedHour = now.hour;
    final scaler = MediaQuery.textScalerOf(context);

    return _WeatherPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Aujourd’hui",
                  style: TextStyle(
                    fontFamily: AppFonts.family,
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                formatShortDate(date),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          if (visibleRows.isEmpty)
            const EmptyWeatherText(text: 'Aucune prévision horaire disponible')
          else
            SizedBox(
              // Les textes agrandis gardent leur place.
              height: 68 + math.max(60.0, scaler.scale(60)),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final count = visibleRows.length;
                  // Les heures remplissent la ligne, ou défilent si elle est
                  // trop courte.
                  final width = math.max(
                    math.max(76.0, scaler.scale(76)),
                    (constraints.maxWidth - gap * (count - 1)) / count,
                  );
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: count,
                    separatorBuilder: (_, _) => const SizedBox(width: gap),
                    itemBuilder: (context, index) {
                      final row = visibleRows[index];
                      return SizedBox(
                        width: width,
                        child: _HourTile(
                          row: row,
                          highlighted: row.dateTime.hour == highlightedHour,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _CurrentSituationBanner extends StatelessWidget {
  const _CurrentSituationBanner({required this.current});

  final _CurrentWeather current;

  @override
  Widget build(BuildContext context) {
    final temperature = current.temperature;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(
            temperature == null ? '--°' : '${temperature.round()}°',
            style: AppTextStyles.figure.copyWith(fontSize: 48, height: 1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _weatherSituation(
                    current.code,
                    dateTime: current.measuredAt,
                    isDay: current.isDay,
                  ),
                  style: AppTextStyles.headlineSmall,
                ),
                Text(
                  current.locationName ?? 'Localisation non disponible',
                  style: AppTextStyles.bodyMedium,
                ),
              ],
            ),
          ),
          AgriWeatherIcon(
            code: current.code,
            dateTime: current.measuredAt,
            isDay: current.isDay,
            size: 68,
          ),
        ],
      ),
    );
  }
}

class _WeatherAlertsCard extends StatelessWidget {
  const _WeatherAlertsCard({required this.alerts});

  final List<WeatherAlert> alerts;

  @override
  Widget build(BuildContext context) {
    return _WeatherPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Expanded(
                child: Text(
                  'Alertes agricoles',
                  style: TextStyle(
                    fontFamily: AppFonts.family,
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (alerts.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.22),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_outline, color: AppColors.success),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Aucune alerte météo agricole majeure pour le moment.',
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final alert in alerts.take(4)) ...[
              _WeatherAlertTile(alert: alert),
              if (alert != alerts.take(4).last) const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _WeatherAlertTile extends StatelessWidget {
  const _WeatherAlertTile({required this.alert});

  final WeatherAlert alert;

  @override
  Widget build(BuildContext context) {
    final color = _alertColor(alert);
    final background = alert.isDanger
        ? AppColors.errorLight
        : alert.isWarning
        ? AppColors.warningLight
        : AppColors.infoLight;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_alertIcon(alert), color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (alert.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    alert.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.25,
                    ),
                  ),
                ],
                if (alert.agriculturalAdvice.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    alert.agriculturalAdvice,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastDaysCard extends StatelessWidget {
  const _ForecastDaysCard({required this.days, required this.onTap});

  final List<_DayForecast> days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visibleDays = days.skip(1).take(5).toList();

    return _WeatherPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Expanded(
                child: Text(
                  'Prévisions',
                  style: TextStyle(
                    fontFamily: AppFonts.family,
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
            ],
          ),
          const SizedBox(height: 10),
          if (visibleDays.isEmpty)
            const EmptyWeatherText(text: 'Aucune prévision disponible')
          else
            for (final day in visibleDays) _DayForecastRow(day: day),
        ],
      ),
    );
  }
}

class _DetailsGrid extends StatelessWidget {
  const _DetailsGrid({required this.details});

  final _TodayDetails details;

  /// Les mêmes mesures, par paires qui se répondent.
  Widget _onPhone() {
    final figures = [
      if (details.maxTemperature case final value?)
        AgriFigure(label: 'Maximum', value: '${value.round()} °C'),
      if (details.minTemperature case final value?)
        AgriFigure(label: 'Minimum', value: '${value.round()} °C'),
      if (details.windSpeed case final value?)
        AgriFigure(label: 'Vent', value: '${value.round()} km/h'),
      if (details.precipitation case final value?)
        AgriFigure(label: 'Pluie', value: '${formatNumber(value)} mm'),
      if (details.pressure case final value?)
        AgriFigure(label: 'Pression', value: '${value.round()} hPa'),
      if (details.humidity case final value?)
        AgriFigure(label: 'Humidité', value: '${value.round()} %'),
    ];
    if (figures.isEmpty) {
      return const EmptyWeatherText(text: 'Détails météo indisponibles');
    }
    return AgriFigures(figures);
  }

  @override
  Widget build(BuildContext context) {
    if (AppSpacing.isPhone(context)) return _onPhone();
    final items = [
      if (details.maxTemperature != null)
        _DetailItem(
          icon: Icons.device_thermostat_outlined,
          value: '${details.maxTemperature!.round()}°C',
          label: 'Maximum',
        ),
      if (details.windSpeed != null)
        _DetailItem(
          icon: Icons.air,
          value: '${details.windSpeed!.toStringAsFixed(0)} km/h',
          label: 'Vent',
        ),
      if (details.minTemperature != null)
        _DetailItem(
          icon: Icons.device_thermostat,
          value: '${details.minTemperature!.round()}°C',
          label: 'Minimum',
        ),
      if (details.precipitation != null)
        _DetailItem(
          icon: Icons.cloudy_snowing,
          value:
              '${details.precipitation!.toStringAsFixed(1).replaceAll('.', ',')} mm',
          label: 'Pluie',
        ),
      if (details.pressure != null)
        _DetailItem(
          icon: Icons.speed_outlined,
          value: '${details.pressure!.toStringAsFixed(0)} hPa',
          label: 'Pression',
        ),
      if (details.humidity != null)
        _DetailItem(
          icon: Icons.water_drop_outlined,
          value: '${details.humidity!.toStringAsFixed(0)} %',
          label: 'Humidité',
        ),
    ];

    if (items.isEmpty) {
      return const EmptyWeatherText(text: 'Détails météo indisponibles');
    }

    return Wrap(
      spacing: 18,
      runSpacing: 18,
      children: [for (final item in items) SizedBox(width: 156, child: item)],
    );
  }
}

class _WeatherRowsScreen extends StatelessWidget {
  const _WeatherRowsScreen({
    required this.title,
    required this.subtitle,
    required this.rows,
    required this.grouped,
    required this.user,
  });

  final String title;
  final String subtitle;
  final List<_HourlyWeather> rows;
  final bool grouped;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final sortedRows = List<_HourlyWeather>.from(rows)
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final groups = <DateTime, List<_HourlyWeather>>{};
    for (final row in sortedRows) {
      final key = DateTime(
        row.dateTime.year,
        row.dateTime.month,
        row.dateTime.day,
      );
      groups.putIfAbsent(key, () => []).add(row);
    }

    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: title, subtitle: subtitle),
            Expanded(
              child: sortedRows.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune donnée disponible',
                        style: TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : ListView(
                      padding: AppSpacing.page,
                      children: [
                        for (final entry in groups.entries) ...[
                          if (grouped) WeatherGroupTitle(date: entry.key),
                          AgriPanel(
                            children: [
                              for (final row in entry.value)
                                _ForecastHourRow(row: row),
                            ],
                          ),
                          const SizedBox(height: 14),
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

class _ForecastDaysScreen extends StatelessWidget {
  const _ForecastDaysScreen({required this.days, required this.user});

  final List<_DayForecast> days;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final visibleDays = days.skip(1).toList();

    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: 'Prévisions'),
            Expanded(
              child: visibleDays.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune prévision disponible',
                        style: TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : ListView(
                      padding: AppSpacing.page,
                      children: [
                        AgriPanel(
                          dividerIndent: 76,
                          children: [
                            for (final day in visibleDays)
                              _ForecastDayButton(
                                day: day,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => _WeatherRowsScreen(
                                      title: dayLabel(day.date),
                                      subtitle: 'Prévisions heure par heure',
                                      rows: day.rows,
                                      grouped: false,
                                      user: user,
                                    ),
                                  ),
                                ),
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

class _WeatherPanel extends StatelessWidget {
  const _WeatherPanel({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
          child: child,
        ),
      ),
    );
  }
}

class _HourTile extends StatelessWidget {
  const _HourTile({required this.row, required this.highlighted});

  final _HourlyWeather row;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primaryLight : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlighted ? AppColors.primaryMedium : Colors.transparent,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            row.temperature == null ? '--°C' : '${row.temperature!.round()}°C',
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
          AgriWeatherIcon(
            code: row.code,
            dateTime: row.dateTime,
            isDay: row.isDay,
            size: 34,
            compact: true,
          ),
          Text(
            _weatherSituation(
              row.code,
              dateTime: row.dateTime,
              isDay: row.isDay,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.15,
            ),
          ),
          Text(
            _hourLabel(row.dateTime),
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayForecastRow extends StatelessWidget {
  const _DayForecastRow({required this.day});

  final _DayForecast day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDayName(day.date),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _weatherSituation(day.code),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          AgriWeatherIcon(code: day.code, size: 34, compact: true),
          const SizedBox(width: 26),
          Text(
            formatTemperatureRange(day.maxTemperature, day.minTemperature),
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastDayButton extends StatelessWidget {
  const _ForecastDayButton({required this.day, required this.onTap});

  final _DayForecast day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(
          children: [
            AgriWeatherIcon(code: day.code, size: 46, compact: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dayLabel(day.date), style: AppTextStyles.titleMedium),
                  Text(
                    _weatherSituation(day.code),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _degrees(day.maxTemperature),
              style: AppTextStyles.figure.copyWith(fontSize: 18),
            ),
            SizedBox(
              width: 38,
              child: Text(
                _degrees(day.minTemperature),
                textAlign: TextAlign.end,
                style: AppTextStyles.figure.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: AppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

String _degrees(num? value) => value == null ? '–' : '${value.round()}°';

class _DetailItem extends StatelessWidget {
  const _DetailItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.info, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// _GroupTitle, _WeatherError, _EmptyWeatherText extraits dans lib/widgets/weather/
// dans le cadre du Tier 2 (modularisation des ecrans Flutter).

class _ForecastHourRow extends StatelessWidget {
  const _ForecastHourRow({required this.row});

  final _HourlyWeather row;

  @override
  Widget build(BuildContext context) {
    final rainChance = row.precipitationProbability;
    final details = [
      if (row.windSpeed != null)
        'vent\u00a0${row.windSpeed!.round()}\u00a0km/h',
      if (row.precipitation != null && row.precipitation! > 0)
        'pluie\u00a0${formatNumber(row.precipitation)}\u00a0mm'
      else if (rainChance != null && rainChance.round() > 0)
        'risque de pluie\u00a0${rainChance.round()}\u00a0%',
      if (row.humidity != null) 'humidité\u00a0${row.humidity!.round()}\u00a0%',
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              _hourLabel(row.dateTime),
              style: AppTextStyles.titleSmall,
            ),
          ),
          AgriWeatherIcon(
            code: row.code,
            dateTime: row.dateTime,
            isDay: row.isDay,
            size: 40,
            compact: true,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _weatherSituation(
                    row.code,
                    dateTime: row.dateTime,
                    isDay: row.isDay,
                  ),
                  style: AppTextStyles.titleSmall,
                ),
                if (details.isNotEmpty)
                  Text(
                    '${details[0].toUpperCase()}${details.substring(1)}',
                    style: AppTextStyles.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _degrees(row.temperature),
            style: AppTextStyles.figure.copyWith(fontSize: 18),
          ),
        ],
      ),
    );
  }
}

class _CurrentWeather {
  const _CurrentWeather({
    required this.temperature,
    required this.humidity,
    required this.precipitation,
    required this.windSpeed,
    required this.code,
    required this.measuredAt,
    required this.pressure,
    required this.locationName,
    required this.isDay,
  });

  final num? temperature;
  final num? humidity;
  final num? precipitation;
  final num? windSpeed;
  final int? code;
  final DateTime? measuredAt;
  final num? pressure;
  final String? locationName;
  final bool? isDay;

  factory _CurrentWeather.fromJson(Map<String, dynamic> json) {
    final payload = _payloadMap(json['payload']);
    final measuredAt =
        DateTime.tryParse('${payload['time'] ?? ''}') ??
        DateTime.tryParse('${json['date_mesure'] ?? ''}');
    return _CurrentWeather(
      temperature: _num(json['temperature']),
      humidity: _num(json['humidite']),
      precipitation: _num(json['precipitation']),
      windSpeed: _num(json['vitesse_vent']),
      code: int.tryParse('${json['code_meteo'] ?? ''}'),
      measuredAt: measuredAt,
      pressure: _num(payload['surface_pressure']),
      locationName: _optionalText(json['nom_lieu'] ?? json['location_name']),
      isDay: _daylightValue(json['is_day'] ?? payload['is_day']),
    );
  }
}

class _HourlyWeather {
  const _HourlyWeather({
    required this.dateTime,
    required this.temperature,
    required this.humidity,
    required this.precipitationProbability,
    required this.precipitation,
    required this.windSpeed,
    required this.code,
    required this.pressure,
    required this.isDay,
  });

  final DateTime dateTime;
  final num? temperature;
  final num? humidity;
  final num? precipitationProbability;
  final num? precipitation;
  final num? windSpeed;
  final int? code;
  final num? pressure;
  final bool? isDay;

  factory _HourlyWeather.fromJson(Map<String, dynamic> json) {
    final payload = _payloadMap(json['payload']);
    final dateTime =
        DateTime.tryParse('${payload['time'] ?? ''}') ??
        DateTime.tryParse('${json['date_prevision'] ?? ''}') ??
        DateTime.now();
    return _HourlyWeather(
      dateTime: dateTime,
      temperature: _num(json['temperature']),
      humidity: _num(json['humidite']),
      precipitationProbability: _num(json['probabilite_precipitation']),
      precipitation: _num(json['precipitation']),
      windSpeed: _num(json['vitesse_vent']),
      code: int.tryParse('${json['code_meteo'] ?? ''}'),
      pressure: _num(payload['surface_pressure']),
      isDay: _daylightValue(json['is_day'] ?? payload['is_day']),
    );
  }
}

class _DayForecast {
  const _DayForecast({
    required this.date,
    required this.minTemperature,
    required this.maxTemperature,
    required this.code,
    required this.rows,
  });

  final DateTime date;
  final num? minTemperature;
  final num? maxTemperature;
  final int? code;
  final List<_HourlyWeather> rows;
}

class _TodayDetails {
  const _TodayDetails({
    required this.maxTemperature,
    required this.minTemperature,
    required this.windSpeed,
    required this.precipitation,
    required this.pressure,
    required this.humidity,
  });

  final num? maxTemperature;
  final num? minTemperature;
  final num? windSpeed;
  final num? precipitation;
  final num? pressure;
  final num? humidity;
}

String _weatherSituation(int? code, {DateTime? dateTime, bool? isDay}) {
  if (code == null) return 'Situation indisponible';
  final daylight = _isDayWeather(dateTime, isDay);
  if (code == 0) return daylight ? 'Ensoleillé' : 'Nuit claire';
  if ([1, 2].contains(code)) {
    return daylight ? 'Peu nuageux' : 'Nuit peu nuageuse';
  }
  if (code == 3) return 'Nuageux';
  if ([45, 48].contains(code)) return 'Brouillard';
  if ([51, 53, 55, 56, 57].contains(code)) return 'Bruine';
  if ([61, 63, 65, 66, 67, 80, 81, 82].contains(code)) {
    return 'Précipitations';
  }
  if ([71, 73, 75, 77, 85, 86].contains(code)) return 'Neige';
  if ([95, 96, 99].contains(code)) return 'Orage';
  return 'Nuageux';
}

Color _alertColor(WeatherAlert alert) {
  if (alert.isDanger) return AppColors.error;
  if (alert.isWarning) return AppColors.warning;
  return AppColors.info;
}

IconData _alertIcon(WeatherAlert alert) {
  final type = alert.type.toLowerCase();
  if (type.contains('vent')) return Icons.air_rounded;
  if (type.contains('pluie')) return Icons.water_drop_outlined;
  if (type.contains('chaleur')) return Icons.thermostat_rounded;
  if (type.contains('froid') || type.contains('gel')) {
    return Icons.ac_unit_rounded;
  }
  if (type.contains('sanitaire')) return Icons.health_and_safety_outlined;
  return Icons.warning_amber_rounded;
}

bool _isDayWeather(DateTime? dateTime, bool? explicitIsDay) {
  if (explicitIsDay != null) return explicitIsDay;
  final localDate = dateTime?.toLocal();
  if (localDate == null) return true;
  return localDate.hour >= 6 && localDate.hour < 20;
}

bool? _daylightValue(dynamic value) {
  if (value is bool) return value;
  if (value is num) {
    if (value == 1) return true;
    if (value == 0) return false;
  }

  final text = '${value ?? ''}'.trim().toLowerCase();
  if (text == '1' || text == 'true' || text == 'day' || text == 'jour') {
    return true;
  }
  if (text == '0' || text == 'false' || text == 'night' || text == 'nuit') {
    return false;
  }
  return null;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _hourLabel(DateTime date) => '${date.hour} h';

// formatShortDate, formatDayName, formatTemperatureRange
// sont maintenant dans lib/widgets/weather/weather_format.dart.

num? _num(dynamic value) {
  if (value is num) return value;
  return num.tryParse('${value ?? ''}');
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

Map<String, dynamic> _payloadMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
  return <String, dynamic>{};
}

class _WeatherLoading extends StatelessWidget {
  const _WeatherLoading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 16),
        AgriSkeleton(height: 150),
        SizedBox(height: 16),
        AgriSkeleton(height: 170),
        SizedBox(height: 16),
        AgriListSkeleton(rows: 5),
      ],
    );
  }
}
