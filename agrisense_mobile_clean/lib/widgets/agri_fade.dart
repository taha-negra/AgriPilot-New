import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Fait apparaître en douceur ce qui vient de changer dans une page : contenu
/// d'un onglet, données qui arrivent.
///
/// Les réglages « moins d'animations » du téléphone sont respectés par Flutter,
/// qui raccourcit alors ces durées.
class AgriFade extends StatefulWidget {
  const AgriFade({
    super.key,
    this.step,
    this.slides = false,
    this.appears = false,
    required this.child,
  });

  /// Partie de page faite de plusieurs éléments, l'un sous l'autre.
  AgriFade.list({
    super.key,
    this.step,
    this.slides = false,
    required List<Widget> children,
  }) : appears = false,
       child = Column(
         crossAxisAlignment: CrossAxisAlignment.stretch,
         children: children,
       );

  /// Ce que la page montre : le fondu se joue quand cette valeur change.
  final Object? step;

  /// Le contenu arrive du côté de l'onglet choisi. [step] est alors un nombre.
  final bool slides;

  /// Joue aussi le fondu au premier affichage.
  final bool appears;

  final Widget child;

  @override
  State<AgriFade> createState() => _AgriFadeState();
}

class _AgriFadeState extends State<AgriFade>
    with SingleTickerProviderStateMixin {
  static const _shift = 14.0;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  double _side = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: widget.appears ? 0 : 1,
    );
    _progress = _controller.drive(CurveTween(curve: Curves.easeOutCubic));
    if (widget.appears) _controller.forward();
  }

  @override
  void didUpdateWidget(AgriFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.step;
    final now = widget.step;
    if (before == now) return;
    _side = widget.slides && before is num && now is num
        ? (now - before).sign * _shift
        : 0;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _progress,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, child) => Transform.translate(
          offset: Offset(_side * (1 - _progress.value), 0),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Pages gardées ouvertes l'une sur l'autre, dont une seule se voit. Passer de
/// l'une à l'autre se fait en fondu enchaîné, sans perdre leur état.
class AgriFadeStack extends StatefulWidget {
  const AgriFadeStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<AgriFadeStack> createState() => _AgriFadeStackState();
}

class _AgriFadeStackState extends State<AgriFadeStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _arriving;
  late int _previous = widget.index;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1,
    )..addStatusListener((_) => setState(() {}));
    _arriving = _controller.drive(CurveTween(curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(AgriFadeStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _previous = oldWidget.index;
    // Une page ouverte par-dessus est en train de se fermer : ce mouvement
    // suffit, un second se verrait au travers.
    final covered = ModalRoute.of(context)?.secondaryAnimation;
    if ((covered?.value ?? 0) > 0) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Des deux pages, seule celle du dessus change d'opacité : elle arrive ou
  /// s'efface, et l'autre reste pleine derrière elle.
  Animation<double> _opacityOf(int index) {
    if (index != math.max(widget.index, _previous)) {
      return kAlwaysCompleteAnimation;
    }
    return index == widget.index ? _arriving : ReverseAnimation(_arriving);
  }

  @override
  Widget build(BuildContext context) {
    final changing = !_controller.isCompleted;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final (index, page) in widget.children.indexed)
          Offstage(
            offstage:
                index != widget.index && !(changing && index == _previous),
            child: TickerMode(
              enabled: index == widget.index,
              child: IgnorePointer(
                ignoring: index != widget.index,
                child: ExcludeFocus(
                  excluding: index != widget.index,
                  child: ExcludeSemantics(
                    excluding: index != widget.index,
                    child: FadeTransition(
                      opacity: changing
                          ? _opacityOf(index)
                          : kAlwaysCompleteAnimation,
                      child: page,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Passage d'une page seule à une autre (accueil, connexion, inscription,
/// entrée dans l'application) : la nouvelle apparaît sur l'ancienne.
class AgriFadeRoute<T> extends PageRouteBuilder<T> {
  AgriFadeRoute(Widget page)
    : super(
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
          child: child,
        ),
      );
}
