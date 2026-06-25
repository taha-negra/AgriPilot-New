import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../navigation/main_navigation_screen.dart';
import '../services/exploitation_api.dart';
import '../services/parcelle_api.dart';
import '../widgets/agri_map_pin.dart';
import '../widgets/agri_snackbar.dart';
import '../services/place_search_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_map_controls.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/place_search_bar.dart';
import '../widgets/satellite_map_layers.dart';

import 'onboarding_step_screen.dart';
import 'parcel_details_screen.dart';
import 'profile_screen.dart';
import 'verify_parcels_screen.dart';

enum ParcelTool { select, draw }

class AddParcelsScreen extends StatefulWidget {
  const AddParcelsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.showCompletionMessage = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool showCompletionMessage;

  @override
  State<AddParcelsScreen> createState() => _AddParcelsScreenState();
}

class _AddParcelsScreenState extends State<AddParcelsScreen> {
  final _api = ParcelleApi();
  final _mapController = MapController();
  final _draftPoints = <LatLng>[];
  final _newParcels = <FarmParcel>[];
  final _savedParcels = <FarmParcel>[];

  late AppUser _currentUser;
  late LatLng _mapCenter;
  double _mapZoom = 16;
  ParcelTool _tool = ParcelTool.draw;
  bool _isLoading = true;
  bool _isContinuing = false;

  int get _targetCount => math.max(widget.exploitation.parcelCount, 1);
  int get _definedCount => _savedParcels.length + _newParcels.length;
  bool get _canContinue => _definedCount >= _targetCount;

  LatLng? get _exploitationLocation {
    final latitude = widget.exploitation.latitude;
    final longitude = widget.exploitation.longitude;
    if (latitude != null && longitude != null) {
      return LatLng(latitude, longitude);
    }
    return null;
  }

  LatLng get _initialCenter {
    final location = _exploitationLocation;
    if (location != null) return location;
    return const LatLng(33.895, -5.5547);
  }

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _mapCenter = _initialCenter;
    _loadSavedParcels();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedParcels() async {
    try {
      final rows = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _savedParcels
          ..clear()
          ..addAll(rows.map(FarmParcel.fromBackend).whereType<FarmParcel>());
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Impossible de charger les parcelles enregistrées');
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    if (_tool == ParcelTool.select) {
      FarmParcel? parcel;
      for (final candidate in [..._savedParcels, ..._newParcels]) {
        if (_pointInPolygon(point, candidate.points)) {
          parcel = candidate;
          break;
        }
      }
      if (parcel == null) {
        _showMessage(
          'Passez en mode Dessiner pour tracer une nouvelle parcelle',
        );
      } else {
        _showMessage('${parcel.name} - ${parcel.areaHa.toStringAsFixed(2)} ha');
      }
      return;
    }

    if (_definedCount >= _targetCount) {
      _showMessage('Nombre de parcelles atteint');
      return;
    }

    setState(() => _draftPoints.add(point));
  }

  void _undoLastPoint() {
    if (_draftPoints.isEmpty) return;
    setState(() => _draftPoints.removeLast());
  }

  void _clearDraft() {
    setState(_draftPoints.clear);
  }

  void _finishDraftParcel() {
    if (_draftPoints.length < 3) {
      _showMessage('Tracez au moins 3 points pour fermer la parcelle');
      return;
    }

    final areaHa = FarmParcel.polygonAreaHa(_draftPoints);
    setState(() {
      _newParcels.add(
        FarmParcel(
          id: 'new-${DateTime.now().microsecondsSinceEpoch}',
          name: 'Parcelle ${_definedCount + 1}',
          points: List<LatLng>.from(_draftPoints),
          areaHa: areaHa,
          isSaved: false,
        ),
      );
      _draftPoints.clear();
    });
  }

  void _removeNewParcel(FarmParcel parcel) {
    setState(() => _newParcels.remove(parcel));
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

  Future<void> _continue() async {
    if (!_canContinue || _isContinuing) return;

    setState(() => _isContinuing = true);
    final incompleteSavedParcels = _savedParcels
        .where((parcel) => !parcel.details.isComplete)
        .toList();

    if (_newParcels.isEmpty) {
      if (incompleteSavedParcels.isNotEmpty) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OnboardingStepIntroScreen(
              stepLabel: 'Etape 5 sur 5',
              title: 'Completer les cultures',
              message:
                  'Il reste a renseigner les informations agronomiques de chaque parcelle.',
              icon: Icons.spa_outlined,
              items: const [
                'Choisissez la culture, la variete, le sol et l irrigation.',
                'Utilisez les fleches pour naviguer entre les parcelles.',
                'Si plusieurs parcelles ont la meme culture, AgriPilot vous demandera comment les traiter.',
              ],
              buttonLabel: 'Completer les details',
              destinationBuilder: (_) => ParcelDetailsScreen(
                user: _currentUser,
                exploitation: widget.exploitation,
                parcels: incompleteSavedParcels,
                showCompletionMessage: widget.showCompletionMessage,
              ),
            ),
          ),
        );
        if (mounted) setState(() => _isContinuing = false);
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => widget.showCompletionMessage
              ? OnboardingCompletionGuideScreen(
                  user: _currentUser,
                  exploitation: widget.exploitation,
                )
              : MainNavigationScreen(
                  user: _currentUser,
                  exploitation: widget.exploitation,
                ),
        ),
        (route) => false,
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnboardingStepIntroScreen(
          stepLabel: 'Etape 4 sur 5',
          title: 'Verifier les limites',
          message:
              'Avant d enregistrer les cultures, verifiez les formes et les noms des parcelles.',
          icon: Icons.fact_check_outlined,
          items: const [
            'Controlez que chaque parcelle correspond bien au terrain.',
            'Renommez une parcelle si le nom n est pas clair.',
            'Ajustez la forme si les limites ne sont pas correctes.',
          ],
          buttonLabel: 'Verifier les parcelles',
          destinationBuilder: (_) => VerifyParcelsScreen(
            user: _currentUser,
            exploitation: widget.exploitation,
            parcels: [...incompleteSavedParcels, ..._newParcels],
            showCompletionMessage: widget.showCompletionMessage,
          ),
        ),
      ),
    );
    if (mounted) setState(() => _isContinuing = false);
  }

  bool _pointInPolygon(LatLng point, List<LatLng> polygon) {
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final pi = polygon[i];
      final pj = polygon[j];
      final intersects =
          ((pi.latitude > point.latitude) != (pj.latitude > point.latitude)) &&
          (point.longitude <
              (pj.longitude - pi.longitude) *
                      (point.latitude - pi.latitude) /
                      (pj.latitude - pi.latitude) +
                  pi.longitude);
      if (intersects) inside = !inside;
    }
    return inside;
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
    final allParcels = [..._savedParcels, ..._newParcels];
    final exploitationLocation = _exploitationLocation;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _AddParcelsTopBar(onProfileTap: _openProfile),
            const SizedBox(height: 8),
            const Text(
              'Ajouter parcelles',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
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
                                    for (final parcel in allParcels)
                                      Polygon(
                                        points: parcel.points,
                                        color: const Color(0xFF0D9CE8)
                                            .withValues(
                                              alpha: parcel.isSaved
                                                  ? 0.22
                                                  : 0.35,
                                            ),
                                        borderColor: const Color(0xFF0D9CE8),
                                        borderStrokeWidth: 3,
                                      ),
                                    if (_draftPoints.length >= 3)
                                      Polygon(
                                        points: _draftPoints,
                                        color: const Color(
                                          0xFF12A36F,
                                        ).withValues(alpha: 0.22),
                                        borderColor: AppColors.primary,
                                        borderStrokeWidth: 2,
                                      ),
                                  ],
                                ),
                                PolylineLayer(
                                  polylines: [
                                    if (_draftPoints.length >= 2)
                                      Polyline(
                                        points: _draftPoints,
                                        color: AppColors.primary,
                                        strokeWidth: 3,
                                      ),
                                  ],
                                ),
                                MarkerLayer(
                                  markers: [
                                    if (exploitationLocation != null)
                                      Marker(
                                        point: exploitationLocation,
                                        width: 116,
                                        height: 58,
                                        child: const _ExploitationMapMarker(),
                                      ),
                                    for (final parcel in allParcels)
                                      Marker(
                                        point: parcel.center,
                                        width: 34,
                                        height: 34,
                                        child: _ParcelCheckMarker(
                                          saved: parcel.isSaved,
                                        ),
                                      ),
                                    for (
                                      var i = 0;
                                      i < _draftPoints.length;
                                      i++
                                    )
                                      Marker(
                                        point: _draftPoints[i],
                                        width: 24,
                                        height: 24,
                                        child: _DraftPointMarker(number: i + 1),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            if (_isLoading)
                              const ColoredBox(
                                color: Color(0x77FFFFFF),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            Positioned(
                              top: 62,
                              left: 8,
                              right: 8,
                              child: _InstructionCard(
                                targetCount: _targetCount,
                                definedCount: _definedCount,
                                draftCount: _draftPoints.length,
                                draftAreaHa: _draftPoints.length >= 3
                                    ? FarmParcel.polygonAreaHa(_draftPoints)
                                    : null,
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
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 14,
                              child: _MapBottomControls(
                                showDraft: _draftPoints.isNotEmpty,
                                canFinish: _draftPoints.length >= 3,
                                tool: _tool,
                                onUndo: _undoLastPoint,
                                onClear: _clearDraft,
                                onFinish: _finishDraftParcel,
                                onToolChanged: (tool) {
                                  setState(() => _tool = tool);
                                },
                              ),
                            ),
                            if (_newParcels.isNotEmpty)
                              Positioned(
                                left: 8,
                                top: 146,
                                child: _NewParcelList(
                                  parcels: _newParcels,
                                  onRemove: _removeNewParcel,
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
                    const SizedBox(height: 22),
                    AgriPillButton(
                      label: 'Continuer',
                      icon: Icons.arrow_forward,
                      busy: _isContinuing,
                      onPressed: _canContinue && !_isContinuing
                          ? _continue
                          : null,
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

class _AddParcelsTopBar extends StatelessWidget {
  const _AddParcelsTopBar({required this.onProfileTap});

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

class _ExploitationMapMarker extends StatelessWidget {
  const _ExploitationMapMarker();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Text(
            'Exploitation',
            style: TextStyle(
              color: AppColors.primaryDark,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const AgriMapPin(size: 32),
      ],
    );
  }
}

class _InstructionCard extends StatelessWidget {
  const _InstructionCard({
    required this.targetCount,
    required this.definedCount,
    required this.draftCount,
    required this.draftAreaHa,
  });

  final int targetCount;
  final int definedCount;
  final int draftCount;
  final double? draftAreaHa;

  @override
  Widget build(BuildContext context) {
    final area = draftAreaHa;
    final message = area == null
        ? 'Dessinez les limites GPS de la parcelle dans l’ordre. $definedCount/$targetCount parcelles.'
        : '$draftCount points - superficie estimée ${area.toStringAsFixed(2)} ha';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
          const Icon(Icons.edit, color: Color(0xFF0D9CE8), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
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

class _MapBottomControls extends StatelessWidget {
  const _MapBottomControls({
    required this.showDraft,
    required this.canFinish,
    required this.tool,
    required this.onUndo,
    required this.onClear,
    required this.onFinish,
    required this.onToolChanged,
  });

  final bool showDraft;
  final bool canFinish;
  final ParcelTool tool;
  final VoidCallback onUndo;
  final VoidCallback onClear;
  final VoidCallback onFinish;
  final ValueChanged<ParcelTool> onToolChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 318;

        if (!showDraft) {
          return Align(
            alignment: Alignment.bottomRight,
            child: _ToolSwitcher(tool: tool, onChanged: onToolChanged),
          );
        }

        final draftControls = _DraftControls(
          canFinish: canFinish,
          onUndo: onUndo,
          onClear: onClear,
          onFinish: onFinish,
          fullWidth: compact,
        );

        if (compact) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.bottomRight,
                child: _ToolSwitcher(tool: tool, onChanged: onToolChanged),
              ),
              const SizedBox(height: 8),
              draftControls,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            draftControls,
            const SizedBox(width: 8),
            const Spacer(),
            _ToolSwitcher(tool: tool, onChanged: onToolChanged),
          ],
        );
      },
    );
  }
}

class _DraftControls extends StatelessWidget {
  const _DraftControls({
    required this.canFinish,
    required this.onUndo,
    required this.onClear,
    required this.onFinish,
    this.fullWidth = false,
  });

  final bool canFinish;
  final VoidCallback onUndo;
  final VoidCallback onClear;
  final VoidCallback onFinish;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : 172,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 34,
            child: FilledButton(
              onPressed: canFinish ? onFinish : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: Colors.white24,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                textStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Terminer parcelle'),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _MiniToolButton(label: 'Annuler', onTap: onUndo),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: _MiniToolButton(label: 'Effacer', onTap: onClear),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniToolButton extends StatelessWidget {
  const _MiniToolButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 25,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ToolSwitcher extends StatelessWidget {
  const _ToolSwitcher({required this.tool, required this.onChanged});

  final ParcelTool tool;
  final ValueChanged<ParcelTool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 144,
      height: 62,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ToolButton(
              icon: Icons.check_circle,
              label: 'Sélectionner',
              active: tool == ParcelTool.select,
              onTap: () => onChanged(ParcelTool.select),
            ),
          ),
          Expanded(
            child: _ToolButton(
              icon: Icons.edit,
              label: 'Libre',
              active: tool == ParcelTool.draw,
              onTap: () => onChanged(ParcelTool.draw),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: active ? const Color(0xFF0D9CE8) : Colors.white70,
            size: 22,
          ),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: active ? Colors.white : Colors.white70,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewParcelList extends StatelessWidget {
  const _NewParcelList({required this.parcels, required this.onRemove});

  final List<FarmParcel> parcels;
  final ValueChanged<FarmParcel> onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 158,
      constraints: const BoxConstraints(maxWidth: 158),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final parcel in parcels)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      '${parcel.name} - ${parcel.areaHa.toStringAsFixed(2)} ha',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => onRemove(parcel),
                  icon: const Icon(Icons.close, color: Colors.white, size: 14),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ParcelCheckMarker extends StatelessWidget {
  const _ParcelCheckMarker({required this.saved});

  final bool saved;

  @override
  Widget build(BuildContext context) {
    return AgriMapPin.icon(
      icon: Icons.check_rounded,
      size: 32,
      color: saved ? AppColors.primary : const Color(0xFF0D9CE8),
    );
  }
}

class _DraftPointMarker extends StatelessWidget {
  const _DraftPointMarker({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return AgriMapPin.number(number: number, size: 30);
  }
}
