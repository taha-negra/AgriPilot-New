import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../models/weather_alert.dart';
import '../navigation/app_modules.dart';
import '../navigation/app_shell.dart';
import '../services/economic_margin_api.dart';
import '../services/exploitation_api.dart';
import '../services/home_api.dart';
import '../services/parcelle_api.dart';
import '../state/parcel_shape_book.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../utils/sky_label.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_columns.dart';
import '../widgets/agri_data_table.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_section_header.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/agri_status_badge.dart';
import '../widgets/agri_task_row.dart';
import '../widgets/home/empty_parcels_card.dart';
import '../widgets/home/farm_satellite_map.dart';
import '../widgets/home/home_error.dart';
import '../widgets/parcel_plan/farm_plan_parcel.dart';
import '../widgets/parcel_plan/parcel_thumbnail.dart';
import '../widgets/search_field.dart';
import '../widgets/task_status.dart';
import '../widgets/weather/agri_weather_icon.dart';
import 'add_parcels_screen.dart';
import 'parcel_details_screen.dart';
import 'planning_screen.dart';
import 'planned_operation_actions.dart';
import '../widgets/live_server_data.dart';
import '../services/page_preloader.dart';
import '../widgets/agri_fade.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.showOnboardingCompleteMessage = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool showOnboardingCompleteMessage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with LiveServerData {
  final _homeApi = HomeApi();
  final _parcelleApi = ParcelleApi();
  final _marginApi = EconomicMarginApi();
  final _mapController = MapController();
  final _parcelSearchController = TextEditingController();
  final _scrollController = ScrollController();

  AppUser get _currentUser => widget.user;
  Listenable? _returns;
  bool _isLoading = true;
  bool _hasPreloaded = false;
  String? _error;
  String? _weatherError;
  _WeatherSnapshot? _weather;
  List<WeatherAlert> _weatherAlerts = const [];
  int _selectedWeatherAlertIndex = 0;
  List<_HomeParcel> _parcels = const [];
  List<_HomePlannedOperation> _plannedOperations = const [];

  /// Marge de chaque parcelle, pour la carte. Vide tant qu'elle est inconnue.
  Map<int, double> _margins = const {};
  int _selectedMapParcelIndex = 0;
  String _parcelSearchQuery = '';

  @override
  List<String> get serverData => const [
    '/parcelles/exploitation/',
    '/plans/exploitation/',
    '/meteo/exploitation/',
  ];

  @override
  Future<void> reloadQuietly() =>
      _loadHome(quiet: !_isLoading && _error == null);

  @override
  void initState() {
    super.initState();
    _loadHome();
    if (widget.showOnboardingCompleteMessage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AgriSnackBar.show(
          context,
          'Votre inscription est complète. Bienvenue dans ENA-AgriPilot.',
          type: AgriSnackType.success,
        );
      });
    }
  }

  @override
  void dispose() {
    _returns?.removeListener(_refresh);
    _parcelSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final returns = AppShell.maybeOf(context)?.returns;
    if (returns == _returns) return;
    _returns?.removeListener(_refresh);
    _returns = returns?..addListener(_refresh);
  }

  /// Au retour d'une autre page, les données sont relues sans vider l'écran.
  void _refresh() => _loadHome(quiet: !_isLoading && _error == null);

  Future<void> _loadHome({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _isLoading = true;
        _error = null;
        _weatherError = null;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        _parcelleApi.findByExploitation(widget.exploitation.id),
        _homeApi.plannedOperationsToDo(widget.exploitation.id),
        _loadWeatherSafely(),
        _loadWeatherAlertsSafely(),
      ]);

      if (!mounted) return;
      final weatherResult = results[2] as _WeatherLoadResult;
      final weatherAlerts = results[3] as List<WeatherAlert>;
      final parcels = (results[0] as List<Map<String, dynamic>>)
          .map(_HomeParcel.fromJson)
          .toList();
      ParcelShapeBook.instance.replaceWith(
        parcels.map((parcel) => parcel.farmParcel).whereType<FarmParcel>(),
      );
      setState(() {
        _parcels = parcels;
        _plannedOperations =
            (results[1] as List<Map<String, dynamic>>)
                .map(_HomePlannedOperation.fromJson)
                .toList()
              ..sort(_HomePlannedOperation.byDate);
        _weather = weatherResult.snapshot;
        _weatherError = weatherResult.error;
        _weatherAlerts = weatherAlerts;
        _selectedWeatherAlertIndex = weatherAlerts.isEmpty
            ? 0
            : _selectedWeatherAlertIndex
                  .clamp(0, weatherAlerts.length - 1)
                  .toInt();
        _isLoading = false;
      });
      final parcelIds = [
        for (final parcel in parcels) ?parcel.farmParcel?.backendId,
      ];
      unawaited(_loadMargins(parcelIds));
      if (!_hasPreloaded) {
        _hasPreloaded = true;
        unawaited(
          preloadMenuPages(
            exploitationId: widget.exploitation.id,
            parcelIds: parcelIds,
          ),
        );
      }
    } on ParcelleApiException catch (error) {
      if (!mounted || quiet) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } on HomeApiException catch (error) {
      if (!mounted || quiet) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || quiet) return;
      setState(() {
        _error = "Chargement de l'accueil impossible.";
        _isLoading = false;
      });
    }
  }

  /// Les mêmes marges que la page « Marges ». Sans elles, la carte ne les
  /// propose pas.
  Future<void> _loadMargins(List<int> parcelIds) async {
    if (parcelIds.isEmpty) return;
    try {
      final (_, rows) = await _marginApi.latestMargins(
        exploitationId: widget.exploitation.id,
        parcelId: parcelIds.length == 1 ? parcelIds.single : null,
        year: DateTime.now().year,
      );
      if (!mounted) return;
      setState(() {
        _margins = {
          for (final row in rows)
            if (row.hasActivity) row.parcelId: row.margin,
        };
      });
    } catch (error) {
      debugPrint('Marges absentes de la carte : $error');
    }
  }

  Future<_WeatherLoadResult> _loadWeatherSafely() async {
    try {
      var latest = await _homeApi.latestWeather(widget.exploitation.id);
      latest ??= await _homeApi.importWeather(widget.exploitation.id);
      return _WeatherLoadResult(
        snapshot: latest == null ? null : _WeatherSnapshot.fromJson(latest),
      );
    } catch (_) {
      return const _WeatherLoadResult(
        error: 'Météo indisponible pour le moment.',
      );
    }
  }

  Future<List<WeatherAlert>> _loadWeatherAlertsSafely() async {
    try {
      return await _homeApi.weatherAlerts(widget.exploitation.id);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _openAddParcels() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddParcelsScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
    if (mounted) await _loadHome(quiet: true);
  }

  Future<void> _openParcelDetails(_HomeParcel parcel) async {
    final farmParcel = parcel.farmParcel;
    if (farmParcel == null) {
      AgriSnackBar.show(
        context,
        "Cette parcelle n'a pas encore de géométrie GPS.",
        type: AgriSnackType.warning,
      );
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ParcelDetailsScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          parcel: farmParcel,
          neighbours: [
            for (final other in _parcels)
              if (other.farmParcel?.id != farmParcel.id) ?other.farmParcel,
          ],
          nextTask: switch (_nextTaskOf(parcel)) {
            final task? => '${task.title}, ${task.dateLabel}',
            null => null,
          },
        ),
      ),
    );
    if (changed == true && mounted) await _loadHome(quiet: true);
  }

  void _openPlanning() =>
      AppShell.maybeOf(context)?.openModule(AppModule.planning);

  late final _actions = PlannedOperationActions(
    user: _currentUser,
    exploitation: widget.exploitation,
  );

  Future<void> _realizeOperation(_HomePlannedOperation operation) async {
    if (await _actions.realize(context, operation.id) && mounted) {
      await _loadHome(quiet: true);
    }
  }

  Future<void> _modifyOperation(_HomePlannedOperation operation) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanningScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          initialParcelId: operation.parcelId,
          initialPlannedOperationId: operation.id,
        ),
      ),
    );
    if (mounted) await _loadHome(quiet: true);
  }

  Future<void> _cancelOperation(_HomePlannedOperation operation) async {
    final changed = await _actions.postponeOrRemove(
      context,
      operationId: operation.id,
      title: operation.title,
      plannedDate: operation.plannedDateValue,
    );
    if (changed && mounted) await _loadHome(quiet: true);
  }

  void _openWeather() =>
      AppShell.maybeOf(context)?.openSection(AppSection.weather);

  /// Parcelles dont le contour est connu, dans l'ordre de la carte.
  List<_HomeParcel> get _mappedParcels => [
    for (final parcel in _parcels)
      if (parcel.farmParcel != null) parcel,
  ];

  void _focusParcelOnMap(_HomeParcel parcel) {
    final index = _mappedParcels.indexOf(parcel);
    if (index < 0) return;
    _selectMapParcel(index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  void _selectMapParcel(int index) {
    final parcels = _mappedParcels;
    if (index < 0 || index >= parcels.length) return;
    setState(() => _selectedMapParcelIndex = index);
    FarmSatelliteMap.showParcel(
      _mapController,
      parcels[index].farmParcel!.points,
    );
  }

  void _selectWeatherAlert(int index) {
    if (_weatherAlerts.isEmpty) return;
    setState(() {
      _selectedWeatherAlertIndex = index
          .clamp(0, _weatherAlerts.length - 1)
          .toInt();
    });
  }

  @override
  Widget build(BuildContext context) {
    final farm = widget.exploitation.name.trim();
    final today = dayLabel(DateTime.now());
    final wide = MediaQuery.sizeOf(context).width >= AppSpacing.wideLayout;
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Accueil',
              // Sur téléphone, la date est déjà en haut de l'écran.
              subtitle: farm.isEmpty
                  ? today
                  : wide
                  ? '$farm, ${today.toLowerCase()}'
                  : farm,
              primaryAction: _isLoading || _parcels.isEmpty
                  ? null
                  : AgriPageAction(
                      label: 'Ajouter une parcelle',
                      onPressed: _openAddParcels,
                    ),
            ),
            Expanded(
              child: AgriRefresh(
                onRefresh: _loadHome,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  child: AgriFade(
                    step: _isLoading,
                    child: _isLoading
                        ? const _HomeLoading()
                        : _error != null
                        ? HomeError(message: _error!, onRetry: _loadHome)
                        : _parcels.isEmpty
                        ? EmptyParcelsCard(onAddParcels: _openAddParcels)
                        : _buildContent(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    const gap = SizedBox(height: 24);
    final tasks = _Block(
      header: AgriSectionHeader(
        title: 'À faire',
        actionLabel: 'Planification',
        onActionTap: _openPlanning,
      ),
      child: _OperationsList(
        operations: _plannedOperations,
        onRealize: _realizeOperation,
        onModify: _modifyOperation,
        onCancel: _cancelOperation,
        onPlan: _openPlanning,
      ),
    );
    final weather = _Block(
      header: AgriSectionHeader(
        title: 'Météo',
        actionLabel: 'Prévisions',
        onActionTap: _openWeather,
      ),
      child: AgriPanel(
        children: [
          _WeatherRow(
            weather: _weather,
            error: _weatherError,
            onOpenWeather: _openWeather,
          ),
          if (_weatherAlerts.isNotEmpty)
            _WeatherAlertsNavigator(
              alerts: _weatherAlerts,
              selectedIndex: _selectedWeatherAlertIndex,
              onPrevious: () =>
                  _selectWeatherAlert(_selectedWeatherAlertIndex - 1),
              onNext: () => _selectWeatherAlert(_selectedWeatherAlertIndex + 1),
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideFrom;
        final map = _buildMap(
          height: _mapHeight(constraints.maxWidth),
          showZoom: wide,
        );
        final parcels = _buildParcels();
        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [map, gap, tasks, gap, weather, gap, parcels],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriSplit(main: map, side: tasks),
            gap,
            AgriSplit(main: parcels, side: weather),
          ],
        );
      },
    );
  }

  Widget _buildMap({required double height, required bool showZoom}) {
    final mapped = _mappedParcels;
    final surface = _parcels.fold<double>(
      0,
      (total, parcel) => total + (parcel.areaHa ?? 0),
    );
    return _Block(
      header: AgriSectionHeader(
        title: 'Exploitation',
        detail:
            '${countLabel(_parcels.length, 'parcelle')}, '
            '${formatHectares(surface, decimals: 1)}',
      ),
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.primaryDark,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        child: mapped.isEmpty
            ? const _NoMap()
            : FarmSatelliteMap(
                controller: _mapController,
                parcels: [for (final parcel in mapped) _onMap(parcel)],
                selectedIndex: _selectedMapParcelIndex,
                onSelect: _selectMapParcel,
                onOpen: (index) => _openParcelDetails(mapped[index]),
                showZoomControls: showZoom,
              ),
      ),
    );
  }

  FarmPlanParcel _onMap(_HomeParcel parcel) {
    final task = _nextTaskOf(parcel);
    return FarmPlanParcel(
      name: parcel.name,
      points: parcel.farmParcel!.points,
      crop: parcel.culture,
      areaHa: parcel.areaHa,
      task: task?.title,
      taskStatus: task?.status,
      margin: _margins[parcel.farmParcel!.backendId],
    );
  }

  Widget _buildParcels() {
    final filtered = _filteredParcels;
    return _Block(
      header: const AgriSectionHeader(title: 'Parcelles'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_parcels.length > 5) ...[
            SearchField(
              controller: _parcelSearchController,
              hintText: 'Nom, culture ou type de sol',
              onChanged: (value) =>
                  setState(() => _parcelSearchQuery = value.trim()),
            ),
            const SizedBox(height: 10),
          ],
          if (filtered.isEmpty)
            const _Message('Aucune parcelle ne correspond à cette recherche.')
          else
            _ParcelTable(
              parcels: filtered,
              nextTask: _nextTaskOf,
              onOpen: _openParcelDetails,
              onFocusMap: _focusParcelOnMap,
            ),
        ],
      ),
    );
  }

  _HomePlannedOperation? _nextTaskOf(_HomeParcel parcel) {
    final id = parcel.farmParcel?.backendId;
    return _plannedOperations
        .where(
          (task) => id == null || task.parcelId == null
              ? task.parcel == parcel.name
              : task.parcelId == id,
        )
        .firstOrNull;
  }

  List<_HomeParcel> get _filteredParcels {
    final query = _parcelSearchQuery.toLowerCase();
    if (query.isEmpty) return _parcels;
    return _parcels.where((parcel) {
      return parcel.name.toLowerCase().contains(query) ||
          parcel.cultureLabel.toLowerCase().contains(query) ||
          parcel.soilLabel.toLowerCase().contains(query);
    }).toList();
  }
}

/// À partir de cette largeur, la carte et les tâches sont côte à côte.
const _wideFrom = 820.0;

double _mapHeight(double width) => width >= _wideFrom ? 440 : 372;

/// Partie de la page : son titre, puis son contenu.
class _Block extends StatelessWidget {
  const _Block({required this.header, required this.child});

  final Widget header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [header, child],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: AppTextStyles.bodyMedium),
              if (action != null) ...[const SizedBox(height: 14), action!],
            ],
          ),
        ),
      ],
    );
  }
}

class _NoMap extends StatelessWidget {
  const _NoMap();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Aucun contour n’est dessiné. Ouvrez une parcelle pour la tracer sur la photo satellite.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyLarge.copyWith(color: AppColors.white),
        ),
      ),
    );
  }
}

class _WeatherRow extends StatelessWidget {
  const _WeatherRow({
    required this.weather,
    required this.error,
    required this.onOpenWeather,
  });

  final _WeatherSnapshot? weather;
  final String? error;
  final VoidCallback onOpenWeather;

  @override
  Widget build(BuildContext context) {
    final snapshot = weather;
    return AgriListRow(
      leading: snapshot == null
          ? null
          : AgriWeatherIcon(
              code: snapshot.code,
              dateTime: snapshot.measuredAt,
              isDay: snapshot.isDay,
              size: 40,
            ),
      title: snapshot == null
          ? error ?? 'Météo indisponible'
          : skyLabel(
              snapshot.code,
              dateTime: snapshot.measuredAt,
              isDay: snapshot.isDay,
            ),
      subtitle: snapshot == null
          ? 'Ouvrir la météo pour réessayer'
          : snapshot.windLabel,
      trailing: snapshot == null
          ? null
          : Text(snapshot.temperatureLabel, style: AppTextStyles.figure),
      onTap: onOpenWeather,
    );
  }
}

class _WeatherAlertsNavigator extends StatelessWidget {
  const _WeatherAlertsNavigator({
    required this.alerts,
    required this.selectedIndex,
    required this.onPrevious,
    required this.onNext,
  });

  final List<WeatherAlert> alerts;
  final int selectedIndex;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final safeIndex = selectedIndex.clamp(0, alerts.length - 1).toInt();
    final alert = alerts[safeIndex];
    final (color, background) = alert.isDanger
        ? (AppColors.error, AppColors.errorLight)
        : alert.isWarning
        ? (AppColors.warning, AppColors.warningLight)
        : (AppColors.info, AppColors.infoLight);
    final advice = alert.agriculturalAdvice.trim().isEmpty
        ? alert.description
        : alert.agriculturalAdvice;

    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              alert.isDanger || alert.isWarning
                  ? Icons.warning_amber_rounded
                  : Icons.info_outline,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(alert.title, style: AppTextStyles.titleSmall),
                  if (advice.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      advice,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (alerts.length > 1)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Alerte ${safeIndex + 1} sur ${alerts.length}',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Alerte précédente',
                          onPressed: safeIndex > 0 ? onPrevious : null,
                          icon: const Icon(Icons.chevron_left),
                          color: AppColors.text,
                        ),
                        IconButton(
                          tooltip: 'Alerte suivante',
                          onPressed: safeIndex < alerts.length - 1
                              ? onNext
                              : null,
                          icon: const Icon(Icons.chevron_right),
                          color: AppColors.text,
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

class _ParcelTable extends StatelessWidget {
  const _ParcelTable({
    required this.parcels,
    required this.nextTask,
    required this.onOpen,
    required this.onFocusMap,
  });

  final List<_HomeParcel> parcels;
  final _HomePlannedOperation? Function(_HomeParcel parcel) nextTask;
  final ValueChanged<_HomeParcel> onOpen;
  final ValueChanged<_HomeParcel> onFocusMap;

  Widget _thumbnail(_HomeParcel parcel) =>
      ParcelThumbnail(points: parcel.farmParcel?.points ?? const []);

  Widget? _status(_HomeParcel parcel) {
    if (!parcel.isComplete) {
      return const AgriStatusBadge(
        label: 'Fiche à compléter',
        tone: AgriBadgeTone.warning,
        compact: true,
      );
    }
    final task = nextTask(parcel);
    if (task != null) return TaskStatusBadge(task.status);
    if (parcel.farmParcel?.isCampaignClosed ?? false) {
      return const AgriStatusBadge(
        label: 'Clôturée',
        tone: AgriBadgeTone.success,
        compact: true,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AgriDataTable<_HomeParcel>(
      rows: parcels,
      onOpen: onOpen,
      columns: [
        AgriTableColumn(
          label: 'Parcelle',
          flex: 5,
          cell: (parcel) => AgriNameCell(
            parcel.name,
            leading: _thumbnail(parcel),
            detail: '${parcel.cultureLabel}, ${formatHectares(parcel.areaHa)}',
          ),
        ),
        AgriTableColumn(
          label: 'À faire',
          flex: 4,
          cell: (parcel) => AgriTextCell(nextTask(parcel)?.title ?? '–'),
        ),
        AgriTableColumn(
          label: 'Statut',
          flex: 3,
          cell: (parcel) => _status(parcel) ?? const SizedBox.shrink(),
        ),
      ],
      trailing: (parcel) => IconButton(
        tooltip: 'Voir sur la carte',
        onPressed: parcel.farmParcel == null ? null : () => onFocusMap(parcel),
        icon: const Icon(Icons.location_on_outlined, size: 20),
      ),
      compact: (parcel) => AgriListRow(
        leading: _thumbnail(parcel),
        title: parcel.name,
        subtitle: parcel.summary,
        badge: _status(parcel),
        onTap: () => onOpen(parcel),
      ),
    );
  }
}

class _OperationsList extends StatefulWidget {
  const _OperationsList({
    required this.operations,
    required this.onRealize,
    required this.onModify,
    required this.onCancel,
    required this.onPlan,
  });

  final List<_HomePlannedOperation> operations;
  final ValueChanged<_HomePlannedOperation> onRealize;
  final ValueChanged<_HomePlannedOperation> onModify;
  final ValueChanged<_HomePlannedOperation> onCancel;
  final VoidCallback onPlan;

  @override
  State<_OperationsList> createState() => _OperationsListState();
}

class _OperationsListState extends State<_OperationsList> {
  static const _firstOnes = 4;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final operations = widget.operations;
    if (operations.isEmpty) {
      return _Message(
        'Rien à faire dans les prochains jours. Créez le calendrier d’une parcelle : ses travaux s’afficheront ici à l’approche de leur date.',
        action: OutlinedButton(
          onPressed: widget.onPlan,
          child: const Text('Ouvrir la planification'),
        ),
      );
    }

    final hidden = operations.length - _firstOnes;
    final visible = _showAll || hidden <= 0
        ? operations
        : operations.take(_firstOnes);
    return AgriPanel(
      children: [
        for (final operation in visible)
          AgriTaskRow(
            leading: ParcelThumbnail(
              parcelId: operation.parcelId,
              parcelName: operation.parcel,
            ),
            title: operation.title,
            place: operation.parcel,
            when: operation.dateLabel,
            status: operation.status,
            onOpen: () => widget.onModify(operation),
            onComplete: () => widget.onRealize(operation),
            onModify: () => widget.onModify(operation),
            onCancel: () => widget.onCancel(operation),
          ),
        if (hidden > 0)
          TextButton(
            onPressed: () => setState(() => _showAll = !_showAll),
            child: Text(
              _showAll
                  ? 'Réduire la liste'
                  : hidden == 1
                  ? 'Afficher la dernière'
                  : 'Afficher les $hidden autres',
            ),
          ),
      ],
    );
  }
}

/// Mêmes blocs que la page chargée, pour que rien ne bouge à l'arrivée des
/// données.
class _HomeLoading extends StatelessWidget {
  const _HomeLoading();

  @override
  Widget build(BuildContext context) {
    const title = Padding(
      padding: EdgeInsets.only(top: 10, bottom: 18),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AgriSkeleton(width: 110, height: 14),
      ),
    );
    return LayoutBuilder(
      builder: (_, constraints) => AgriSplit(
        main: _Block(
          header: title,
          child: AgriSkeleton(height: _mapHeight(constraints.maxWidth)),
        ),
        side: const _Block(header: title, child: AgriListSkeleton()),
      ),
    );
  }
}

class _HomeParcel {
  const _HomeParcel({
    required this.name,
    required this.areaHa,
    required this.culture,
    required this.soil,
    required this.irrigation,
    required this.farmParcel,
  });

  final String name;
  final double? areaHa;
  final String? culture;
  final String? soil;
  final String? irrigation;
  final FarmParcel? farmParcel;

  String get cultureLabel => _clean(culture, fallback: 'Culture non définie');
  String get soilLabel => _clean(soil, fallback: 'Sol non renseigné');

  /// Surface, culture et sol, pour les listes.
  String get summary => [
    formatHectares(areaHa, decimals: 2),
    cultureLabel,
    if (soil != null) soil,
  ].join(', ');

  bool get isComplete {
    final details = farmParcel?.details;
    return details?.isComplete ??
        (culture != null && soil != null && irrigation != null);
  }

  factory _HomeParcel.fromJson(Map<String, dynamic> json) {
    final farmParcel = FarmParcel.fromBackend(json);
    return _HomeParcel(
      name: _clean(json['nom_parcelle'], fallback: 'Parcelle'),
      areaHa: _number(json['superficie_parcelle']) ?? farmParcel?.areaHa,
      culture: _optionalText(json['nom_culture']),
      soil: _optionalText(json['type_sol']),
      irrigation: _optionalText(json['methode_irrigation']),
      farmParcel: farmParcel,
    );
  }
}

class _HomePlannedOperation {
  const _HomePlannedOperation({
    required this.id,
    required this.parcelId,
    required this.title,
    required this.parcel,
    required this.plannedDate,
  });

  final int? id;
  final int? parcelId;
  final String title;
  final String parcel;
  final String? plannedDate;

  TaskStatus get status => TaskStatus.of(plannedDateValue);

  String get dateLabel {
    final date = plannedDateValue;
    return date == null ? 'date à choisir' : taskDate(date);
  }

  static int byDate(_HomePlannedOperation a, _HomePlannedOperation b) =>
      (a.plannedDate ?? '9999').compareTo(b.plannedDate ?? '9999');

  DateTime? get plannedDateValue {
    final raw = plannedDate;
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  factory _HomePlannedOperation.fromJson(Map<String, dynamic> json) {
    return _HomePlannedOperation(
      id: _int(json['id_operation_planifiee']),
      parcelId: _int(json['id_parcelle']),
      title: withAccents(_clean(json['nom_operation'], fallback: 'Opération')),
      parcel: _clean(json['nom_parcelle'], fallback: 'Parcelle'),
      plannedDate: _optionalText(
        json['date_planifiee_utilisateur'] ??
            json['date_cible_calculee'] ??
            json['fenetre_planifiee_debut'] ??
            json['date_debut_calculee'],
      ),
    );
  }
}

class _WeatherLoadResult {
  const _WeatherLoadResult({this.snapshot, this.error});

  final _WeatherSnapshot? snapshot;
  final String? error;
}

class _WeatherSnapshot {
  const _WeatherSnapshot({
    required this.temperature,
    required this.windSpeed,
    required this.code,
    required this.measuredAt,
    required this.locationName,
    required this.isDay,
  });

  final num? temperature;
  final num? windSpeed;
  final int? code;
  final DateTime? measuredAt;
  final String? locationName;
  final bool? isDay;

  String get temperatureLabel =>
      temperature == null ? '--' : '${temperature!.round()}°';

  String get windLabel => windSpeed == null
      ? 'Vent non renseigné'
      : 'Vent à ${windSpeed!.round()} km/h';

  factory _WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    final payload = _payloadMap(json['payload']);
    return _WeatherSnapshot(
      temperature: _number(json['temperature']),
      windSpeed: _number(json['vitesse_vent']),
      code: int.tryParse('${json['code_meteo'] ?? ''}'),
      measuredAt:
          DateTime.tryParse('${payload['time'] ?? ''}') ??
          DateTime.tryParse('${json['date_mesure'] ?? ''}'),
      locationName: _optionalText(json['nom_lieu'] ?? json['location_name']),
      isDay: _daylightValue(json['is_day'] ?? payload['is_day']),
    );
  }
}

String _clean(dynamic value, {required String fallback}) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return fallback;
  return text;
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

double? _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}');
}

int? _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}');
}

Map<String, dynamic> _payloadMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return const {};
    }
  }
  return const {};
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
