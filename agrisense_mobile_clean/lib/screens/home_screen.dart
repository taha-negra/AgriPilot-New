import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../models/weather_alert.dart';
import '../services/exploitation_api.dart';
import '../services/home_api.dart';
import '../services/parcelle_api.dart';
import '../services/planning_api.dart';
import '../state/main_navigation_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_card.dart';
import '../widgets/agri_map_controls.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/greeting_hero_header.dart';
import '../widgets/home/empty_parcels_card.dart';
import '../widgets/home/home_error.dart';
import '../widgets/satellite_map_layers.dart';
import '../widgets/weather/agri_weather_icon.dart';
import 'add_parcels_screen.dart';
import 'agricultural_operation_entry_screen.dart';
import 'parcel_details_screen.dart';
import 'planning_screen.dart';
import 'profile_screen.dart';
import 'weather_screen.dart';

enum _HomeOperationCancelChoice { postpone, remove }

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

class _HomeScreenState extends State<HomeScreen> {
  final _homeApi = HomeApi();
  final _parcelleApi = ParcelleApi();
  final _planningApi = PlanningApi();
  final _mapController = MapController();
  final _parcelSearchController = TextEditingController();

  late AppUser _currentUser = widget.user;
  bool _isLoading = true;
  String? _error;
  String? _weatherError;
  _WeatherSnapshot? _weather;
  List<WeatherAlert> _weatherAlerts = const [];
  int _selectedWeatherAlertIndex = 0;
  List<_HomeParcel> _parcels = const [];
  List<_HomePlannedOperation> _plannedOperations = const [];
  int _selectedMapParcelIndex = 0;
  String _parcelSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadHome();
    if (widget.showOnboardingCompleteMessage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AgriSnackBar.show(
          context,
          'Votre inscription est complète. Bienvenue dans AgriPilot.',
          type: AgriSnackType.success,
        );
      });
    }
  }

  @override
  void dispose() {
    _parcelSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadHome() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _weatherError = null;
    });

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
      setState(() {
        _parcels = parcels;
        _plannedOperations = (results[1] as List<Map<String, dynamic>>)
            .map(_HomePlannedOperation.fromJson)
            .toList();
        _weather = weatherResult.snapshot;
        _weatherError = weatherResult.error;
        _weatherAlerts = weatherAlerts;
        _selectedWeatherAlertIndex = weatherAlerts.isEmpty
            ? 0
            : _selectedWeatherAlertIndex
                  .clamp(0, weatherAlerts.length - 1)
                  .toInt();
        _selectedMapParcelIndex = parcels.isEmpty
            ? 0
            : _selectedMapParcelIndex.clamp(0, parcels.length - 1).toInt();
        _isLoading = false;
      });
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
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
        _error = "Chargement de l'accueil impossible.";
        _isLoading = false;
      });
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

  Future<void> _openProfile() async {
    final updated = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (!mounted || updated == null) return;
    setState(() => _currentUser = updated);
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
    if (mounted) await _loadHome();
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
          parcels: [farmParcel],
          singleParcelEdit: true,
        ),
      ),
    );
    if (changed == true && mounted) await _loadHome();
  }

  void _openDashboard() {
    Provider.of<MainNavigationState>(context, listen: false).setIndex(1);
  }

  void _openPlanning() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanningScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  Future<void> _realizeOperation(_HomePlannedOperation operation) async {
    final operationId = operation.id;
    if (operationId == null || operationId <= 0) {
      AgriSnackBar.show(
        context,
        "Cette opération n'est pas encore liée à un planning enregistré.",
        type: AgriSnackType.warning,
      );
      return;
    }
    try {
      final contextData = await _planningApi
          .executionContextForPlannedOperation(operationId);
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PlannedOperationRealizationScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
            executionContext: contextData,
          ),
        ),
      );
      if (saved == true && mounted) {
        await _loadHome();
        if (!mounted) return;
        AgriSnackBar.show(
          context,
          'Opération réalisée et retirée des tâches à faire.',
          type: AgriSnackType.success,
        );
      }
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        "Ouverture du formulaire de réalisation impossible.",
        type: AgriSnackType.error,
      );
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
    if (mounted) await _loadHome();
  }

  Future<void> _cancelOperation(_HomePlannedOperation operation) async {
    final operationId = operation.id;
    if (operationId == null || operationId <= 0) {
      AgriSnackBar.show(
        context,
        "Cette opération ne peut pas être annulée depuis l'accueil.",
        type: AgriSnackType.warning,
      );
      return;
    }

    final choice = await _showCancelOperationChoice(operation);
    if (choice == null || !mounted) return;
    if (choice == _HomeOperationCancelChoice.postpone) {
      await _postponeOperation(operation);
      return;
    }

    try {
      await _planningApi.retirePlannedOperation(operationId);
      if (!mounted) return;
      await _loadHome();
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Opération retirée du planning.',
        type: AgriSnackType.success,
      );
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        "Retrait de l'opération impossible.",
        type: AgriSnackType.error,
      );
    }
  }

  Future<_HomeOperationCancelChoice?> _showCancelOperationChoice(
    _HomePlannedOperation operation,
  ) {
    return showDialog<_HomeOperationCancelChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Que souhaitez-vous faire ?'),
        content: Text(
          'Pour « ${operation.title} », vous pouvez recevoir un rappel plus tard ou retirer cette tâche du planning.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Garder'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(_HomeOperationCancelChoice.postpone),
            icon: const Icon(Icons.schedule_outlined, size: 18),
            label: const Text('Me rappeler plus tard'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(_HomeOperationCancelChoice.remove),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Retirer du planning'),
          ),
        ],
      ),
    );
  }

  Future<void> _postponeOperation(_HomePlannedOperation operation) async {
    final operationId = operation.id;
    if (operationId == null || operationId <= 0) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final current = operation.plannedDateValue;
    final initialDate = current != null && current.isAfter(today)
        ? current.add(const Duration(days: 1))
        : today.add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: DateTime(2035),
      helpText: 'Nouvelle date de rappel',
      cancelText: 'Annuler',
      confirmText: 'Reporter',
    );
    if (picked == null) return;
    final iso = _apiDate(picked);
    try {
      await _planningApi.updatePlannedOperation(
        operationId: operationId,
        payload: {
          'date_planifiee_utilisateur': iso,
          'fenetre_planifiee_debut': iso,
          'fenetre_planifiee_fin': iso,
        },
      );
      if (!mounted) return;
      await _loadHome();
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Rappel reporté au ${formatDateTimeFr(picked)}.',
        type: AgriSnackType.success,
      );
    } on PlanningApiException catch (error) {
      if (!mounted) return;
      AgriSnackBar.show(context, error.message, type: AgriSnackType.error);
    } catch (_) {
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Report du rappel impossible.',
        type: AgriSnackType.error,
      );
    }
  }

  void _openWeather() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WeatherScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
        ),
      ),
    );
  }

  void _focusParcelOnMap(_HomeParcel parcel) {
    final index = _parcels.indexWhere((item) {
      return item.farmParcel?.backendId == parcel.farmParcel?.backendId;
    });
    if (index >= 0) {
      setState(() => _selectedMapParcelIndex = index);
    }
    final farmParcel = parcel.farmParcel;
    if (farmParcel == null) return;
    moveAgriMap(_mapController, center: farmParcel.center, zoom: 17);
  }

  void _selectMapParcel(int index) {
    if (_parcels.isEmpty) return;
    final safeIndex = index.clamp(0, _parcels.length - 1).toInt();
    setState(() => _selectedMapParcelIndex = safeIndex);
    final farmParcel = _parcels[safeIndex].farmParcel;
    if (farmParcel == null) return;
    moveAgriMap(_mapController, center: farmParcel.center, zoom: 17);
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
    final filteredParcels = _filteredParcels;
    final surface = _parcels.fold<double>(
      0,
      (total, parcel) => total + (parcel.areaHa ?? 0),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _loadHome,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: GreetingHeroHeader(
                greeting: _greetingLabel(),
                userName: _currentUser.fullName.isEmpty
                    ? 'Exploitant'
                    : _currentUser.fullName,
                subtitle: '${widget.exploitation.name} - ${_todayLabel()}',
                onAvatarTap: _openProfile,
                bellOnTap: _openDashboard,
                searchField: HeroSearchField(
                  controller: _parcelSearchController,
                  hintText: 'Rechercher une parcelle',
                  onChanged: (value) {
                    setState(() => _parcelSearchQuery = value.trim());
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                    child: _isLoading
                        ? const _HomeLoading()
                        : _error != null
                        ? HomeError(message: _error!, onRetry: _loadHome)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _HomeSummaryCard(
                                parcelCount: _parcels.length,
                                surfaceHa: surface,
                                operationCount: _plannedOperations.length,
                                onDashboardTap: _openDashboard,
                              ),
                              const SizedBox(height: 14),
                              _QuickActions(
                                onAddParcels: _openAddParcels,
                                onDashboard: _openDashboard,
                                onPlanning: _openPlanning,
                              ),
                              const SizedBox(height: 18),
                              _WeatherCard(
                                weather: _weather,
                                error: _weatherError,
                                exploitationName: widget.exploitation.name,
                                onOpenWeather: _openWeather,
                              ),
                              if (_weatherAlerts.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _WeatherAlertsNavigator(
                                  alerts: _weatherAlerts,
                                  selectedIndex: _selectedWeatherAlertIndex,
                                  onPrevious: () => _selectWeatherAlert(
                                    _selectedWeatherAlertIndex - 1,
                                  ),
                                  onNext: () => _selectWeatherAlert(
                                    _selectedWeatherAlertIndex + 1,
                                  ),
                                  onOpenWeather: _openWeather,
                                ),
                              ],
                              const SizedBox(height: 18),
                              _SectionTitle(
                                icon: Icons.map_outlined,
                                title: 'Carte des parcelles',
                                actionLabel: 'Ajouter',
                                onAction: _openAddParcels,
                              ),
                              const SizedBox(height: 10),
                              _ParcelsMapCard(
                                mapController: _mapController,
                                parcels: _parcels,
                                selectedIndex: _selectedMapParcelIndex,
                                exploitation: widget.exploitation,
                                onAddParcels: _openAddParcels,
                                onSelectParcel: _selectMapParcel,
                                onParcelTap: _openParcelDetails,
                              ),
                              const SizedBox(height: 18),
                              _SectionTitle(
                                icon: Icons.grass_outlined,
                                title: 'Parcelles',
                                subtitle:
                                    filteredParcels.length == _parcels.length
                                    ? '${_parcels.length} parcelle(s)'
                                    : '${filteredParcels.length}/${_parcels.length} résultat(s)',
                              ),
                              const SizedBox(height: 10),
                              _ParcelList(
                                parcels: filteredParcels,
                                onOpen: _openParcelDetails,
                                onFocusMap: _focusParcelOnMap,
                                onAddParcels: _openAddParcels,
                              ),
                              const SizedBox(height: 18),
                              _SectionTitle(
                                icon: Icons.task_alt_outlined,
                                title: 'Opérations à faire',
                                actionLabel: 'Planning',
                                onAction: _openPlanning,
                              ),
                              const SizedBox(height: 10),
                              _OperationsList(
                                operations: _plannedOperations,
                                onPlanning: _openPlanning,
                                onRealize: _realizeOperation,
                                onModify: _modifyOperation,
                                onCancel: _cancelOperation,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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

class _HomeSummaryCard extends StatelessWidget {
  const _HomeSummaryCard({
    required this.parcelCount,
    required this.surfaceHa,
    required this.operationCount,
    required this.onDashboardTap,
  });

  final int parcelCount;
  final double surfaceHa;
  final int operationCount;
  final VoidCallback onDashboardTap;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  icon: Icons.grid_view_rounded,
                  label: 'Parcelles',
                  value: '$parcelCount',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  icon: Icons.square_foot_rounded,
                  label: 'Surface',
                  value: formatHectares(surfaceHa, decimals: 1),
                  color: AppColors.earth,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  icon: Icons.event_available_rounded,
                  label: 'A faire',
                  value: '$operationCount',
                  color: AppColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AgriPillButton.outlined(
            label: 'Voir le dashboard complet',
            icon: Icons.dashboard_customize_outlined,
            height: 44,
            onPressed: onDashboardTap,
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleLarge.copyWith(
              color: AppColors.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onAddParcels,
    required this.onDashboard,
    required this.onPlanning,
  });

  final VoidCallback onAddParcels;
  final VoidCallback onDashboard;
  final VoidCallback onPlanning;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ActionTile(
            icon: Icons.add_location_alt_outlined,
            label: 'Parcelles',
            onTap: onAddParcels,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ActionTile(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            onTap: onDashboard,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ActionTile(
            icon: Icons.calendar_month_outlined,
            label: 'Planning',
            onTap: onPlanning,
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primaryDark, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  const _WeatherCard({
    required this.weather,
    required this.error,
    required this.exploitationName,
    required this.onOpenWeather,
  });

  final _WeatherSnapshot? weather;
  final String? error;
  final String exploitationName;
  final VoidCallback onOpenWeather;

  @override
  Widget build(BuildContext context) {
    final snapshot = weather;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.leaf],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: AgriWeatherIcon(
              code: snapshot?.code,
              dateTime: snapshot?.measuredAt,
              isDay: snapshot?.isDay,
              size: 52,
              onDarkBackground: true,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot == null
                      ? (error ?? 'Météo indisponible')
                      : snapshot.skyLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  snapshot?.locationName ?? exploitationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.white.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  snapshot?.windLabel ?? 'Touchez pour ouvrir la météo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.74),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                snapshot?.temperatureLabel ?? '--',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
              TextButton(
                onPressed: onOpenWeather,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeatherAlertsNavigator extends StatelessWidget {
  const _WeatherAlertsNavigator({
    required this.alerts,
    required this.selectedIndex,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenWeather,
  });

  final List<WeatherAlert> alerts;
  final int selectedIndex;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenWeather;

  @override
  Widget build(BuildContext context) {
    final safeIndex = selectedIndex.clamp(0, alerts.length - 1).toInt();
    final alert = alerts[safeIndex];
    final color = alert.isDanger
        ? AppColors.error
        : alert.isWarning
        ? AppColors.warning
        : AppColors.info;
    final advice = alert.agriculturalAdvice.trim().isEmpty
        ? alert.description
        : alert.agriculturalAdvice;

    return AgriCard(
      padding: const EdgeInsets.all(14),
      borderColor: color.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  alert.isDanger
                      ? Icons.warning_amber_rounded
                      : Icons.info_outline,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alerte météo ${safeIndex + 1}/${alerts.length}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      alert.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Alerte précédente',
                onPressed: safeIndex > 0 ? onPrevious : null,
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.primaryDark,
              ),
              IconButton(
                tooltip: 'Alerte suivante',
                onPressed: safeIndex < alerts.length - 1 ? onNext : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppColors.primaryDark,
              ),
            ],
          ),
          if (advice.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              advice,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onOpenWeather,
            icon: const Icon(Icons.wb_sunny_outlined, size: 17),
            label: const Text('Voir météo'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryDark,
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryDark, size: 21),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.titleLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null)
                Text(subtitle!, style: AppTextStyles.labelSmall),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _ParcelsMapCard extends StatelessWidget {
  const _ParcelsMapCard({
    required this.mapController,
    required this.parcels,
    required this.selectedIndex,
    required this.exploitation,
    required this.onAddParcels,
    required this.onSelectParcel,
    required this.onParcelTap,
  });

  final MapController mapController;
  final List<_HomeParcel> parcels;
  final int selectedIndex;
  final CreatedExploitation exploitation;
  final VoidCallback onAddParcels;
  final ValueChanged<int> onSelectParcel;
  final ValueChanged<_HomeParcel> onParcelTap;

  @override
  Widget build(BuildContext context) {
    final mappedParcels = parcels
        .where((parcel) => parcel.farmParcel != null)
        .toList(growable: false);
    if (parcels.isEmpty) {
      return EmptyParcelsCard(onAddParcels: onAddParcels);
    }
    if (mappedParcels.isEmpty) {
      return AgriCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.map_outlined, color: AppColors.primaryDark),
            const SizedBox(height: 8),
            Text(
              'Aucune géométrie GPS disponible',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Les parcelles existent, mais leurs contours ne sont pas encore dessines.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall,
            ),
          ],
        ),
      );
    }

    final safeIndex = selectedIndex.clamp(0, parcels.length - 1).toInt();
    final selectedParcel = parcels[safeIndex].farmParcel == null
        ? mappedParcels.first
        : parcels[safeIndex];
    final selectedFarmParcel = selectedParcel.farmParcel!;
    final center = selectedFarmParcel.center;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 320,
        child: Stack(
          children: [
            FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: 17,
                initialCameraFit: selectedFarmParcel.points.length >= 2
                    ? CameraFit.coordinates(
                        coordinates: selectedFarmParcel.points,
                        padding: const EdgeInsets.all(40),
                        maxZoom: 18,
                      )
                    : null,
                minZoom: agriMapMinZoom,
                maxZoom: agriMapMaxZoom,
                interactionOptions: agriMapInteractionOptions,
              ),
              children: [
                ...satelliteMapLayers(),
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: selectedFarmParcel.points,
                      color: AppColors.primary.withValues(alpha: 0.32),
                      borderColor: Colors.white,
                      borderStrokeWidth: 3,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: selectedFarmParcel.center,
                      width: 46,
                      height: 46,
                      child: GestureDetector(
                        onTap: () => onParcelTap(selectedParcel),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.primaryDark,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.24),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.grass_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: _MapParcelNavigator(
                parcel: selectedParcel,
                currentIndex: safeIndex,
                totalCount: parcels.length,
                canGoPrevious: safeIndex > 0,
                canGoNext: safeIndex < parcels.length - 1,
                onPrevious: () => onSelectParcel(safeIndex - 1),
                onNext: () => onSelectParcel(safeIndex + 1),
                onOpen: () => onParcelTap(selectedParcel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapParcelNavigator extends StatelessWidget {
  const _MapParcelNavigator({
    required this.parcel,
    required this.currentIndex,
    required this.totalCount,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onOpen,
  });

  final _HomeParcel parcel;
  final int currentIndex;
  final int totalCount;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Parcelle précédente',
            onPressed: canGoPrevious ? onPrevious : null,
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppColors.primaryDark,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${currentIndex + 1}/$totalCount - ${parcel.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatHectares(parcel.areaHa, decimals: 2)} - ${parcel.cultureLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          TextButton(onPressed: onOpen, child: const Text('Ouvrir')),
          IconButton(
            tooltip: 'Parcelle suivante',
            onPressed: canGoNext ? onNext : null,
            icon: const Icon(Icons.chevron_right_rounded),
            color: AppColors.primaryDark,
          ),
        ],
      ),
    );
  }
}

class _ParcelList extends StatelessWidget {
  const _ParcelList({
    required this.parcels,
    required this.onOpen,
    required this.onFocusMap,
    required this.onAddParcels,
  });

  final List<_HomeParcel> parcels;
  final ValueChanged<_HomeParcel> onOpen;
  final ValueChanged<_HomeParcel> onFocusMap;
  final VoidCallback onAddParcels;

  @override
  Widget build(BuildContext context) {
    if (parcels.isEmpty) {
      return AgriCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Text(
              'Aucune parcelle trouvée',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 10),
            AgriPillButton(
              label: 'Ajouter des parcelles',
              icon: Icons.add_location_alt_outlined,
              height: 44,
              onPressed: onAddParcels,
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var index = 0; index < parcels.length; index += 1) ...[
          _ParcelCard(
            parcel: parcels[index],
            onOpen: () => onOpen(parcels[index]),
            onFocusMap: parcels[index].farmParcel == null
                ? null
                : () => onFocusMap(parcels[index]),
          ),
          if (index < parcels.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ParcelCard extends StatelessWidget {
  const _ParcelCard({
    required this.parcel,
    required this.onOpen,
    required this.onFocusMap,
  });

  final _HomeParcel parcel;
  final VoidCallback onOpen;
  final VoidCallback? onFocusMap;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      onTap: onOpen,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: parcel.isComplete
                  ? AppColors.successLight
                  : AppColors.warningLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              parcel.isComplete
                  ? Icons.check_circle_outline
                  : Icons.pending_actions_outlined,
              color: parcel.isComplete ? AppColors.success : AppColors.warning,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parcel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatHectares(parcel.areaHa, decimals: 2)} - ${parcel.cultureLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall,
                ),
                Text(
                  parcel.soilLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Voir sur la carte',
            onPressed: onFocusMap,
            icon: const Icon(Icons.my_location_outlined),
            color: AppColors.primaryDark,
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _OperationsList extends StatelessWidget {
  const _OperationsList({
    required this.operations,
    required this.onPlanning,
    required this.onRealize,
    required this.onModify,
    required this.onCancel,
  });

  final List<_HomePlannedOperation> operations;
  final VoidCallback onPlanning;
  final ValueChanged<_HomePlannedOperation> onRealize;
  final ValueChanged<_HomePlannedOperation> onModify;
  final ValueChanged<_HomePlannedOperation> onCancel;

  @override
  Widget build(BuildContext context) {
    if (operations.isEmpty) {
      return AgriCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(
              Icons.event_available_outlined,
              color: AppColors.primary,
            ),
            const SizedBox(height: 8),
            Text(
              'Aucune opération urgente',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Les opérations planifiées apparaîtront ici au bon moment.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 12),
            AgriPillButton.outlined(
              label: 'Ouvrir le planning',
              icon: Icons.calendar_month_outlined,
              height: 44,
              onPressed: onPlanning,
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var index = 0; index < operations.length; index += 1) ...[
          _OperationCard(
            operation: operations[index],
            onRealize: () => onRealize(operations[index]),
            onModify: () => onModify(operations[index]),
            onCancel: () => onCancel(operations[index]),
          ),
          if (index < operations.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _OperationCard extends StatelessWidget {
  const _OperationCard({
    required this.operation,
    required this.onRealize,
    required this.onModify,
    required this.onCancel,
  });

  final _HomePlannedOperation operation;
  final VoidCallback onRealize;
  final VoidCallback onModify;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final color = operation.statusColor;
    return AgriCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.task_alt_outlined, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operation.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      operation.parcel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall,
                    ),
                    Text(operation.dateLabel, style: AppTextStyles.labelSmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  operation.status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OperationQuickActionButton(
                  label: 'Réaliser',
                  icon: Icons.task_alt_outlined,
                  onPressed: onRealize,
                  filled: true,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _OperationQuickActionButton(
                  label: 'Modifier',
                  icon: Icons.edit_calendar_outlined,
                  onPressed: onModify,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _OperationQuickActionButton(
                  label: 'Annuler',
                  icon: Icons.close_rounded,
                  onPressed: onCancel,
                  danger: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OperationQuickActionButton extends StatelessWidget {
  const _OperationQuickActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = false,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.primaryDark;
    if (filled) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(40),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0,
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.35)),
        minimumSize: const Size.fromHeight(40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class _HomeLoading extends StatelessWidget {
  const _HomeLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80),
      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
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
    required this.status,
    required this.plannedDate,
  });

  final int? id;
  final int? parcelId;
  final String title;
  final String parcel;
  final String status;
  final String? plannedDate;

  String get dateLabel => formatDateFr(plannedDate);

  DateTime? get plannedDateValue {
    final raw = plannedDate;
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Color get statusColor {
    final normalized = status.toLowerCase();
    if (normalized.contains('rapidement') ||
        normalized.contains('retard') ||
        normalized.contains('hors')) {
      return AppColors.error;
    }
    if (normalized.contains('aujourd')) return AppColors.primary;
    if (normalized.contains('peut')) return AppColors.warning;
    return AppColors.info;
  }

  factory _HomePlannedOperation.fromJson(Map<String, dynamic> json) {
    return _HomePlannedOperation(
      id: _int(json['id_operation_planifiee']),
      parcelId: _int(json['id_parcelle']),
      title: _clean(json['nom_operation'], fallback: 'Opération'),
      parcel: _clean(json['nom_parcelle'], fallback: 'Parcelle'),
      status: _clean(json['statut_temporel_dynamique'], fallback: 'A venir'),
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

  String get windLabel =>
      windSpeed == null ? 'Vent non renseigné' : '${windSpeed!.round()} km/h';

  String get skyLabel {
    if (code == 0) return 'Ciel dégagé';
    if ([1, 2, 3].contains(code)) return 'Partiellement nuageux';
    if ([45, 48].contains(code)) return 'Brouillard';
    if ([51, 53, 55, 61, 63, 65, 80, 81, 82].contains(code)) {
      return 'Risque de pluie';
    }
    if ([95, 96, 99].contains(code)) return 'Orage possible';
    return 'Météo agricole';
  }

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

String _greetingLabel() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Bonjour';
  if (hour < 18) return 'Bon après-midi';
  return 'Bonsoir';
}

String _todayLabel() {
  final now = DateTime.now();
  return formatDateTimeFr(now);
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

String _apiDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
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
