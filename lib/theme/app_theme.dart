import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Builds the Material 3 light and dark themes from the Figma tokens.
///
/// Fonts: Alexandria for headings, Readex Pro for body text and labels
/// (both bundled in assets/fonts, SIL Open Font License).
class AppTheme {
  AppTheme._();

  static const String headingFont = 'Alexandria';
  static const String bodyFont = 'ReadexPro';

  /// Corner radius used by buttons, inputs and small cards.
  static const double radius = 14;

  static ThemeData light() => _build(AppColors.light, Brightness.light);
  static ThemeData dark() => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.brand,
      onPrimary: c.onBrand,
      primaryContainer: c.brandSubtle,
      onPrimaryContainer: c.textBrand,
      secondary: c.accent,
      onSecondary: c.inverse,
      secondaryContainer: c.accentSubtle,
      onSecondaryContainer: c.textAccent,
      tertiary: c.lost,
      onTertiary: c.onBrand,
      tertiaryContainer: c.lostSubtle,
      onTertiaryContainer: c.textLost,
      error: isDark ? const Color(0xFFE58B80) : const Color(0xFFC8392B),
      onError: isDark ? c.inverse : c.onBrand,
      errorContainer: c.errorSubtle,
      onErrorContainer: c.textError,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.canvas,
      surfaceContainer: c.surfaceMuted,
      surfaceContainerHigh: c.surfaceMuted,
      surfaceContainerHighest: c.border,
      outline: c.borderStrong,
      outlineVariant: c.border,
      inverseSurface: c.inverse,
      onInverseSurface: c.onInverse,
      inversePrimary: c.textBrand,
      shadow: const Color(0xFF1C1611),
      scrim: const Color(0xFF1C1611),
      surfaceTint: Colors.transparent,
    );

    final text = _textTheme(c);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: bodyFont,
      textTheme: text,
      scaffoldBackgroundColor: c.canvas,
      canvasColor: c.canvas,
      dividerColor: c.border,
      extensions: [c],
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: c.canvas,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: c.onBrand,
          disabledBackgroundColor: c.surfaceMuted,
          disabledForegroundColor: c.textTertiary,
          minimumSize: const Size(64, 52),
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.borderStrong),
          minimumSize: const Size(64, 52),
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.textBrand,
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.brand,
        foregroundColor: c.onBrand,
        shape: const CircleBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: text.bodyMedium?.copyWith(color: c.textTertiary),
        labelStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: c.textBrand),
        prefixIconColor: c.textSecondary,
        suffixIconColor: c.textSecondary,
        border: inputBorder(c.border),
        enabledBorder: inputBorder(c.border),
        focusedBorder: inputBorder(c.focus, 1.5),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 1.5),
        errorStyle: text.bodySmall?.copyWith(color: c.textError),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.inverse,
        disabledColor: c.surfaceMuted,
        side: BorderSide(color: c.border),
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        labelStyle: text.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.onInverse
                : c.textPrimary,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.brandSubtle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? c.brand
                : c.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected)
                ? c.textBrand
                : c.textSecondary,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.textBrand,
        unselectedLabelColor: c.textSecondary,
        indicatorColor: c.brand,
        dividerColor: c.border,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.inverse,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.onInverse),
        actionTextColor: isDark ? c.textBrand : const Color(0xFFE1906F),
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textSecondary,
        titleTextStyle: text.bodyLarge?.copyWith(color: c.textPrimary),
        subtitleTextStyle: text.bodySmall?.copyWith(color: c.textSecondary),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.brand,
        linearTrackColor: c.surfaceMuted,
        circularTrackColor: Colors.transparent,
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.brand,
        textColor: c.onBrand,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.onBrand
              : c.textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.brand : c.surfaceMuted,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.surfaceMuted,
          selectedBackgroundColor: c.surface,
          selectedForegroundColor: c.textPrimary,
          foregroundColor: c.textSecondary,
          side: BorderSide(color: c.border),
          textStyle: text.labelLarge,
        ),
      ),
    );
  }

  static TextTheme _textTheme(AppColors c) {
    TextStyle heading(double size, double height, FontWeight weight,
            [double tracking = 0]) =>
        TextStyle(
          fontFamily: headingFont,
          fontSize: size,
          height: height / size,
          fontWeight: weight,
          letterSpacing: size * tracking,
          color: c.textPrimary,
        );
    TextStyle body(double size, double height, FontWeight weight,
            [Color? color]) =>
        TextStyle(
          fontFamily: bodyFont,
          fontSize: size,
          height: height / size,
          fontWeight: weight,
          color: color ?? c.textPrimary,
        );

    return TextTheme(
      // Display/Large, Display/Small
      displayLarge: heading(34, 40, FontWeight.w600, -0.02),
      displayMedium: heading(28, 34, FontWeight.w600, -0.02),
      displaySmall: heading(28, 34, FontWeight.w600, -0.02),
      headlineLarge: heading(28, 34, FontWeight.w600, -0.02),
      // Heading/H1
      headlineMedium: heading(22, 28, FontWeight.w600, -0.01),
      headlineSmall: heading(22, 28, FontWeight.w600, -0.01),
      // Heading/H2 (app bars, sheet titles) and Heading/H3
      titleLarge: heading(18, 24, FontWeight.w600, -0.005),
      titleMedium: heading(16, 22, FontWeight.w500),
      // Body/Strong
      titleSmall: body(14, 20, FontWeight.w500),
      bodyLarge: body(16, 24, FontWeight.w400),
      bodyMedium: body(14, 20, FontWeight.w400),
      // Caption
      bodySmall: body(12, 16, FontWeight.w400, c.textSecondary),
      // Label/Large (buttons), Label/Medium (chips), Label/Small (nav)
      labelLarge: body(15, 20, FontWeight.w500),
      labelMedium: body(13, 16, FontWeight.w500),
      labelSmall: body(11, 14, FontWeight.w500),
    );
  }
}
