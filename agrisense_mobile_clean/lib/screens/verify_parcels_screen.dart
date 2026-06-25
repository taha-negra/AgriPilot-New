import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/place_search_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_map_controls.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_map_pin.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/place_search_bar.dart';
import '../widgets/satellite_map_layers.dart';
import 'onboarding_step_screen.dart';
import 'parcel_details_screen.dart';
import 'profile_screen.dart';

class VerifyParcelsScreen extends StatefulWidget {
  const VerifyParcelsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.parcels,
    this.initialIndex = 0,
    this.showCompletionMessage = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final List<FarmParcel> parcels;
  final int initialIndex;
  final bool showCompletionMessage;

  @override
  State<VerifyParcelsScreen> createState() => _VerifyParcelsScreenState();
}

class _VerifyParcelsScreenState extends State<VerifyParcelsScreen> {
  final _mapController = MapController();

  late final List<FarmParcel> _parcels;
  late AppUser _currentUser;
  late LatLng _mapCenter;
  double _mapZoom = 16;

  int? _selectedIndex;
  int? _selectedPointIndex;
  bool _isAdjustingShape = false;

  LatLng get _initialCenter {
    final allPoints = _parcels.expand((parcel) => parcel.points).toList();
    if (allPoints.isNotEmpty) {
      final latitude =
          allPoints.fold<double>(0, (total, point) => total + point.latitude) /
          allPoints.length;
      final longitude =
          allPoints.fold<double>(0, (total, point) => total + point.longitude) /
          allPoints.length;
      return LatLng(latitude, longitude);
    }

    final latitude = widget.exploitation.latitude;
    final longitude = widget.exploitation.longitude;
    if (latitude != null && longitude != null) {
      return LatLng(latitude, longitude);
    }
    return const LatLng(33.895, -5.5547);
  }

  FarmParcel? get _selectedParcel =>
      _selectedIndex == null ? null : _parcels[_selectedIndex!];
  bool get _isSingleEdit => _parcels.length == 1 && _parcels.first.isSaved;

  @override
  void initState() {
    super.initState();
    _parcels = List<FarmParcel>.from(widget.parcels);
    _currentUser = widget.user;
    _mapCenter = _initialCenter;
    if (_parcels.isNotEmpty) {
      _selectedIndex = widget.initialIndex
          .clamp(0, _parcels.length - 1)
          .toInt();
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    if (_isAdjustingShape && _selectedIndex != null) {
      final parcel = _parcels[_selectedIndex!];
      final points = List<LatLng>.from(parcel.points);
      final pointIndex = _selectedPointIndex;
      if (pointIndex != null && pointIndex >= 0 && pointIndex < points.length) {
        points[pointIndex] = point;
        _showMessage('Point ${pointIndex + 1} deplace');
      } else {
        points.add(point);
      }
      _updateSelectedPoints(points);
      return;
    }

    for (var index = 0; index < _parcels.length; index += 1) {
      if (_parcels[index].containsPoint(point)) {
        _selectParcel(index);
        _showParcelActions(index);
        return;
      }
    }
  }

  void _updateSelectedPoints(List<LatLng> points) {
    if (_selectedIndex == null || points.length < 3) return;
    final parcel = _parcels[_selectedIndex!];
    setState(() {
      _parcels[_selectedIndex!] = parcel.copyWith(
        points: points,
        areaHa: FarmParcel.polygonAreaHa(points),
      );
    });
  }

  void _removePoint(int pointIndex) {
    final parcel = _selectedParcel;
    if (parcel == null || parcel.points.length <= 3) {
      _showMessage('Une parcelle doit garder au moins 3 points');
      return;
    }

    final points = List<LatLng>.from(parcel.points)..removeAt(pointIndex);
    _selectedPointIndex = null;
    _updateSelectedPoints(points);
  }

  void _selectPoint(int pointIndex) {
    setState(() => _selectedPointIndex = pointIndex);
    _showMessage('Touchez la nouvelle position du point ${pointIndex + 1}');
  }

  void _clearSelectedPoint() {
    setState(() => _selectedPointIndex = null);
  }

  void _zoomMapBy(double delta) {
    final nextZoom = clampAgriMapZoom(_mapZoom + delta);
    _mapZoom = nextZoom;
    moveAgriMap(_mapController, center: _mapCenter, zoom: nextZoom);
  }

  void _moveToSearchPlace(PlaceSearchResult place) {
    setState(() {
      _mapCenter = place.point;
      _mapZoom = 17;
    });
    moveAgriMap(_mapController, center: _mapCenter, zoom: _mapZoom);
    _showMessage('Carte centree sur ${place.label}');
  }

  void _selectParcel(int index) {
    if (index < 0 || index >= _parcels.length) return;
    final parcel = _parcels[index];
    setState(() {
      _selectedIndex = index;
      _selectedPointIndex = null;
      _isAdjustingShape = false;
      _mapCenter = parcel.center;
      _mapZoom = 17;
    });
    moveAgriMap(_mapController, center: parcel.center, zoom: _mapZoom);
  }

  void _selectAdjacentParcel(int delta) {
    if (_parcels.isEmpty) return;
    final current = _selectedIndex ?? 0;
    final next = (current + delta).clamp(0, _parcels.length - 1).toInt();
    if (next == current) return;
    _selectParcel(next);
  }

  void _removeSelectedPoint() {
    final pointIndex = _selectedPointIndex;
    if (pointIndex == null) {
      _showMessage('Sélectionnez un point à supprimer');
      return;
    }
    _removePoint(pointIndex);
  }

  void _undoLastPoint() {
    final parcel = _selectedParcel;
    if (parcel == null || parcel.points.length <= 3) {
      _showMessage('Une parcelle doit garder au moins 3 points');
      return;
    }
    final points = List<LatLng>.from(parcel.points)..removeLast();
    if (_selectedPointIndex != null && _selectedPointIndex! >= points.length) {
      _selectedPointIndex = null;
    }
    _updateSelectedPoints(points);
  }

  Future<void> _renameParcel(int index) async {
    final controller = TextEditingController(text: _parcels[index].name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Nom de la parcelle'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Parcelle 1'),
          ),
          actions: [
            TextButton(
              onPressed: Navigator.of(context).pop,
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('Valider'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    final cleanName = name?.trim();
    if (cleanName == null || cleanName.isEmpty) return;
    setState(() {
      _parcels[index] = _parcels[index].copyWith(name: cleanName);
    });
  }

  void _showParcelActions(int index) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final parcel = _parcels[index];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${parcel.name} - ${parcel.areaHa.toStringAsFixed(2)} ha',
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _renameParcel(index);
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Modifier le nom'),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    setState(() {
                      _selectedIndex = index;
                      _selectedPointIndex = null;
                      _isAdjustingShape = true;
                    });
                  },
                  icon: const Icon(Icons.polyline_outlined),
                  label: const Text('Ajuster la forme'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDetails() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnboardingStepIntroScreen(
          stepLabel: 'Etape 5 sur 5',
          title: 'Renseigner les cultures',
          message:
              'Ces informations permettent a AgriPilot de preparer les calendriers, les alertes et les analyses par parcelle.',
          icon: Icons.spa_outlined,
          items: const [
            'Indiquez la culture et la variete de chaque parcelle.',
            'Precisez le type de sol, l irrigation et le precedent cultural.',
            'Naviguez avec les fleches entre les parcelles avant l enregistrement final.',
          ],
          buttonLabel: 'Completer les details',
          destinationBuilder: (_) => ParcelDetailsScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
            parcels: List<FarmParcel>.from(_parcels),
            showCompletionMessage: widget.showCompletionMessage,
            initialIndex: 0,
          ),
        ),
      ),
    );
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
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
    final selectedParcel = _selectedParcel;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _VerifyTopBar(onProfileTap: _openProfile),
            const SizedBox(height: 8),
            Text(
              _isSingleEdit ? 'Modifier parcelle' : 'Visualiser les parcelles',
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (!_isSingleEdit) ...[
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  'Cette etape sert uniquement a verifier les formes et les noms. Les cultures seront ajoutees dans l etape suivante.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter: _mapCenter,
                                initialZoom: _mapZoom,
                                minZoom: agriMapMinZoom,
                                maxZoom: agriMapMaxZoom,
                                interactionOptions: agriMapInteractionOptions,
                                onTap: _onMapTap,
                                onPositionChanged: (camera, hasGesture) {
                                  _mapCenter = camera.center;
                                  _mapZoom = camera.zoom;
                                },
                              ),
                              children: [
                                ...satelliteMapLayers(),
                                PolygonLayer(
                                  polygons: [
                                    for (
                                      var index = 0;
                                      index < _parcels.length;
                                      index += 1
                                    )
                                      Polygon(
                                        points: _parcels[index].points,
                                        color: AppColors.primary.withValues(
                                          alpha: index == _selectedIndex
                                              ? 0.32
                                              : 0.18,
                                        ),
                                        borderColor: index == _selectedIndex
                                            ? AppColors.primary
                                            : Colors.white,
                                        borderStrokeWidth:
                                            index == _selectedIndex ? 4 : 3,
                                      ),
                                  ],
                                ),
                                MarkerLayer(
                                  markers: [
                                    if (_isAdjustingShape &&
                                        selectedParcel != null)
                                      for (
                                        var pointIndex = 0;
                                        pointIndex <
                                            selectedParcel.points.length;
                                        pointIndex += 1
                                      )
                                        Marker(
                                          point:
                                              selectedParcel.points[pointIndex],
                                          width: 26,
                                          height: 26,
                                          child: GestureDetector(
                                            onTap: () =>
                                                _selectPoint(pointIndex),
                                            child: _VertexMarker(
                                              number: pointIndex + 1,
                                              selected:
                                                  pointIndex ==
                                                  _selectedPointIndex,
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              top: 62,
                              left: 8,
                              right: 8,
                              child: _VerifyInstruction(
                                adjusting: _isAdjustingShape,
                                editing: _isSingleEdit,
                                selectedPointIndex: _selectedPointIndex,
                              ),
                            ),
                            Positioned(
                              right: 8,
                              top: 130,
                              child: AgriMapZoomControls(
                                onZoomIn: () => _zoomMapBy(1),
                                onZoomOut: () => _zoomMapBy(-1),
                                buttonSize: 36,
                                iconSize: 20,
                              ),
                            ),
                            if (_isAdjustingShape)
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 10,
                                child: _ShapeAdjustBar(
                                  selectedPointIndex: _selectedPointIndex,
                                  onUndo: _undoLastPoint,
                                  onDeleteSelected: _removeSelectedPoint,
                                  onClearSelection: _clearSelectedPoint,
                                  onDone: () {
                                    setState(() {
                                      _selectedPointIndex = null;
                                      _isAdjustingShape = false;
                                    });
                                  },
                                ),
                              ),
                            Positioned(
                              top: 8,
                              left: 8,
                              right: 8,
                              child: AgriPlaceSearchBar(
                                near: _mapCenter,
                                onSelected: _moveToSearchPlace,
                                dense: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_parcels.length > 1) ...[
                      _ParcelStepper(
                        currentIndex: _selectedIndex ?? 0,
                        count: _parcels.length,
                        currentName: _parcels[_selectedIndex ?? 0].name,
                        onPrevious: (_selectedIndex ?? 0) > 0
                            ? () => _selectAdjacentParcel(-1)
                            : null,
                        onNext: (_selectedIndex ?? 0) < _parcels.length - 1
                            ? () => _selectAdjacentParcel(1)
                            : null,
                      ),
                      const SizedBox(height: 8),
                    ],
                    for (var index = 0; index < _parcels.length; index += 1)
                      _ParcelRow(
                        parcel: _parcels[index],
                        selected: index == _selectedIndex,
                        onTap: () {
                          _selectParcel(index);
                          _showParcelActions(index);
                        },
                      ),
                    const SizedBox(height: 12),
                    AgriPillButton(
                      label: _isSingleEdit
                          ? 'Continuer'
                          : 'Valider les formes et passer aux details',
                      icon: _isSingleEdit
                          ? Icons.arrow_forward
                          : Icons.check_circle_outline,
                      onPressed: _openDetails,
                      height: 52,
                    ),
                    const SizedBox(height: 10),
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

class _VerifyTopBar extends StatelessWidget {
  const _VerifyTopBar({required this.onProfileTap});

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

class _VerifyInstruction extends StatelessWidget {
  const _VerifyInstruction({
    required this.adjusting,
    required this.editing,
    required this.selectedPointIndex,
  });

  final bool adjusting;
  final bool editing;
  final int? selectedPointIndex;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            adjusting ? Icons.polyline_outlined : Icons.touch_app_outlined,
            color: AppColors.primary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              adjusting
                  ? selectedPointIndex == null
                        ? 'Touchez la carte pour ajouter un point. Touchez un point pour le déplacer.'
                        : 'Point ${selectedPointIndex! + 1} sélectionné. Touchez la carte pour le déplacer.'
                  : editing
                  ? 'Modifiez le nom ou la forme, puis continuez vers les détails.'
                  : 'Appuyez sur une parcelle pour changer le nom ou modifier la forme',
              style: const TextStyle(
                color: Colors.black,
                fontSize: 10.5,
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

class _ShapeAdjustBar extends StatelessWidget {
  const _ShapeAdjustBar({
    required this.selectedPointIndex,
    required this.onUndo,
    required this.onDeleteSelected,
    required this.onClearSelection,
    required this.onDone,
  });

  final int? selectedPointIndex;
  final VoidCallback onUndo;
  final VoidCallback onDeleteSelected;
  final VoidCallback onClearSelection;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(8),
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
          Expanded(
            child: selectedPointIndex == null
                ? OutlinedButton.icon(
                    onPressed: onUndo,
                    icon: const Icon(Icons.undo, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Annuler point'),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: onDeleteSelected,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Supprimer P${selectedPointIndex! + 1}'),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          if (selectedPointIndex != null) ...[
            SizedBox(
              width: 44,
              child: OutlinedButton(
                onPressed: onClearSelection,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.close, size: 18),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: FilledButton.icon(
              onPressed: onDone,
              icon: const Icon(Icons.check, size: 16),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Terminer'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VertexMarker extends StatelessWidget {
  const _VertexMarker({required this.number, required this.selected});

  final int number;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AgriMapPin.number(
      number: number,
      size: 34,
      color: selected ? const Color(0xFF0B4034) : AppColors.primary,
    );
  }
}

class _ParcelStepper extends StatelessWidget {
  const _ParcelStepper({
    required this.currentIndex,
    required this.count,
    required this.currentName,
    required this.onPrevious,
    required this.onNext,
  });

  final int currentIndex;
  final int count;
  final String currentName;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2FAF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD7ECE2)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Parcelle precedente',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
            color: AppColors.primaryDark,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${currentIndex + 1}/$count',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Parcelle suivante',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
            color: AppColors.primaryDark,
          ),
        ],
      ),
    );
  }
}

class _ParcelRow extends StatelessWidget {
  const _ParcelRow({
    required this.parcel,
    required this.selected,
    required this.onTap,
  });

  final FarmParcel parcel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF0FAF6) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : const Color(0xFFE0E5E2),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.edit_location_alt : Icons.crop_free_outlined,
                color: selected ? AppColors.primary : AppColors.muted,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parcel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${parcel.areaHa.toStringAsFixed(2)} ha - ${parcel.points.length} points GPS',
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
              const SizedBox(width: 8),
              const Icon(
                Icons.edit_location_alt_outlined,
                color: AppColors.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
