import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/crop_colors.dart';
import '../../utils/format_helpers.dart';
import '../agri_map_controls.dart';
import '../agri_row_menu.dart';
import '../parcel_plan/farm_plan_parcel.dart';
import '../parcel_plan/parcel_geometry.dart';
import '../photo_choices.dart';
import '../satellite_map_layers.dart';
import '../task_status.dart';

/// Ce que la carte écrit sur les parcelles, au choix.
enum FarmMapTopic {
  names('Noms'),
  areas('Surfaces'),
  crops('Cultures'),
  tasks('Travaux'),
  margins('Marges');

  const FarmMapTopic(this.label);

  final String label;

  bool isKnownFor(FarmPlanParcel parcel) => switch (this) {
    names => true,
    areas => parcel.areaHa != null,
    crops => (parcel.crop ?? '').trim().isNotEmpty,
    tasks => parcel.task != null,
    margins => parcel.margin != null,
  };

  String textOn(FarmPlanParcel parcel) {
    if (!isKnownFor(parcel)) {
      return switch (this) {
        crops => 'Sans culture',
        tasks => 'Rien à faire',
        margins => 'Sans mouvement',
        _ => '–',
      };
    }
    return switch (this) {
      names => parcel.shortName,
      areas => formatHectares(parcel.areaHa),
      crops => parcel.crop!.trim(),
      tasks =>
        parcel.taskStatus == TaskStatus.late
            ? '${parcel.task}, en retard'
            : parcel.task!,
      margins => formatMoney(parcel.margin, decimals: 0),
    };
  }

  Color? tintOn(FarmPlanParcel parcel) {
    if (!isKnownFor(parcel)) return null;
    return switch (this) {
      crops => CropColors.of(parcel.crop).color,
      tasks => parcel.taskStatus?.color,
      margins => parcel.margin! < 0 ? AppColors.error : AppColors.leaf,
      _ => null,
    };
  }
}

/// Vue satellite de l'exploitation, parcelles tracées dessus.
///
/// Toucher une parcelle la sélectionne ; la toucher à nouveau l'ouvre.
///
/// La carte n'est créée qu'au premier affichage de son onglet : les images ne
/// sont pas téléchargées tant que personne ne les regarde.
class FarmSatelliteMap extends StatefulWidget {
  const FarmSatelliteMap({
    super.key,
    required this.controller,
    required this.parcels,
    required this.selectedIndex,
    required this.onSelect,
    required this.onOpen,
    this.showZoomControls = false,
    this.tileLayers,
  });

  final MapController controller;

  /// Parcelles dont le contour est connu. Au moins une.
  final List<FarmPlanParcel> parcels;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onOpen;
  final bool showZoomControls;

  /// Fond de carte. Les images satellite par défaut.
  final List<Widget>? tileLayers;

  /// Sans zoom à la molette, qui empêcherait de faire défiler la page.
  static const _interaction = InteractionOptions(
    flags:
        InteractiveFlag.drag |
        InteractiveFlag.pinchZoom |
        InteractiveFlag.doubleTapZoom,
  );

  /// Laisse la place du choix, en haut, et du bandeau de sélection, en bas.
  static const _farmPadding = EdgeInsets.fromLTRB(36, 66, 36, 92);
  static const _parcelPadding = EdgeInsets.fromLTRB(64, 72, 64, 108);

  static void showParcel(MapController controller, List<LatLng> points) {
    controller.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: _parcelPadding,
        maxZoom: 18,
      ),
    );
  }

  @override
  State<FarmSatelliteMap> createState() => _FarmSatelliteMapState();
}

class _FarmSatelliteMapState extends State<FarmSatelliteMap> {
  bool _hasBeenVisible = false;
  FarmMapTopic _chosen = FarmMapTopic.names;

  /// Ce qui était écrit avant [_chosen], le temps du passage.
  FarmMapTopic? _before;

  void _choose(FarmMapTopic topic) {
    if (topic == _chosen) return;
    setState(() {
      _before = _chosen;
      _chosen = topic;
    });
  }

  MapController get controller => widget.controller;
  List<FarmPlanParcel> get parcels => widget.parcels;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hasBeenVisible = _hasBeenVisible || Visibility.of(context);
  }

  CameraFit get _wholeFarm => CameraFit.coordinates(
    coordinates: [for (final parcel in parcels) ...parcel.points],
    padding: FarmSatelliteMap._farmPadding,
    maxZoom: 18,
  );

  int? _parcelAt(LatLng position) {
    for (var i = 0; i < parcels.length; i += 1) {
      final outline = ParcelGeometry.toMeters(parcels[i].points, position);
      if (ParcelGeometry.contains(outline, Offset.zero)) return i;
    }
    return null;
  }

  void _zoomBy(double step) {
    final camera = controller.camera;
    moveAgriMap(controller, center: camera.center, zoom: camera.zoom + step);
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasBeenVisible) return const SizedBox.expand();
    return LayoutBuilder(
      builder: (context, constraints) => _buildMap(constraints.biggest),
    );
  }

  Widget _buildMap(Size size) {
    final selected = widget.selectedIndex.clamp(0, parcels.length - 1).toInt();
    final onSelect = widget.onSelect;
    final onOpen = widget.onOpen;
    final camera = agriMapCameraFor(_wholeFarm, size);
    final topics = [
      for (final topic in FarmMapTopic.values)
        if (parcels.any(topic.isKnownFor)) topic,
    ];
    final topic = topics.contains(_chosen) ? _chosen : FarmMapTopic.names;
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: camera.center,
            initialZoom: camera.zoom,
            minZoom: agriMapMinZoom,
            maxZoom: agriMapMaxZoom,
            backgroundColor: AppColors.primaryDark,
            interactionOptions: FarmSatelliteMap._interaction,
            onTap: (_, position) {
              final index = _parcelAt(position);
              if (index == null) return;
              index == selected ? onOpen(index) : onSelect(index);
            },
          ),
          children: [
            ...widget.tileLayers ?? satelliteMapLayers(),
            _passing(
              'contours',
              topic,
              (part) => PolygonLayer(
                polygons: [
                  _veil(),
                  for (var i = 0; i < parcels.length; i += 1)
                    if (i != selected) _outline(parcels[i], topic, part),
                  _outline(parcels[selected], topic, part, isSelected: true),
                ],
              ),
            ),
            _passing(
              'textes',
              topic,
              (part) => Opacity(
                opacity: part < 0.4 ? 1 - part / 0.4 : (part - 0.4) / 0.6,
                child: _ParcelNotes(
                  parcels: parcels,
                  selected: selected,
                  topic: part < 0.4 ? _before! : topic,
                ),
              ),
            ),
          ],
        ),
        if (topics.length > 1)
          Positioned(
            top: 12,
            left: 12,
            child: size.width >= 540
                ? PhotoChoices(
                    labels: [for (final topic in topics) topic.label],
                    selected: topics.indexOf(topic),
                    onChanged: (index) => _choose(topics[index]),
                  )
                : _TopicMenu(
                    topics: topics,
                    selected: topic,
                    onChanged: _choose,
                  ),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: Column(
            children: [
              AgriMapSquareButton(
                tooltip: 'Voir toutes les parcelles',
                icon: Icons.zoom_out_map_rounded,
                size: 44,
                iconSize: 22,
                onTap: () => controller.fitCamera(_wholeFarm),
              ),
              if (widget.showZoomControls) ...[
                const SizedBox(height: 8),
                AgriMapZoomControls(
                  buttonSize: 44,
                  onZoomIn: () => _zoomBy(agriMapDefaultZoomStep),
                  onZoomOut: () => _zoomBy(-agriMapDefaultZoomStep),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _SelectedParcelBar(
                parcel: parcels[selected],
                onPrevious: selected > 0 ? () => onSelect(selected - 1) : null,
                onNext: selected < parcels.length - 1
                    ? () => onSelect(selected + 1)
                    : null,
                onOpen: () => onOpen(selected),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Couche redessinée pendant qu'une information remplace l'autre.
  Widget _passing(
    String name,
    FarmMapTopic topic,
    Widget Function(double part) layer,
  ) {
    if (_before == null) return layer(1);
    return TweenAnimationBuilder<double>(
      key: ValueKey((name, topic)),
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeOut,
      builder: (_, part, _) => layer(part),
    );
  }

  /// Assombrit tout ce qui n'est pas une parcelle de l'exploitation.
  Polygon _veil() {
    final points = [for (final parcel in parcels) ...parcel.points];
    final bounds = LatLngBounds.fromPoints(points);
    const around = 0.5;
    return Polygon(
      points: [
        LatLng(bounds.north + around, bounds.west - around),
        LatLng(bounds.north + around, bounds.east + around),
        LatLng(bounds.south - around, bounds.east + around),
        LatLng(bounds.south - around, bounds.west - around),
      ],
      holePointsList: [for (final parcel in parcels) parcel.points],
      color: AppColors.veil.withValues(alpha: 0.45),
    );
  }

  Polygon _outline(
    FarmPlanParcel parcel,
    FarmMapTopic topic,
    double part, {
    bool isSelected = false,
  }) {
    Color? fill(FarmMapTopic topic) =>
        topic.tintOn(parcel)?.withValues(alpha: 0.5) ??
        (isSelected ? AppColors.white.withValues(alpha: 0.12) : null);
    return Polygon(
      points: parcel.points,
      color: Color.lerp(fill(_before ?? topic), fill(topic), part),
      borderColor: AppColors.white,
      borderStrokeWidth: isSelected ? 3.5 : 1.5,
    );
  }
}

/// Ce qui est écrit sur les parcelles. Quand deux textes se touchent, seul le
/// premier reste ; la parcelle sélectionnée garde toujours le sien.
class _ParcelNotes extends StatelessWidget {
  const _ParcelNotes({
    required this.parcels,
    required this.selected,
    required this.topic,
  });

  final List<FarmPlanParcel> parcels;
  final int selected;
  final FarmMapTopic topic;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final taken = <Rect>[];
    final markers = <Marker>[];
    for (final index in [
      selected,
      for (var i = 0; i < parcels.length; i += 1)
        if (i != selected) i,
    ]) {
      final point = ParcelGeometry.centerOf(parcels[index].points);
      final text = topic.textOn(parcels[index]);
      final area = Rect.fromCenter(
        center: camera.latLngToScreenOffset(point),
        width: _ParcelNote.widthOf(text, textScaler),
        height: 26,
      );
      if (taken.any(area.overlaps)) continue;
      taken.add(area);
      markers.add(
        Marker(
          point: point,
          width: _ParcelNote.maxWidth,
          height: 26,
          child: IgnorePointer(
            child: _ParcelNote(text, isSelected: index == selected),
          ),
        ),
      );
    }
    return MarkerLayer(markers: markers);
  }
}

class _ParcelNote extends StatelessWidget {
  const _ParcelNote(this.text, {required this.isSelected});

  static const maxWidth = 200.0;
  static const _side = 7.0;

  static double widthOf(String text, TextScaler textScaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: AppTextStyles.labelSmall),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width + 2 * _side;
    painter.dispose();
    return width.clamp(0, maxWidth);
  }

  final String text;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.white,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 3),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              color: isSelected ? AppColors.white : AppColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// Le même choix que [PhotoChoices], replié en un bouton sur une petite carte.
class _TopicMenu extends StatelessWidget {
  const _TopicMenu({
    required this.topics,
    required this.selected,
    required this.onChanged,
  });

  final List<FarmMapTopic> topics;
  final FarmMapTopic selected;
  final ValueChanged<FarmMapTopic> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<FarmMapTopic>(
        tooltip: 'Choisir ce que la carte montre',
        initialValue: selected,
        position: PopupMenuPosition.under,
        onSelected: onChanged,
        itemBuilder: (_) => [
          for (final topic in topics)
            PopupMenuItem(value: topic, child: Text(topic.label)),
        ],
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(selected.label, style: AppTextStyles.titleSmall),
                const Icon(
                  Icons.expand_more,
                  size: 20,
                  color: AppColors.primaryDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedParcelBar extends StatelessWidget {
  const _SelectedParcelBar({
    required this.parcel,
    required this.onPrevious,
    required this.onNext,
    required this.onOpen,
  });

  final FarmPlanParcel parcel;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final crop = (parcel.crop ?? '').trim();
    final phone = AppSpacing.isPhone(context);
    final arrow = phone ? AgriRowMenu.tightStyle : null;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Parcelle précédente',
              style: arrow,
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
              color: AppColors.primaryDark,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    // Le même nom que sur la carte, juste au-dessus.
                    phone ? parcel.shortName : parcel.name,
                    maxLines: phone ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleSmall,
                  ),
                  Text(
                    [
                      if (parcel.areaHa != null) formatHectares(parcel.areaHa),
                      crop.isEmpty ? 'sans culture' : crop,
                    ].join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: phone
                        ? AppTextStyles.labelSmall
                        : AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onOpen,
              style: phone
                  ? TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    )
                  : null,
              child: const Text('Ouvrir'),
            ),
            IconButton(
              tooltip: 'Parcelle suivante',
              style: arrow,
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
              color: AppColors.primaryDark,
            ),
          ],
        ),
      ),
    );
  }
}
