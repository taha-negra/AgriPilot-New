import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_fonts.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

/// Apparence des commandes de toute l'application : une page n'a normalement
/// rien à redéfinir.
ThemeData buildAppTheme() {
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
  );
  const buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 10);
  const buttonSize = Size(44, 44);

  // Contour visible quand on parcourt l'écran au clavier.
  WidgetStateProperty<BorderSide?> focusRing([BorderSide? rest]) {
    return WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.focused)) {
        return const BorderSide(color: AppColors.saffron, width: 2);
      }
      if (rest != null && states.contains(WidgetState.disabled)) {
        return const BorderSide(color: AppColors.border);
      }
      return rest;
    });
  }

  OutlineInputBorder fieldBorder(Color color, [double width = 1]) {
    return OutlineInputBorder(
      // Aucun nom ne coupe le contour. Sans cet espace, le texte commence au
      // même endroit dans tous les champs.
      gapPadding: 0,
      borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.primaryLight,
      onPrimaryContainer: AppColors.primaryDark,
      secondary: AppColors.primary,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.primaryLight,
      onSecondaryContainer: AppColors.primaryDark,
      tertiary: AppColors.earth,
      onTertiary: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerHighest: AppColors.surface,
      surfaceContainerLowest: AppColors.white,
      outline: AppColors.fieldBorder,
      outlineVariant: AppColors.border,
      error: AppColors.error,
      onError: AppColors.white,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: AppFonts.family,
    // Un survol change la teinte, sans onde qui s'étale.
    splashFactory: NoSplash.splashFactory,
    hoverColor: AppColors.primary.withValues(alpha: 0.05),
    highlightColor: AppColors.primary.withValues(alpha: 0.08),
    focusColor: AppColors.primary.withValues(alpha: 0.1),

    textTheme: const TextTheme(
      displayLarge: AppTextStyles.displayLarge,
      displayMedium: AppTextStyles.displayMedium,
      headlineLarge: AppTextStyles.headlineLarge,
      headlineMedium: AppTextStyles.headlineMedium,
      headlineSmall: AppTextStyles.headlineSmall,
      titleLarge: AppTextStyles.titleLarge,
      titleMedium: AppTextStyles.titleMedium,
      titleSmall: AppTextStyles.titleSmall,
      bodyLarge: AppTextStyles.bodyLarge,
      bodyMedium: AppTextStyles.bodyMedium,
      bodySmall: AppTextStyles.bodySmall,
      labelLarge: AppTextStyles.labelLarge,
      labelMedium: AppTextStyles.labelMedium,
      labelSmall: AppTextStyles.labelSmall,
    ),

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppTextStyles.headlineMedium,
      iconTheme: IconThemeData(color: AppColors.text, size: 22),
      shape: Border(bottom: BorderSide(color: AppColors.border)),
    ),

    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      margin: EdgeInsets.zero,
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.muted,
        shape: controlShape,
        padding: buttonPadding,
        textStyle: AppTextStyles.button,
        minimumSize: buttonSize,
      ).copyWith(side: focusRing()),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style:
          ElevatedButton.styleFrom(
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.text,
            elevation: 0,
            shape: controlShape,
            padding: buttonPadding,
            textStyle: AppTextStyles.button,
            minimumSize: buttonSize,
          ).copyWith(
            side: focusRing(const BorderSide(color: AppColors.fieldBorder)),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.primary,
            shape: controlShape,
            padding: buttonPadding,
            textStyle: AppTextStyles.button,
            minimumSize: buttonSize,
          ).copyWith(
            side: focusRing(const BorderSide(color: AppColors.fieldBorder)),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        shape: controlShape,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: AppTextStyles.button,
        minimumSize: buttonSize,
      ).copyWith(side: focusRing()),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: controlShape,
        minimumSize: buttonSize,
      ).copyWith(side: focusRing()),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      hoverColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: fieldBorder(AppColors.fieldBorder),
      enabledBorder: fieldBorder(AppColors.fieldBorder),
      disabledBorder: fieldBorder(AppColors.border),
      focusedBorder: fieldBorder(AppColors.primary, 1.5),
      errorBorder: fieldBorder(AppColors.error),
      focusedErrorBorder: fieldBorder(AppColors.error, 1.5),
      hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.muted),
      labelStyle: AppTextStyles.labelLarge,
      floatingLabelStyle: AppTextStyles.labelMedium.copyWith(
        color: AppColors.primary,
      ),
      helperStyle: AppTextStyles.bodySmall,
      errorStyle: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
      errorMaxLines: 3,
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.white,
      selectedColor: AppColors.primaryLight,
      labelStyle: AppTextStyles.labelLarge,
      secondaryLabelStyle: AppTextStyles.labelLarge.copyWith(
        color: AppColors.primary,
      ),
      shape: controlShape,
      side: const BorderSide(color: AppColors.fieldBorder),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.white,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.sheetRadius),
      ),
      titleTextStyle: AppTextStyles.headlineMedium,
      contentTextStyle: AppTextStyles.bodyMedium,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.white,
      constraints: BoxConstraints(maxWidth: 640),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.sheetRadius),
        ),
      ),
      dragHandleColor: AppColors.fieldBorder,
      dragHandleSize: Size(36, 4),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      textStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.text),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 400),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      textStyle: AppTextStyles.labelSmall.copyWith(color: AppColors.white),
    ),

    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      space: 1,
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(
      shape: controlShape,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: AppTextStyles.titleSmall,
      subtitleTextStyle: AppTextStyles.bodySmall,
      iconColor: AppColors.textSecondary,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.border,
    ),
    tabBarTheme: const TabBarThemeData(
      dividerColor: AppColors.border,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: AppTextStyles.titleMedium,
      unselectedLabelStyle: AppTextStyles.labelLarge,
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
    ),

    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: _FadePageTransitions(),
        TargetPlatform.macOS: _FadePageTransitions(),
        TargetPlatform.linux: _FadePageTransitions(),
      },
    ),
  );
}

/// Fondu court : sur ordinateur, seule la page change, le menu reste en place.
class _FadePageTransitions extends PageTransitionsBuilder {
  const _FadePageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
      child: child,
    );
  }
}
