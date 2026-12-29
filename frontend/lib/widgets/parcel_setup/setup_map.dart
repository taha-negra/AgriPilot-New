import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../models/farm_parcel.dart';
import '../../models/location_choice.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../agri_map_controls.dart';
import '../agri_map_pin.dart';
import '../agri_snackbar.dart';
import '../parcel_plan/parcel_geometry.dart';
import '../place_search_bar.dart';
import '../satellite_map_layers.dart';
import '../welcome/terrain_view.dart';
import 'outline_draft.dart';
import 'outline_editor.dart';
import '../../models/country.dart';
import '../../utils/french_text.dart';

/// Demande sa position à l'appareil.
typedef Locate = Future<LocationChoice> Function();

/// Position de l'appareil, ou `null` après avoir dit ce qui l'empêche.
Future<LatLng?> locateOrExplain(BuildContext context, Locate? locate) async {
  try {
    final found =
        await (locate ?? AppLocationService().determineCurrentLocation)();
    if (found.hasCoordinates) return LatLng(found.latitude!, found.longitude!);
  } on AppLocationException catch (error) {
    if (context.mounted) {
      AgriSnackBar.show(context, error.message, type: AgriSnackType.warning);
    }
    return null;
  } on TimeoutException {
    // Même message que ci-dessous.
  } catch (error) {
    debugPrint('Position introuvable : $error');
  }
  if (context.mounted) {
    AgriSnackBar.show(
      context,
      'Position introuvable. Cherchez un lieu ou déplacez la carte.',
      type: AgriSnackType.warning,
    );
  }
  return null;
}

/// Carte de l'inscription : placer la ferme, tracer une parcelle, revoir les
/// parcelles déjà tracées.
class SetupMap extends StatefulWidget {
  const SetupMap({
    super.key,
    required this.controller,
    required this.initialCenter,
    required this.initialZoom,
    this.parcels = const [],
    this.draft,
    this.isDraftLocked = false,
    this.pin,
    this.onTap,
    this.onParcelTap,
    this.onCloseOutline,
    this.onPlaceFound,
    this.locate,
    this.tileLayers,
  });

  /// Le pays entier, quand aucune position n'est encore connue.
  static LatLng get country => Country.current.center;
  static double get countryZoom => Country.current.zoom;
  static const fieldZoom = 16.0;

  final MapController controller;
  final LatLng initialCenter;
  final double initialZoom;

  /// Parcelles à montrer autour du tracé, sans celle qu'on modifie.
  final List<FarmParcel> parcels;

  /// Contour à tracer ou à corriger.
  final OutlineDraft? draft;

  /// Le contour est fini : il s'éclaire et ne se modifie plus.
  final bool isDraftLocked;

  /// Emplacement de la ferme.
  final LatLng? pin;

  final ValueChanged<LatLng>? onTap;
  final ValueChanged<FarmParcel>? onParcelTap;
  final VoidCallback? onCloseOutline;

  /// Un lieu a été trouvé, par la recherche ou par la position de l'appareil.
  final ValueChanged<LatLng>? onPlaceFound;

  final Locate? locate;

  /// Fond de carte. Les images satellite par défaut.
  final List<Widget>? tileLayers;

  /// Cadre [points] dans la carte. [still] : la carte n'a pas de boutons, sur
  /// téléphone, et les parcelles peuvent prendre toute la place.
  static void show(
    MapController controller,
    Iterable<LatLng> points, {
    bool still = false,
  }) {
    if (points.isEmpty) return;
    controller.fitCamera(
      CameraFit.coordinates(
        coordinates: points.toList(),
        // La longueur des côtés s'écrit en dehors du contour : elle ne doit pas
        // passer sous les boutons.
        padding: controller.camera.nonRotatedSize.width < 600
            ? (still
                  ? const EdgeInsets.fromLTRB(54, 34, 54, 34)
                  : const EdgeInsets.fromLTRB(44, 76, 96, 48))
            : const EdgeInsets.fromLTRB(48, 64, 60, 40),
        maxZoom: 18,
      ),
    );
  }

  @override
  State<SetupMap> createState() => _SetupMapState();
}

class _SetupMapState extends State<SetupMap> {
  final _cursor = ValueNotifier<LatLng?>(null);
  final _focus = FocusNode(debugLabel: 'Carte de tracé');
  LatLng? _device;
  bool _locating = false;

  MapController get _controller => widget.controller;
  bool get _tracing => widget.draft != null && !widget.draft!.isClosed;

  @override
  void dispose() {
    _cursor.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _handleTap(TapPosition position, LatLng point) {
    final draft = widget.draft;
    if (draft != null && !draft.isClosed) {
      final at = position.relative;
      draft.add(
        at == null
            ? point
            : OutlineEditor.positionAt(_controller.camera, at, [
                for (final parcel in widget.parcels) parcel.points,
              ]),
      );
      return;
    }
    draft?.select(null);
    if (widget.onParcelTap case final onParcelTap?) {
      for (final parcel in widget.parcels) {
        if (parcel.containsPoint(point)) return onParcelTap(parcel);
      }
    }
    widget.onTap?.call(point);
  }

  void _show(LatLng point) {
    moveAgriMap(_controller, center: point, zoom: SetupMap.fieldZoom);
    widget.onPlaceFound?.call(point);
  }

  Future<void> _locateDevice() async {
    if (_locating) return;
    setState(() => _locating = true);
    final found = await locateOrExplain(context, widget.locate);
    if (!mounted) return;
    setState(() {
      _locating = false;
      _device = found ?? _device;
    });
    if (found != null) _show(found);
  }

  void _zoomBy(double step) {
    final camera = _controller.camera;
    moveAgriMap(_controller, center: camera.center, zoom: camera.zoom + step);
  }

  Map<ShortcutActivator, VoidCallback> _shortcuts(OutlineDraft draft) {
    void remove() => draft.canRemoveSelected ? draft.removeSelected() : null;
    return {
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): draft.undo,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): draft.undo,
      const SingleActivator(LogicalKeyboardKey.delete): remove,
      const SingleActivator(LogicalKeyboardKey.backspace): remove,
      const SingleActivator(LogicalKeyboardKey.enter): () {
        if (draft.canClose) widget.onCloseOutline?.call();
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final still = StillMap.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        CallbackShortcuts(
          bindings: draft == null ? const {} : _shortcuts(draft),
          child: draft == null
              ? _map(null)
              : ListenableBuilder(
                  listenable: draft,
                  builder: (_, _) => _map(draft),
                ),
        ),
        if (!still) ...[
          Positioned(
            top: 12,
            left: 12,
            right: wide ? null : 68,
            width: wide ? 320 : null,
            child: AgriPlaceSearchBar(
              near: widget.initialZoom > 10 ? widget.initialCenter : null,
              hint: 'Chercher un lieu',
              onSelected: (place) => _show(place.point),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Column(
              spacing: 8,
              children: [
                if (_locating)
                  const _Waiting()
                else
                  AgriMapSquareButton(
                    tooltip: 'Aller à ma position',
                    icon: Icons.my_location,
                    size: 44,
                    iconSize: 21,
                    onTap: _locateDevice,
                  ),
                AgriMapZoomControls(
                  buttonSize: 44,
                  onZoomIn: () => _zoomBy(agriMapDefaultZoomStep),
                  onZoomOut: () => _zoomBy(-agriMapDefaultZoomStep),
                ),
                if (widget.parcels.isNotEmpty)
                  AgriMapSquareButton(
                    tooltip: 'Voir toutes les parcelles',
                    icon: Icons.zoom_out_map_rounded,
                    size: 44,
                    iconSize: 21,
                    onTap: () => SetupMap.show(_controller, [
                      for (final parcel in widget.parcels) ...parcel.points,
                      ...?draft?.points,
                    ]),
                  ),
              ],
            ),
          ),
        ],
        const Positioned(left: 12, bottom: 8, child: EsriCredit()),
      ],
    );
  }

  Widget _map(OutlineDraft? draft) {
    final placing = _tracing || widget.onTap != null;
    return MouseRegion(
      cursor: placing ? SystemMouseCursors.precise : MouseCursor.defer,
      onExit: (_) => _cursor.value = null,
      child: FlutterMap(
        mapController: _controller,
        options: MapOptions(
          initialCenter: widget.initialCenter,
          initialZoom: widget.initialZoom,
          minZoom: agriMapMinZoom,
          maxZoom: agriMapMaxZoom,
          backgroundColor: AppColors.primaryDark,
          interactionOptions: InteractionOptions(
            // Le zoom par double touche retarderait chaque point posé, et
            // deux points rapprochés déplaceraient la carte.
            flags: placing
                ? InteractiveFlag.drag |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.scrollWheelZoom
                : agriMapInteractionOptions.flags,
            keyboardOptions: KeyboardOptions(
              focusNode: _focus,
              autofocus: false,
            ),
          ),
          onTap: _handleTap,
          onPointerDown: (_, _) => _focus.requestFocus(),
          onPointerHover: (_, point) => _cursor.value = point,
        ),
        children: [
          ...widget.tileLayers ?? satelliteMapLayers(),
          if (widget.parcels.isNotEmpty)
            _KnownParcels(parcels: widget.parcels, muted: draft != null),
          if (draft != null)
            OutlineEditor(
              draft: draft,
              cursor: _cursor,
              onClose: () => widget.onCloseOutline?.call(),
              neighbours: [for (final parcel in widget.parcels) parcel.points],
              spotlight: widget.isDraftLocked,
              locked: widget.isDraftLocked,
            ),
          MarkerLayer(
            markers: [
              if (_device case final device?)
                Marker(
                  point: device,
                  width: 20,
                  height: 20,
                  child: const IgnorePointer(child: _DeviceDot()),
                ),
              if (widget.pin case final pin?)
                Marker(
                  point: pin,
                  width: 44,
                  height: 60,
                  alignment: Alignment.topCenter,
                  child: IgnorePointer(
                    child: AgriMapPin.icon(icon: Icons.home, size: 44),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Carte qui défile avec la page et ne répond pas au doigt : elle se montre sans
/// recherche ni boutons.
class StillMap extends InheritedWidget {
  const StillMap({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StillMap>() != null;

  @override
  bool updateShouldNotify(StillMap oldWidget) => false;
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(6),
      child: const SizedBox.square(
        dimension: 44,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

/// Position de l'appareil.
class _DeviceDot extends StatelessWidget {
  const _DeviceDot();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.info,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 3),
      ),
    );
  }
}

/// Parcelles déjà tracées, avec leur nom.
class _KnownParcels extends StatelessWidget {
  const _KnownParcels({required this.parcels, required this.muted});

  final List<FarmParcel> parcels;

  /// Plus discrètes pendant le tracé d'une autre.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _KnownParcelsPainter(
          parcels: parcels,
          muted: muted,
          camera: MapCamera.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        ),
      ),
    );
  }
}

class _KnownParcelsPainter extends CustomPainter {
  const _KnownParcelsPainter({
    required this.parcels,
    required this.muted,
    required this.camera,
    required this.textScaler,
  });

  final List<FarmParcel> parcels;
  final bool muted;
  final MapCamera camera;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final names = <(String, Offset)>[];
    for (final parcel in parcels) {
      final outline = [
        for (final point in parcel.points) camera.latLngToScreenOffset(point),
      ];
      if (outline.length < 3) continue;
      final field = ParcelGeometry.pathOf(outline);
      canvas
        ..drawPath(
          field,
          Paint()..color = AppColors.white.withValues(alpha: muted ? .06 : .14),
        )
        ..drawPath(
          field,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..color = AppColors.veil.withValues(alpha: 0.35),
        )
        ..drawPath(field, terrainLine(muted ? 1.5 : 2, muted ? 0.75 : 1));
      names.add((
        shortParcelName(parcel.name),
        ParcelGeometry.centroidOf(outline),
      ));
    }
    // Après tous les contours, pour qu'aucun ne barre un nom.
    final taken = <Rect>[];
    for (final (name, center) in names) {
      _name(canvas, name, center, taken);
    }
  }

  void _name(Canvas canvas, String name, Offset center, List<Rect> taken) {
    final label = TextPainter(
      text: TextSpan(
        text: name,
        style: AppTextStyles.labelSmall.copyWith(color: AppColors.text),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler.clamp(maxScaleFactor: 1.3),
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 130);
    final box = Rect.fromCenter(
      center: center,
      width: label.width + 14,
      height: label.height + 6,
    );
    // Quand deux noms se touchent, seul le premier reste.
    if (!taken.any(box.overlaps)) {
      taken.add(box);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = AppColors.white.withValues(alpha: muted ? 0.8 : 1),
      );
      label.paint(canvas, box.topLeft + const Offset(7, 3));
    }
    label.dispose();
  }

  @override
  bool shouldRepaint(_KnownParcelsPainter oldDelegate) => true;
}
