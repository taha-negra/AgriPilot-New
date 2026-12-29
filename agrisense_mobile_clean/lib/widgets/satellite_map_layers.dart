import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'agri_map_controls.dart';

/// Affiche chaque image dès qu'elle arrive : un fondu interrompu, quand la page
/// est masquée pendant le chargement, laisserait la carte vide.
const _tileDisplay = TileDisplay.instantaneous();

const _satelliteUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

/// Adresse d'une image satellite, pour les vignettes.
String satelliteImageUrl({required int x, required int y, required int zoom}) {
  return _satelliteUrl
      .replaceFirst('{z}', '$zoom')
      .replaceFirst('{y}', '$y')
      .replaceFirst('{x}', '$x');
}

/// Images satellite seules, sans routes ni noms de lieux.
Widget satelliteImageLayer() {
  return TileLayer(
    urlTemplate: _satelliteUrl,
    userAgentPackageName: 'com.agrisense.mobile',
    maxNativeZoom: agriSatelliteNativeMaxZoom,
    maxZoom: agriMapMaxZoom,
    keepBuffer: 2,
    panBuffer: 1,
    tileDisplay: _tileDisplay,
  );
}

List<Widget> satelliteMapLayers() {
  return [
    satelliteImageLayer(),
    IgnorePointer(
      child: Opacity(
        opacity: 0.58,
        child: TileLayer(
          urlTemplate:
              'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: 'com.agrisense.mobile',
          maxNativeZoom: agriSatelliteNativeMaxZoom,
          maxZoom: agriMapMaxZoom,
          keepBuffer: 2,
          panBuffer: 1,
          tileDisplay: _tileDisplay,
        ),
      ),
    ),
    // Noms de lieux : couche Esri, sans cle. La couche CARTO utilisee avant
    // exige une cle et imprime « API KEY REQUIRED » sur la carte.
    IgnorePointer(
      child: Opacity(
        opacity: 0.92,
        child: TileLayer(
          urlTemplate:
              'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: 'com.agrisense.mobile',
          maxNativeZoom: agriLabelNativeMaxZoom,
          maxZoom: agriMapMaxZoom,
          keepBuffer: 2,
          panBuffer: 1,
          tileDisplay: _tileDisplay,
        ),
      ),
    ),
  ];
}
