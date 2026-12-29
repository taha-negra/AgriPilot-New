import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../screens/add_parcels_screen.dart';
import '../screens/agricultural_operations_screen.dart';
import '../screens/connected_sensors_screen.dart';
import '../screens/cost_details_screen.dart';
import '../screens/equipment_screen.dart';
import '../screens/labor_economy_screen.dart';
import '../screens/main_oeuvre_screen.dart';
import '../screens/margins_screen.dart';
import '../screens/parcel_comparison_screen.dart';
import '../screens/planning_screen.dart';
import '../screens/sales_screen.dart';
import '../screens/stock_hub_screen.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_empty_state.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_page_body.dart';
import 'app_modules.dart';
import '../theme/app_spacing.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/live_server_data.dart';

/// Ouvre la page d'un module, après avoir chargé les parcelles si elle en a
/// besoin.
class ModulePage extends StatefulWidget {
  const ModulePage({
    super.key,
    required this.module,
    required this.user,
    required this.exploitation,
  });

  final AppModule module;
  final AppUser user;
  final CreatedExploitation exploitation;

  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> with LiveServerData {
  List<FarmParcel>? _parcels;
  String? _error;

  @override
  List<String> get serverData => const ['/parcelles/exploitation/'];

  @override
  Future<void> reloadQuietly() async {
    if (widget.module.needsParcel) await _loadParcels();
  }

  @override
  void initState() {
    super.initState();
    if (widget.module.needsParcel) _loadParcels();
  }

  Future<void> _loadParcels() async {
    if (_error != null) setState(() => _error = null);
    try {
      final rows = await ParcelleApi().findByExploitation(
        widget.exploitation.id,
      );
      final parcels = rows
          .map(FarmParcel.fromBackend)
          .whereType<FarmParcel>()
          .toList();
      if (mounted) setState(() => _parcels = parcels);
    } on ParcelleApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Les parcelles n’ont pas pu être chargées.');
      }
    }
  }

  Future<void> _addParcel() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddParcelsScreen(
          user: widget.user,
          exploitation: widget.exploitation,
        ),
      ),
    );
    if (mounted) _loadParcels();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final farm = widget.exploitation;
    switch (widget.module) {
      case AppModule.planning:
        return PlanningScreen(user: user, exploitation: farm);
      case AppModule.operations:
        return AgriculturalOperationsScreen(user: user, exploitation: farm);
      case AppModule.stocks:
        return StockHubScreen(user: user, exploitation: farm);
      case AppModule.sensors:
        return ConnectedSensorsScreen(user: user, exploitation: farm);
      case AppModule.workforce:
        return MainOeuvreScreen(user: user, exploitation: farm);
      case AppModule.equipment:
        return EquipmentScreen(user: user, exploitation: farm);
      case AppModule.salaries:
        return LaborEconomyScreen(user: user, exploitation: farm);
      case AppModule.margins:
      case AppModule.costs:
      case AppModule.sales:
      case AppModule.comparison:
        final parcels = _parcels;
        if (parcels == null || parcels.isEmpty) return _waiting(parcels);
        return _withParcels(parcels);
    }
  }

  Widget _withParcels(List<FarmParcel> parcels) {
    final user = widget.user;
    final farm = widget.exploitation;
    return switch (widget.module) {
      AppModule.costs => CostDetailsScreen(
        user: user,
        exploitation: farm,
        parcel: parcels.first,
        availableParcels: parcels,
      ),
      AppModule.sales => SalesScreen(
        user: user,
        exploitation: farm,
        parcel: parcels.first,
        availableParcels: parcels,
      ),
      AppModule.comparison => ParcelComparisonScreen(
        user: user,
        exploitation: farm,
        availableParcels: parcels,
      ),
      _ => MarginsScreen(
        user: user,
        exploitation: farm,
        parcel: parcels.first,
        availableParcels: parcels,
      ),
    };
  }

  Widget _waiting(List<FarmParcel>? parcels) {
    final error = _error;
    return Scaffold(
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(title: widget.module.label),
            Expanded(
              child: error == null && parcels == null
                  ? const SingleChildScrollView(
                      padding: AppSpacing.page,
                      child: AgriListSkeleton(),
                    )
                  : Center(
                      child: error != null
                          ? AgriErrorState(
                              message: error,
                              onRetry: _loadParcels,
                            )
                          : AgriEmptyState(
                              icon: Icons.crop_free_outlined,
                              title: 'Aucune parcelle pour le moment',
                              description:
                                  'Dessinez une parcelle sur la carte : ses dépenses et ses ventes apparaîtront ici.',
                              actionLabel: 'Ajouter une parcelle',
                              onAction: _addParcel,
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
