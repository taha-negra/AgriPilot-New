import 'package:flutter/material.dart';

/// Range des blocs côte à côte quand la place le permet, sinon l'un sous
/// l'autre. Tous ont la même largeur.
class AgriColumns extends StatelessWidget {
  const AgriColumns({
    super.key,
    required this.children,
    this.minWidth = 320,
    this.gap = 16,
    this.maxColumns = 4,
  });

  final List<Widget> children;

  /// Largeur en dessous de laquelle un bloc passe à la ligne.
  final double minWidth;
  final double gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + gap) / (minWidth + gap)).floor().clamp(
          1,
          children.length < maxColumns ? children.length : maxColumns,
        );
        final itemWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Deux blocs de largeurs inégales sur ordinateur, empilés sur téléphone.
class AgriSplit extends StatelessWidget {
  const AgriSplit({
    super.key,
    required this.main,
    required this.side,
    this.mainFlex = 5,
    this.sideFlex = 3,
    this.breakpoint = 820,
    this.gap = 20,
  });

  final Widget main;
  final Widget side;
  final int mainFlex;
  final int sideFlex;
  final double breakpoint;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < breakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              main,
              SizedBox(height: gap),
              side,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: mainFlex, child: main),
            SizedBox(width: gap),
            Expanded(flex: sideFlex, child: side),
          ],
        );
      },
    );
  }
}
