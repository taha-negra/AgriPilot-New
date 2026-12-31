import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../filahapilot_mark.dart';
import '../satellite_photo.dart';
import 'sample_farm.dart';
import 'terrain_notes.dart';
import 'terrain_view.dart';

enum _Mode { sample, tracing, traced }

/// Ouverture de la page publique : la photo satellite, et le geste qui résume
/// l'application. Le visiteur peut mesurer un champ sans créer de compte.
class WelcomeHero extends StatefulWidget {
  const WelcomeHero({
    super.key,
    required this.height,
    required this.wide,
    required this.onLogin,
    required this.onRegister,
    required this.onFeatures,
    required this.onSteps,
    required this.onAbout,
  });

  final double height;
  final bool wide;
  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final VoidCallback onFeatures;
  final VoidCallback onSteps;
  final VoidCallback onAbout;

  @override
  State<WelcomeHero> createState() => _WelcomeHeroState();
}

class _WelcomeHeroState extends State<WelcomeHero> with PhotoTour {
  /// Hauteur réservée aux parcelles sous le texte, sur téléphone.
  double get _fieldsHeight => widget.height - 314;

  /// Outil de mesure, sujets et mention des images, en bas de la photo.
  static const _toolHeight = 118.0;

  @override
  int get tourLength => SampleTopic.values.length;

  @override
  bool get isTourPaused => _mode != _Mode.sample;

  SampleTopic get _topic => SampleTopic.values[tourStep];

  _Mode _mode = _Mode.sample;
  List<LatLng> _points = const [];
  Offset? _pointer;

  void _start() => setState(() {
    _mode = _Mode.tracing;
    _points = const [];
    _pointer = null;
  });

  void _quit() => setState(() {
    _mode = _Mode.sample;
    _points = const [];
    _pointer = null;
  });

  void _undo() => setState(() {
    _points = _points.sublist(0, _points.length - 1);
    _pointer = null;
  });

  void _finish() => setState(() {
    _mode = _Mode.traced;
    _pointer = null;
  });

  void _tap(SatelliteFrame frame, Offset position) {
    final closes =
        _points.length > 2 &&
        (frame.toScreen(_points.first) - position).distance < 16;
    if (closes) return _finish();
    setState(() {
      _points = [..._points, frame.toLatLng(position)];
      _pointer = null;
    });
  }

  Rect _zone(Size size) {
    if (widget.wide) {
      // Au-dessus des sujets et de l'outil, même sur un écran bas.
      final bottom = math.min(0.82, 1 - 152 / size.height);
      return zoneOf(0.5, 0.15, 0.965, bottom)(size);
    }
    return Rect.fromLTRB(
      size.width * 0.05,
      size.height - _fieldsHeight + 22,
      size.width * 0.95,
      size.height - _toolHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tracing = _mode == _Mode.tracing;
    final wide = widget.wide;
    final side = wide ? 32.0 : 20.0;
    final phone = AppSpacing.isPhone(context);
    final hidePitch = tracing || (phone && _mode == _Mode.traced);
    return Stack(
      children: [
        Positioned.fill(
          child: TerrainView(
            framing: sampleFields,
            zone: _zone,
            showCredit: wide,
            builder: _buildTerrain,
          ),
        ),
        // Pendant le tracé, le texte s'efface et laisse passer les appuis.
        IgnorePointer(
          ignoring: tracing,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.height),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 1264,
                  minHeight: widget.height,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Header(
                        wide: wide,
                        onLogin: widget.onLogin,
                        onRegister: widget.onRegister,
                        onFeatures: widget.onFeatures,
                        onSteps: widget.onSteps,
                        onAbout: widget.onAbout,
                      ),
                      IgnorePointer(
                        ignoring: hidePitch,
                        child: AnimatedOpacity(
                          opacity: hidePitch ? 0 : 1,
                          duration: const Duration(milliseconds: 250),
                          child: _Pitch(
                            wide: wide,
                            onLogin: widget.onLogin,
                            onRegister: widget.onRegister,
                          ),
                        ),
                      ),
                      SizedBox(height: wide ? 104 : _fieldsHeight),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: wide ? 32 : (phone ? 20 : 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1264),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 32 : (phone ? 20 : 16),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!wide)
                        SizedBox(
                          height: 32,
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _buildTopics(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const EsriCredit(),
                            ],
                          ),
                        )
                      else ...[
                        _buildTopics(),
                        const SizedBox(height: 8),
                      ],
                      _buildTool(phone),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTerrain(BuildContext context, SatelliteFrame frame) {
    final tracing = _mode == _Mode.tracing;
    final terrain = TweenAnimationBuilder<double>(
      tween: Tween(end: tracing ? 0.22 : 0.68),
      duration: const Duration(milliseconds: 400),
      builder: (context, veil, _) => _mode == _Mode.sample
          ? SampleFarm(frame: frame, topic: _topic, veil: veil, reveal: true)
          : _buildTraced(frame, veil),
    );
    if (!tracing) return terrain;
    return MouseRegion(
      cursor: SystemMouseCursors.precise,
      onHover: (event) => setState(() => _pointer = event.localPosition),
      onExit: (_) => setState(() => _pointer = null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => _tap(frame, details.localPosition),
        child: terrain,
      ),
    );
  }

  Widget _buildTraced(SatelliteFrame frame, double veil) {
    final outline = frame.outline(_points);
    final done = _mode == _Mode.traced;
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: TerrainPainter(
            veil: veil,
            fields: [if (done) TerrainField(outline)],
          ),
          foregroundPainter: done ? null : _TracePainter(outline, _pointer),
        ),
        if (done)
          TerrainLabel(
            outline: outline,
            text: formatHectares(contourAreaHa(_points)),
          ),
      ],
    );
  }

  /// Pendant une mesure, les champs d'exemple et leurs sujets s'effacent.
  Widget _buildTopics() {
    final shown = _mode == _Mode.sample;
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: SampleTopics(
              large: widget.wide,
              selected: _topic,
              onChanged: (topic) => showStep(topic.index),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTool(bool phone) {
    final wide = widget.wide;
    // Petit écran ou grands caractères : une icône remplace « Effacer ».
    final tight =
        phone &&
        MediaQuery.sizeOf(context).width <
            MediaQuery.textScalerOf(context).scale(350);
    final area = Text(
      formatHectares(contourAreaHa(_points)),
      style: AppTextStyles.headlineMedium,
    );
    Widget hint(String text) => Text(
      text,
      style: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.text,
        height: 1.35,
      ),
    );

    final (Widget message, List<Widget> actions) = switch (_mode) {
      _Mode.sample => (
        hint(
          wide
              ? 'Essayez : mesurez un champ sur la photo'
              : (phone
                    ? 'Mesurez un champ ici'
                    : 'Essayez de mesurer un champ'),
        ),
        [FilledButton(onPressed: _start, child: const Text('Tracer'))],
      ),
      _Mode.tracing => (
        _points.length > 2
            ? area
            : hint(
                wide
                    ? 'Cliquez sur les coins du champ'
                    : (phone
                          ? 'Touchez chaque coin'
                          : 'Touchez les coins du champ'),
              ),
        [
          _points.isEmpty
              ? OutlinedButton(onPressed: _quit, child: const Text('Quitter'))
              : tight
              ? IconButton.outlined(
                  onPressed: _undo,
                  tooltip: 'Effacer',
                  icon: const Icon(Icons.undo, size: 20),
                )
              : OutlinedButton(onPressed: _undo, child: const Text('Effacer')),
          if (_points.length > 2)
            FilledButton(onPressed: _finish, child: const Text('Terminer')),
        ],
      ),
      _Mode.traced => (
        area,
        [
          phone && !tight
              ? IconButton.outlined(
                  onPressed: _start,
                  tooltip: 'Recommencer',
                  icon: const Icon(Icons.replay, size: 20),
                )
              : OutlinedButton(
                  onPressed: _start,
                  child: const Text('Recommencer'),
                ),
          FilledButton(
            onPressed: widget.onRegister,
            child: const Text('Créer un compte'),
          ),
        ],
      ),
    };

    final lastBelow = tight && _mode == _Mode.traced;
    return Material(
      color: AppColors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: phone
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _points.length > 2
                              ? FittedBox(fit: BoxFit.scaleDown, child: message)
                              : message,
                        ),
                      ),
                      ...actions.take(lastBelow ? 1 : 2),
                    ],
                  ),
                  if (lastBelow) actions.last,
                ],
              )
            : Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  message,
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ),
      ),
    );
  }
}

/// Contour en cours de tracé : côtés posés, côté suivant, coins.
class _TracePainter extends CustomPainter {
  const _TracePainter(this.corners, this.pointer);

  final List<Offset> corners;
  final Offset? pointer;

  @override
  void paint(Canvas canvas, Size size) {
    if (corners.isEmpty) return;
    final line = [...corners, ?pointer];
    if (line.length > 2) {
      canvas.drawPath(
        Path()..addPolygon(line, true),
        Paint()..color = AppColors.white.withValues(alpha: 0.16),
      );
    }
    canvas.drawPath(Path()..addPolygon(line, false), terrainLine(2));
    for (final corner in corners) {
      paintTerrainCorner(canvas, corner);
    }
  }

  @override
  bool shouldRepaint(_TracePainter oldDelegate) => true;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.wide,
    required this.onLogin,
    required this.onRegister,
    required this.onFeatures,
    required this.onSteps,
    required this.onAbout,
  });

  final bool wide;
  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final VoidCallback onFeatures;
  final VoidCallback onSteps;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    final link = TextButton.styleFrom(
      foregroundColor: AppColors.white,
      textStyle: AppTextStyles.titleSmall,
    );
    const brand = FilahaPilotBrand(color: AppColors.white);
    // Les liens s'effacent quand la barre n'a plus la place de les montrer.
    final showLinks =
        MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(960);
    // Une barre de navigation garde sa hauteur : son texte grandit peu.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: wide ? 72 : 60,
          child: Row(
            children: [
              if (wide)
                brand
              else
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(fit: BoxFit.scaleDown, child: brand),
                  ),
                ),
              if (wide && showLinks) ...[
                const SizedBox(width: 24),
                TextButton(
                  onPressed: onFeatures,
                  style: link,
                  child: const Text('Fonctions'),
                ),
                TextButton(
                  onPressed: onSteps,
                  style: link,
                  child: const Text('Comment commencer'),
                ),
                TextButton(
                  onPressed: onAbout,
                  style: link,
                  child: const Text('À propos'),
                ),
              ],
              if (wide) const Spacer(),
              TextButton(
                onPressed: onLogin,
                style: wide
                    ? link
                    : link.copyWith(
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.only(left: 12),
                        ),
                      ),
                child: const Text('Se connecter'),
              ),
              if (wide) ...[
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onRegister,
                  style: onPhotoButton,
                  child: const Text('Créer un compte'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Pitch extends StatelessWidget {
  const _Pitch({
    required this.wide,
    required this.onLogin,
    required this.onRegister,
  });

  final bool wide;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  /// Largeur de « parcelle par parcelle » pour un texte de taille 1.
  static const _lastLine = 11.6;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final width = wide ? (screen * 0.45).clamp(380.0, 580.0) : screen - 40;
    const large = Size(0, 48);
    final fit = width / _lastLine;
    final fontSize = fit.clamp(26.0, wide ? 48.0 : 34.0);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Gérez votre exploitation, parcelle\u00a0par\u00a0parcelle',
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: math.max(1, fit / fontSize)),
              style: AppTextStyles.displayLarge.copyWith(
                color: AppColors.white,
                fontSize: fontSize,
                height: 1.14,
              ),
            ),
          ),
          SizedBox(height: wide ? 20 : 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              'Tracez vos champs sur la photo satellite. L’application y rattache les travaux, les dépenses et les ventes.',
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.white.withValues(alpha: 0.9),
                fontSize: wide ? 18 : 15,
              ),
            ),
          ),
          SizedBox(height: wide ? 32 : 20),
          if (wide)
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton(
                  onPressed: onRegister,
                  style: onPhotoButton.copyWith(
                    minimumSize: const WidgetStatePropertyAll(large),
                  ),
                  child: const Text('Créer un compte'),
                ),
                OutlinedButton(
                  onPressed: onLogin,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: AppColors.white,
                    side: BorderSide(
                      color: AppColors.white.withValues(alpha: 0.6),
                    ),
                    minimumSize: large,
                  ),
                  child: const Text('Se connecter'),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRegister,
                style: onPhotoButton.copyWith(
                  minimumSize: const WidgetStatePropertyAll(large),
                ),
                child: const Text('Créer un compte'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton principal posé sur la photo : blanc, le plus visible de l'écran.
final onPhotoButton = FilledButton.styleFrom(
  backgroundColor: AppColors.white,
  foregroundColor: AppColors.primaryDark,
);
