import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'agri_map_controls.dart';

List<Widget> satelliteMapLayers() {
  return [
    TileLayer(
      urlTemplate:
          'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      userAgentPackageName: 'com.agrisense.mobile',
      maxNativeZoom: agriSatelliteNativeMaxZoom,
      maxZoom: agriMapMaxZoom,
      keepBuffer: 2,
      panBuffer: 1,
    ),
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
        ),
      ),
    ),
    IgnorePointer(
      child: Opacity(
        opacity: 0.92,
        child: TileLayer(
          urlTemplate:
              'https://{s}.basemaps.cartocdn.com/rastertiles/voyager_only_labels/{z}/{x}/{y}.png',
          subdomains: const ['a', 'b', 'c', 'd'],
          userAgentPackageName: 'com.agrisense.mobile',
          maxNativeZoom: agriLabelNativeMaxZoom,
          maxZoom: agriMapMaxZoom,
          keepBuffer: 2,
          panBuffer: 1,
        ),
      ),
    ),
  ];
}
