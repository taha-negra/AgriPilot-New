import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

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
import '../widgets/profile_icon_button.dart';
import 'profile_screen.dart';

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

class _WeatherScreenState extends State<WeatherScreen> {
  final _api = HomeApi();

  bool _isLoading = true;
  String? _error;
  _CurrentWeather? _current;
  List<_HourlyWeather> _forecasts = const [];
  List<WeatherAlert> _alerts = const [];
  late AppUser _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      var latest = await _api.latestWeather(widget.exploitation.id);
      latest ??= await _api.importWeather(widget.exploitation.id);
      var forecastRows = await _api.forecasts(widget.exploitation.id);
      if (forecastRows.isEmpty) {
        await _api.importWeather(widget.exploitation.id);
        forecastRows = await _api.forecasts(widget.exploitation.id);
      }
      final alerts = await _loadAlertsSafely();

      if (!mounted) return;
      setState(() {
        _current = latest == null ? null : _CurrentWeather.fromJson(latest);
        _forecasts = forecastRows.map(_HourlyWeather.fromJson).toList();
        _alerts = alerts;
        _isLoading = false;
      });
    } on HomeApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger la météo';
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
    final grouped = <DateTime, List<_HourlyWeather>>{};
    for (final row in _forecasts) {
      final key = DateTime(
        row.dateTime.year,
        row.dateTime.month,
        row.dateTime.day,
      );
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

  Future<void> _openProfile() async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updatedUser == null || !mounted) return;
    setState(() => _currentUser = updatedUser);
  }

  @override
  Widget build(BuildContext context) {
    final todayRows = _todayRows;
    final dailyForecasts = _dailyForecasts;
    final details = _details;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: canPop
                            ? IconButton(
                                tooltip: 'Retour',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: AppColors.primaryDark,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const Expanded(
                        child: Text(
                          'Météo',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 92,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: 'Actualiser',
                              onPressed: _loadWeather,
                              icon: const Icon(
                                Icons.refresh,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Profil',
                              onPressed: _openProfile,
                              icon: const Icon(
                                Icons.account_circle_outlined,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadWeather,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                      children: [
                        if (_isLoading)
                          const SizedBox(
                            height: 520,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 14),
                                  Text(
                                    'Chargement...',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (_error != null)
                          WeatherError(message: _error!, onRetry: _loadWeather)
                        else ...[
                          if (_current != null) ...[
                            _CurrentSituationBanner(current: _current!),
                            const SizedBox(height: 14),
                          ],
                          _WeatherAlertsCard(alerts: _alerts),
                          const SizedBox(height: 18),
                          _TodayForecastCard(
                            date: _current?.measuredAt ?? DateTime.now(),
                            rows: todayRows,
                            onTap: _openTodayList,
                          ),
                          const SizedBox(height: 18),
                          _ForecastDaysCard(
                            days: dailyForecasts,
                            onTap: _openForecastList,
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Détails',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _DetailsGrid(details: details),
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
                    color: AppColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                formatShortDate(date),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          if (visibleRows.isEmpty)
            const EmptyWeatherText(text: 'Aucune prévision horaire disponible')
          else
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: visibleRows.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final row = visibleRows[index];
                  return _HourTile(
                    row: row,
                    highlighted: row.dateTime.hour == highlightedHour,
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
    final locationName = current.locationName ?? 'Localisation non disponible';
    final temperature = current.temperature;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          AgriWeatherIcon(
            code: current.code,
            dateTime: current.measuredAt,
            isDay: current.isDay,
            size: 46,
          ),
          const SizedBox(width: 11),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  locationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Text(
            temperature == null ? '--°' : '${temperature.round()}°',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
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
                    color: AppColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Icon(Icons.warning_amber_rounded, color: AppColors.primaryDark),
            ],
          ),
          const SizedBox(height: 10),
          if (alerts.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(12),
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
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_alertIcon(alert), color: color, size: 20),
          ),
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
                    fontWeight: FontWeight.w900,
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
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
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
                    color: AppColors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Icon(Icons.calendar_month_outlined, color: AppColors.primaryDark),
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

  @override
  Widget build(BuildContext context) {
    final items = [
      if (details.maxTemperature != null)
        _DetailItem(
          icon: Icons.device_thermostat_outlined,
          value: '${details.maxTemperature!.round()}°C',
          label: 'Temp. max',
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
          label: 'Temp. min',
        ),
      if (details.precipitation != null)
        _DetailItem(
          icon: Icons.cloudy_snowing,
          value: '${details.precipitation!.toStringAsFixed(1)} mm',
          label: 'Précipitation',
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
          value: '${details.humidity!.toStringAsFixed(0)}%',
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
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: Navigator.of(context).maybePop,
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 48, child: ProfileIconButton(user: user)),
                    ],
                  ),
                ),
                Expanded(
                  child: sortedRows.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune donnée disponible',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                          children: [
                            if (grouped)
                              for (final entry in groups.entries) ...[
                                WeatherGroupTitle(date: entry.key),
                                for (final row in entry.value)
                                  _ForecastHourRow(row: row),
                                const SizedBox(height: 8),
                              ]
                            else
                              for (final row in sortedRows)
                                _ForecastHourRow(row: row),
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

class _ForecastDaysScreen extends StatelessWidget {
  const _ForecastDaysScreen({required this.days, required this.user});

  final List<_DayForecast> days;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final visibleDays = days.skip(1).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: Navigator.of(context).maybePop,
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const Expanded(
                        child: Column(
                          children: [
                            Text(
                              'Previsions',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.text,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Choisir une journée',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 48, child: ProfileIconButton(user: user)),
                    ],
                  ),
                ),
                Expanded(
                  child: visibleDays.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune prévision disponible',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                          itemCount: visibleDays.length,
                          itemBuilder: (context, index) {
                            final day = visibleDays[index];
                            return _ForecastDayButton(
                              day: day,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => _WeatherRowsScreen(
                                      title:
                                          '${formatDayName(day.date)} ${formatShortDate(day.date)}',
                                      subtitle: 'Prévisions heure par heure',
                                      rows: day.rows,
                                      grouped: false,
                                      user: user,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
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

class _WeatherPanel extends StatelessWidget {
  const _WeatherPanel({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 5,
      shadowColor: AppColors.primaryDark.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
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
      width: 76,
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primaryLight : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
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
              fontSize: 13,
              fontWeight: FontWeight.w800,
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          Text(
            _hourLabel(row.dateTime),
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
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
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  _weatherSituation(day.code),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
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
              fontSize: 12,
              fontWeight: FontWeight.w800,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5ECEA)),
            ),
            child: Row(
              children: [
                AgriWeatherIcon(code: day.code, size: 42, compact: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDayName(day.date),
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        formatShortDate(day.date),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _weatherSituation(day.code),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatTemperatureRange(
                    day.maxTemperature,
                    day.minTemperature,
                  ),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.primary,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
        Icon(icon, color: const Color(0xFF4A8FE7), size: 30),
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
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFB6BBC4),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ForecastHourRow extends StatelessWidget {
  const _ForecastHourRow({required this.row});

  final _HourlyWeather row;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      _weatherSituation(row.code, dateTime: row.dateTime, isDay: row.isDay),
      if (row.temperature != null) '${row.temperature!.toStringAsFixed(0)}°C',
      if (row.humidity != null) '${row.humidity!.toStringAsFixed(0)}% hum.',
      if (row.windSpeed != null) '${row.windSpeed!.toStringAsFixed(0)} km/h',
      if (row.precipitationProbability != null)
        '${row.precipitationProbability!.toStringAsFixed(0)}% pluie',
      if (row.precipitation != null)
        '${row.precipitation!.toStringAsFixed(1)} mm',
      if (row.pressure != null) '${row.pressure!.toStringAsFixed(0)} hPa',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          AgriWeatherIcon(
            code: row.code,
            dateTime: row.dateTime,
            isDay: row.isDay,
            size: 40,
            compact: true,
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 50,
            child: Text(
              _hourLabel(row.dateTime),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 3,
              children: [
                for (final part in parts)
                  Text(
                    part,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// _GroupTitle, _WeatherError, _EmptyWeatherText extraits dans lib/widgets/weather/
// dans le cadre du Tier 2 (modularisation des ecrans Flutter).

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

String _hourLabel(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}.00';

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
