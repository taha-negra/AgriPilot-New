import 'package:flutter/material.dart';

/// Enveloppe un widget pour qu'il reagisse au toucher avec une legere mise a
/// l'echelle (effet "alive" sur les cartes). Sans dependance externe.
///
/// Usage :
/// ```dart
/// AnimatedTapScale(
///   onTap: () => Navigator.push(...),
///   child: MyCard(...),
/// )
/// ```
class AnimatedTapScale extends StatefulWidget {
  const AnimatedTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.duration = const Duration(milliseconds: 110),
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final Duration duration;

  @override
  State<AnimatedTapScale> createState() => _AnimatedTapScaleState();
}

class _AnimatedTapScaleState extends State<AnimatedTapScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    lowerBound: 0,
    upperBound: 1,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPointerDown(_) {
    if (widget.onTap == null) return;
    _controller.forward();
  }

  void _release() {
    if (!_controller.isAnimating && _controller.value == 0) return;
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final animation = Tween<double>(
      begin: 1.0,
      end: widget.scale,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) =>
              Transform.scale(scale: animation.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}
