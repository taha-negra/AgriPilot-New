import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../agri_map_controls.dart';
import '../satellite_map_layers.dart';

/// Champs vus par satellite, contours tracés dessus, pour les écrans qui
/// précèdent la connexion. C'est une image : elle ne se manipule pas et ne
/// montre les données de personne.
class FieldsSatelliteView extends StatefulWidget {
  const FieldsSatelliteView({
    super.key,
    this.padding = const EdgeInsets.all(24),
    this.tileLayers,
  });

  /// Espace à laisser libre autour des contours.
  final EdgeInsets padding;

  /// Fond de carte. Les images satellite par défaut.
  final List<Widget>? tileLayers;

  @override
  State<FieldsSatelliteView> createState() => _FieldsSatelliteViewState();
}

class _FieldsSatelliteViewState extends State<FieldsSatelliteView> {
  final _controller = MapController();
  Size? _size;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Recadre quand la place change : téléphone tourné, fenêtre agrandie.
  void _keepFramed(MapCamera camera, Size size) {
    final resized = _size != null && _size != size;
    _size = size;
    if (!resized) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.move(camera.center, camera.zoom);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Parcelles agricoles vues par satellite',
      excludeSemantics: true,
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => _buildMap(constraints.biggest),
        ),
      ),
    );
  }

  Widget _buildMap(Size size) {
    final camera = agriMapCameraFor(
      CameraFit.coordinates(
        coordinates: [for (final field in _fields.take(3)) ...field],
        padding: widget.padding,
        maxZoom: 18,
      ),
      size,
    );
    _keepFramed(camera, size);
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: camera.center,
            initialZoom: camera.zoom,
            backgroundColor: AppColors.primaryDark,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            ...widget.tileLayers ?? [satelliteImageLayer()],
            PolygonLayer(
              polygons: [
                for (final field in _fields.skip(1))
                  Polygon(
                    points: field,
                    borderColor: AppColors.white,
                    borderStrokeWidth: 2,
                  ),
                Polygon(
                  points: _fields.first,
                  borderColor: AppColors.saffron,
                  borderStrokeWidth: 4,
                ),
              ],
            ),
          ],
        ),
        // Le fournisseur des images demande à être cité.
        Positioned(
          right: 8,
          top: 6 + MediaQuery.paddingOf(context).top,
          child: Text(
            'Images Esri',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

/// Contours de champs voisins. Le premier est mis en avant ; les trois premiers
/// servent au cadrage.
const _fields = [
  [
    LatLng(33.80805, -5.36541),
    LatLng(33.80795, -5.36434),
    LatLng(33.80655, -5.36382),
    LatLng(33.80648, -5.36512),
  ],
  [
    LatLng(33.80645, -5.3651),
    LatLng(33.80654, -5.36381),
    LatLng(33.80545, -5.36329),
    LatLng(33.80568, -5.36499),
  ],
  [
    LatLng(33.80676, -5.36629),
    LatLng(33.80694, -5.36538),
    LatLng(33.80591, -5.36522),
    LatLng(33.8059, -5.36616),
  ],
  [
    LatLng(33.8071, -5.36399),
    LatLng(33.80701, -5.36281),
    LatLng(33.80625, -5.36237),
    LatLng(33.80621, -5.36355),
  ],
  [
    LatLng(33.8062, -5.36355),
    LatLng(33.80624, -5.36236),
    LatLng(33.80549, -5.36195),
    LatLng(33.8054, -5.36324),
  ],
];
