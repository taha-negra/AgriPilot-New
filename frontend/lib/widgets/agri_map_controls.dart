import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';

const double agriMapMinZoom = 3;
const double agriMapMaxZoom = 19;
const double agriMapDefaultZoomStep = 1;
const int agriSatelliteNativeMaxZoom = 18;
const int agriLabelNativeMaxZoom = 18;

const agriMapInteractionOptions = InteractionOptions(
  flags:
      InteractiveFlag.drag |
      InteractiveFlag.pinchZoom |
      InteractiveFlag.doubleTapZoom |
      InteractiveFlag.scrollWheelZoom,
);

double clampAgriMapZoom(double zoom) {
  return zoom.clamp(agriMapMinZoom, agriMapMaxZoom).toDouble();
}

void moveAgriMap(
  MapController controller, {
  required LatLng center,
  required double zoom,
}) {
  controller.move(center, clampAgriMapZoom(zoom));
}

/// Cadrage d'une carte de taille [size], calculé avant de la créer : elle
/// demande ainsi tout de suite les bonnes images.
MapCamera agriMapCameraFor(CameraFit fit, Size size) {
  return fit.fit(
    MapCamera(
      crs: const Epsg3857(),
      center: const LatLng(0, 0),
      zoom: 15,
      rotation: 0,
      nonRotatedSize: size,
      minZoom: agriMapMinZoom,
      maxZoom: agriMapMaxZoom,
    ),
  );
}

class AgriMapZoomControls extends StatelessWidget {
  const AgriMapZoomControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    this.buttonSize = 40,
    this.iconSize = 22,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final double buttonSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ZoomButton(
            tooltip: 'Zoomer',
            icon: Icons.add,
            onTap: onZoomIn,
            size: buttonSize,
            iconSize: iconSize,
          ),
          Container(width: buttonSize, height: 1, color: AppColors.border),
          _ZoomButton(
            tooltip: 'Dézoomer',
            icon: Icons.remove,
            onTap: onZoomOut,
            size: buttonSize,
            iconSize: iconSize,
          ),
        ],
      ),
    );
  }
}

class AgriMapSquareButton extends StatelessWidget {
  const AgriMapSquareButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.size = 38,
    this.iconSize = 19,
    this.iconColor = AppColors.primaryDark,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
        ),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    required this.size,
    required this.iconSize,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: AppColors.primaryDark, size: iconSize),
        ),
      ),
    );
  }
}
