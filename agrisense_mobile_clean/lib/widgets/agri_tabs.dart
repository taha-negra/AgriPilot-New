import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Un onglet d'[AgriTabs], avec le nombre d'éléments qu'il contient.
class AgriTab {
  const AgriTab(this.label, {this.count});

  final String label;
  final int? count;
}

/// Onglets soulignés, les mêmes sur toutes les pages. Sur téléphone, ils
/// défilent de gauche à droite.
class AgriTabs extends StatefulWidget {
  const AgriTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  final List<AgriTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<AgriTabs> createState() => _AgriTabsState();
}

class _AgriTabsState extends State<AgriTabs> with TickerProviderStateMixin {
  late TabController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _newController();
  }

  TabController _newController() => TabController(
    length: widget.tabs.length,
    initialIndex: widget.selected,
    vsync: this,
  );

  @override
  void didUpdateWidget(AgriTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs.length != widget.tabs.length) {
      _controller.dispose();
      _controller = _newController();
    } else if (_controller.index != widget.selected) {
      _controller.animateTo(widget.selected);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppSpacing.isPhone(context)) return _buildBar(context, 0);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Les onglets défilent jusqu'au bord de l'écran, au lieu d'être coupés
        // à la marge de la page.
        final screen = MediaQuery.sizeOf(context).width;
        final side = math.max(0.0, (screen - constraints.maxWidth) / 2);
        final bar = _buildBar(context, side);
        return SizedBox(
          height: bar.preferredSize.height,
          child: OverflowBox(
            maxWidth: constraints.maxWidth + side * 2,
            child: bar,
          ),
        );
      },
    );
  }

  TabBar _buildBar(BuildContext context, double side) {
    return TabBar(
      controller: _controller,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: EdgeInsets.symmetric(horizontal: side),
      labelPadding: EdgeInsets.only(
        right: AppSpacing.isPhone(context) ? 20 : 28,
      ),
      onTap: widget.onSelect,
      // Sans fond au survol, qui serait décalé à droite du mot. Le clavier
      // garde le sien pour montrer où il se trouve.
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? AppColors.primary.withValues(alpha: 0.1)
            : Colors.transparent,
      ),
      tabs: [
        for (final tab in widget.tabs)
          Tab(
            height: 44,
            child: Text.rich(
              TextSpan(
                text: tab.label,
                children: [
                  if (tab.count != null)
                    TextSpan(
                      text: '\u00a0\u00a0${tab.count}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
