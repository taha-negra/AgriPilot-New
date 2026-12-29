import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'terrain_view.dart';

/// Ce qui est écrit sur un champ. [tint] : couleur posée dessus. [chip] :
/// étiquette blanche ; sans elle, le texte s'écrit sur la photo.
typedef FieldNote = ({String text, Color? tint, bool chip});

/// Des champs vus du ciel, et ce qu'on en dit.
///
/// Quand [notes] change, chaque information laisse la place à la suivante, un
/// champ après l'autre.
class TerrainNotes extends StatefulWidget {
  const TerrainNotes({
    super.key,
    required this.outlines,
    required this.notes,
    required this.veil,
    this.reveal = false,
    this.focused,
  });

  final List<List<Offset>> outlines;

  /// Une par contour, dans le même ordre. Un texte vide n'est pas affiché.
  final List<FieldNote> notes;
  final double veil;

  /// À l'ouverture, trace les contours puis éclaire les champs.
  final bool reveal;

  /// Champ mis en avant : les autres retournent sous le voile.
  final int? focused;

  @override
  State<TerrainNotes> createState() => _TerrainNotesState();
}

class _TerrainNotesState extends State<TerrainNotes>
    with TickerProviderStateMixin {
  /// Au-delà, les champs suivants bougent ensemble : l'attente serait longue.
  static const _oneByOne = 8;

  /// En millisecondes : écart entre deux champs, puis durée pour un champ.
  static const _entryGap = 220;
  static const _changeGap = 90;
  static const _changeLasts = 460;

  late final _entry = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1350 + _lastRank * _entryGap),
  );
  late final _change = AnimationController(
    vsync: this,
    value: 1,
    duration: Duration(milliseconds: _changeLasts + _lastRank * _changeGap),
  );
  List<FieldNote>? _before;
  bool _started = false;

  int get _lastRank => _rank(math.max(0, widget.outlines.length - 1));
  static int _rank(int index) => math.min(index, _oneByOne);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.reveal && !MediaQuery.disableAnimationsOf(context)) {
      _entry.forward();
    } else {
      _entry.value = 1;
    }
  }

  @override
  void didUpdateWidget(TerrainNotes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (listEquals(oldWidget.notes, widget.notes)) return;
    final canMove =
        oldWidget.notes.length == widget.notes.length &&
        !MediaQuery.disableAnimationsOf(context);
    _before = canMove ? oldWidget.notes : null;
    canMove ? _change.forward(from: 0) : _change.value = 1;
  }

  @override
  void dispose() {
    _entry.dispose();
    _change.dispose();
    super.dispose();
  }

  static double _at(
    AnimationController controller, {
    required int from,
    required int lasting,
  }) => stepOf(
    controller.value * controller.duration!.inMilliseconds,
    from: from.toDouble(),
    lasting: lasting.toDouble(),
  );

  double _lightOf(int index) =>
      _at(_entry, from: 750 + _rank(index) * _entryGap, lasting: 600);

  double _changeOf(int index) =>
      _at(_change, from: _rank(index) * _changeGap, lasting: _changeLasts);

  Color? _tintOf(int index) {
    Color? soft(FieldNote note) => note.tint?.withValues(alpha: 0.5);
    final after = soft(widget.notes[index]);
    final before = _before;
    if (before == null) return after;
    return Color.lerp(soft(before[index]), after, _changeOf(index));
  }

  List<Widget> _labelsOf(int index) {
    final outline = widget.outlines[index];
    final shown = _lightOf(index) * (widget.focused == null ? 1 : 0.5);
    final change = _changeOf(index);
    Widget label(FieldNote note, double part, double rise) => TerrainLabel(
      outline: outline,
      text: note.text,
      chip: note.chip,
      opacity: shown * part,
      rise: rise,
    );

    final leaving = _before == null ? 0.0 : 1 - change / 0.4;
    final arriving = _before == null ? 1.0 : (change - 0.4) / 0.6;
    final before = _before?[index];
    final after = widget.notes[index];
    return [
      if (before != null && leaving > 0 && before.text.isNotEmpty)
        label(before, leaving, 0),
      if (arriving > 0 && after.text.isNotEmpty)
        label(after, arriving, 6 * (1 - arriving)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focused;
    return AnimatedBuilder(
      animation: Listenable.merge([_entry, _change]),
      builder: (context, _) => Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: TerrainPainter(
              veil: widget.veil,
              fields: [
                for (final (index, outline) in widget.outlines.indexed)
                  TerrainField(
                    outline,
                    drawn: _at(
                      _entry,
                      from: 150 + _rank(index) * _entryGap,
                      lasting: 900,
                    ),
                    light:
                        _lightOf(index) *
                        (focused == null || focused == index ? 1 : 0.35),
                    tint: _tintOf(index),
                  ),
              ],
            ),
          ),
          for (var index = 0; index < widget.outlines.length; index += 1)
            if (index != focused) ..._labelsOf(index),
        ],
      ),
    );
  }
}

/// Photo qui passe seule d'une information à la suivante, tant qu'elle est à
/// l'écran et que la personne n'en a pas choisi une.
mixin PhotoTour<T extends StatefulWidget> on State<T> {
  /// Le premier passage attend que les champs soient tracés.
  static const _first = Duration(milliseconds: 3800);
  static const _each = Duration(milliseconds: 3400);

  Timer? _tour;
  bool _tourStarted = false;

  /// Information affichée, de 0 à [tourLength] exclu.
  int tourStep = 0;
  int get tourLength;

  /// Où la photo se repose après un tour. Nul : elle recommence.
  int? get tourEndsOn => null;
  bool get isTourPaused => false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tourStarted) return;
    _tourStarted = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      tourStep = tourEndsOn ?? tourStep;
    } else {
      _tour = Timer(_first, _advance);
    }
  }

  @override
  void dispose() {
    _tour?.cancel();
    super.dispose();
  }

  void stopTour() => _tour?.cancel();

  void showStep(int step) {
    stopTour();
    setState(() => tourStep = step);
  }

  void _advance() {
    _tour = Timer(_each, _advance);
    if (isTourPaused || !_isSeen) return;
    final next = (tourStep + 1) % tourLength;
    final end = tourEndsOn;
    if (next == 0 && end != null) return showStep(end);
    setState(() => tourStep = next);
  }

  /// Le milieu de la photo est dans l'écran.
  bool get _isSeen {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final middle = box.localToGlobal(box.size.center(Offset.zero)).dy;
    return middle > 0 && middle < MediaQuery.sizeOf(context).height;
  }
}
