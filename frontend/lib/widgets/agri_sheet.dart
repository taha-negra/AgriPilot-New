import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'agri_notice.dart';
import 'confirm_dialog.dart';
import 'edit_scope.dart';

/// Ouvre une fiche ou un formulaire par-dessus la page : volet à droite sur
/// ordinateur, feuille qui monte du bas sur téléphone. [builder] renvoie
/// normalement un [AgriSheet].
///
/// Avec [isForm], fermer après une saisie demande d'abord confirmation.
Future<T?> showAgriSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isForm = false,
}) {
  final screen = MediaQuery.sizeOf(context);
  final wide = screen.width >= AppSpacing.wideLayout;
  Widget host(BuildContext _) => _SheetHost(
    wide: wide,
    isForm: isForm,
    child: Builder(builder: builder),
  );

  if (!wide) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      // Glisser vers le bas fermerait le formulaire sans rien demander.
      enableDrag: !isForm,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: screen.height * 0.94,
      ),
      builder: host,
    );
  }
  final still = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fermer',
    barrierColor: AppColors.veil.withValues(alpha: 0.42),
    transitionDuration: Duration(milliseconds: still ? 0 : 220),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: animation.drive(
        Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      ),
      child: child,
    ),
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        width: math.min(540, screen.width),
        height: double.infinity,
        child: Material(
          color: AppColors.white,
          child: SafeArea(child: host(context)),
        ),
      ),
    ),
  );
}

/// Messages d'une fenêtre : ils s'affichent dedans, pas derrière elle.
class AgriSheetScope extends InheritedWidget {
  const AgriSheetScope._({required _SheetHostState host, required super.child})
    : _host = host;

  final _SheetHostState _host;

  static AgriSheetScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AgriSheetScope>();

  void showMessage(String message, AgriNoticeTone tone) =>
      _host._message.value = (message, tone);

  @override
  bool updateShouldNotify(AgriSheetScope oldWidget) => false;
}

class _SheetHost extends StatefulWidget {
  const _SheetHost({
    required this.wide,
    required this.isForm,
    required this.child,
  });

  final bool wide;
  final bool isForm;
  final Widget child;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  final _message = ValueNotifier<(String, AgriNoticeTone)?>(null);
  bool _isEdited = false;

  void _markEdited() {
    _message.value = null;
    if (!_isEdited) setState(() => _isEdited = true);
  }

  Future<void> _askBeforeClosing() async {
    final leaves = await showConfirmDialog(
      context,
      title: 'Fermer sans enregistrer ?',
      message: 'Ce que vous venez de saisir sera perdu.',
      confirmLabel: 'Fermer',
      cancelLabel: 'Continuer la saisie',
    );
    if (leaves == true && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !(widget.isForm && _isEdited),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askBeforeClosing();
      },
      child: AgriSheetScope._(
        host: this,
        child: EditScope(onEdited: _markEdited, child: widget.child),
      ),
    );
  }
}

/// Contenu d'une fenêtre : le titre et le bouton pour fermer restent en haut,
/// les actions restent en bas, seul le milieu défile.
class AgriSheet extends StatelessWidget {
  const AgriSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.pinned,
    required this.children,
    this.spacing = 20,
    this.fullHeight = false,
    this.action,
    this.others = const [],
  });

  final String title;
  final String? subtitle;

  /// Repère à gauche du titre : pastille de culture, photo.
  final Widget? leading;

  /// État, à droite du titre.
  final Widget? trailing;

  /// Reste visible au-dessus de ce qui défile : une recherche, un filtre.
  final Widget? pinned;
  final List<Widget> children;
  final double spacing;

  /// Garde toute la hauteur sur téléphone, même si le contenu raccourcit.
  final bool fullHeight;

  /// Action principale, toujours visible.
  final Widget? action;

  /// Actions secondaires, à côté de la principale ou dessous.
  final List<Widget> others;

  @override
  Widget build(BuildContext context) {
    final host = AgriSheetScope.maybeOf(context)?._host;
    final wide = host?.widget.wide ?? false;
    final fills = wide || fullHeight;
    final side = wide ? 28.0 : 20.0;
    final body = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(side, wide ? 24 : 18, side, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: children,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: fills ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(
            context,
            side: side,
            hasHandle: host != null && !wide && !host.widget.isForm,
          ),
          if (fills) Expanded(child: body) else Flexible(child: body),
          if (host != null) _SheetMessage(host._message, side: side),
          if (action != null || others.isNotEmpty)
            DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 14, side, 16),
                child: _buildActions(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required double side,
    required bool hasHandle,
  }) {
    final title = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(this.title, style: AppTextStyles.headlineMedium),
              ),
              if (subtitle case final subtitle? when subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle, style: AppTextStyles.bodySmall),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Fermer',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close, color: AppColors.textSecondary),
        ),
      ],
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHandle)
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: AppColors.fieldBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              side,
              hasHandle ? 6 : 12,
              side - 12,
              10,
            ),
            child: title,
          ),
          if (pinned != null)
            Padding(
              padding: EdgeInsets.fromLTRB(side, 2, side, 14),
              child: pinned,
            ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final action = this.action;
    Widget row(List<Widget> buttons) => Row(
      spacing: 10,
      children: [for (final button in buttons) Expanded(child: button)],
    );
    if (action == null) return row(others);
    // Texte agrandi : côte à côte, les mots seraient coupés.
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 11.5;
    if (others.isEmpty || (others.length < 2 && !largeText)) {
      return row([...others, action]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [action, row(others)],
    );
  }
}

/// Dernier message de la fenêtre, juste au-dessus du bouton qui l'a provoqué.
class _SheetMessage extends StatelessWidget {
  const _SheetMessage(this.message, {required this.side});

  final ValueNotifier<(String, AgriNoticeTone)?> message;
  final double side;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: message,
      builder: (context, value, _) => AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        alignment: Alignment.bottomCenter,
        child: value == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: EdgeInsets.fromLTRB(side, 0, side, 14),
                child: Semantics(
                  liveRegion: true,
                  child: AgriNotice(value.$1, tone: value.$2),
                ),
              ),
      ),
    );
  }
}
