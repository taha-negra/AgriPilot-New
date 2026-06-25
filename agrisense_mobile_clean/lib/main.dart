import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'screens/startup_screen.dart';
import 'state/auth_state.dart';
import 'state/main_navigation_state.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';

void main() {
  runApp(const AgriPilotApp());
}

class AgriPilotApp extends StatelessWidget {
  const AgriPilotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()..restoreSession()),
        ChangeNotifierProvider(create: (_) => MainNavigationState()),
      ],
      child: MaterialApp(
        title: 'AgriPilot',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        home: const StartupScreen(),
      ),
    );
  }

  ThemeData _buildTheme() {
    const primary = AppColors.primary;
    const onPrimary = AppColors.white;
    const surface = AppColors.white;
    const background = AppColors.background;
    const onSurface = AppColors.text;
    const onSurfaceVariant = AppColors.textSecondary;
    const outline = AppColors.border;
    final agriFont = GoogleFonts.manrope();
    TextStyle appFont(TextStyle style) => GoogleFonts.manrope(textStyle: style);
    final appTextTheme = GoogleFonts.manropeTextTheme(
      const TextTheme(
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
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: primary,
        onPrimary: onPrimary,
        secondary: AppColors.wheat,
        onSecondary: AppColors.white,
        tertiary: AppColors.earth,
        onTertiary: AppColors.white,
        surface: surface,
        onSurface: onSurface,
        surfaceContainerHighest: AppColors.surface,
        surfaceContainerLowest: AppColors.white,
        outline: outline,
        error: AppColors.error,
        onError: AppColors.white,
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: background,
      fontFamily: agriFont.fontFamily,
      fontFamilyFallback: agriFont.fontFamilyFallback,

      // ─── Typography ───
      textTheme: appTextTheme,

      // ─── AppBar ───
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: appFont(AppTextStyles.headlineSmall),
        iconTheme: const IconThemeData(color: onSurface, size: 24),
      ),

      // ─── Cards ───
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),

      // ─── Buttons ───
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: appFont(AppTextStyles.button),
          minimumSize: const Size(48, 48),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: onSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: appFont(AppTextStyles.button),
          side: const BorderSide(color: outline),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: appFont(AppTextStyles.button),
          side: const BorderSide(color: outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: appFont(AppTextStyles.labelLarge),
          minimumSize: const Size(44, 44),
        ),
      ),

      // ─── Inputs ───
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        hintStyle: appFont(
          AppTextStyles.bodyMedium.copyWith(color: AppColors.muted),
        ),
        labelStyle: appFont(
          AppTextStyles.labelLarge.copyWith(color: onSurfaceVariant),
        ),
        floatingLabelStyle: appFont(
          AppTextStyles.labelMedium.copyWith(color: primary),
        ),
        prefixIconColor: onSurfaceVariant,
        suffixIconColor: onSurfaceVariant,
      ),

      // ─── Chips ───
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primaryLight,
        labelStyle: appFont(AppTextStyles.labelLarge),
        secondaryLabelStyle: appFont(
          AppTextStyles.labelLarge.copyWith(
            color: primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),

      // ─── Dialog ───
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: appFont(AppTextStyles.headlineMedium),
        contentTextStyle: appFont(AppTextStyles.bodyMedium),
      ),

      // ─── BottomSheet ───
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        dragHandleColor: AppColors.border,
        dragHandleSize: const Size(40, 4),
      ),

      // ─── Divider ───
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        space: 1,
        thickness: 1,
      ),

      // ─── ListTile ───
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: appFont(AppTextStyles.titleMedium),
        subtitleTextStyle: appFont(AppTextStyles.bodySmall),
        iconColor: onSurfaceVariant,
      ),

      // ─── Tabs ───
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: appFont(AppTextStyles.labelLarge),
        unselectedLabelStyle: appFont(AppTextStyles.labelMedium),
        labelColor: primary,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: primary,
      ),

      // ─── Navigation transitions ───
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
