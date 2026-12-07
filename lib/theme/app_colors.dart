import 'package:flutter/material.dart';

/// Laqait "Sand & clay" colours (Figma: V2 · Design System, Color collection).
///
/// Material's [ColorScheme] covers the basics (primary, surface, error...).
/// The extra roles the app needs - lost/found colours, muted surfaces and the
/// campus map colours - live here so every screen reads them from the theme:
///
///   final colors = AppColors.of(context);
///   Container(color: colors.foundSubtle);
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.brand,
    required this.brandSubtle,
    required this.onBrand,
    required this.accent,
    required this.accentSubtle,
    required this.lost,
    required this.lostSubtle,
    required this.found,
    required this.foundSubtle,
    required this.errorSubtle,
    required this.inverse,
    required this.onInverse,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textBrand,
    required this.textLost,
    required this.textFound,
    required this.textAccent,
    required this.textError,
    required this.border,
    required this.borderStrong,
    required this.focus,
    required this.mapLand,
    required this.mapRoad,
    required this.mapBuilding,
    required this.mapGreen,
    required this.mapWater,
    required this.mapTree,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color brand;
  final Color brandSubtle;
  final Color onBrand;
  final Color accent;
  final Color accentSubtle;
  final Color lost;
  final Color lostSubtle;
  final Color found;
  final Color foundSubtle;
  final Color errorSubtle;
  final Color inverse;
  final Color onInverse;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textBrand;
  final Color textLost;
  final Color textFound;
  final Color textAccent;
  final Color textError;
  final Color border;
  final Color borderStrong;
  final Color focus;
  final Color mapLand;
  final Color mapRoad;
  final Color mapBuilding;
  final Color mapGreen;
  final Color mapWater;
  final Color mapTree;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  static const light = AppColors(
    canvas: Color(0xFFFAF5EC),
    surface: Color(0xFFFFFDF9),
    surfaceMuted: Color(0xFFF3EADB),
    brand: Color(0xFFC0562F),
    brandSubtle: Color(0xFFFBEEE7),
    onBrand: Color(0xFFFFFDF9),
    accent: Color(0xFFD49836),
    accentSubtle: Color(0xFFFBF3E2),
    lost: Color(0xFF3D7092),
    lostSubtle: Color(0xFFEAF1F5),
    found: Color(0xFF6A7D35),
    foundSubtle: Color(0xFFF0F2E3),
    errorSubtle: Color(0xFFFBEBE9),
    inverse: Color(0xFF1C1611),
    onInverse: Color(0xFFFFFDF9),
    textPrimary: Color(0xFF1C1611),
    textSecondary: Color(0xFF77634A),
    textTertiary: Color(0xFF9A8465),
    textBrand: Color(0xFFA34425),
    textLost: Color(0xFF2E5A78),
    textFound: Color(0xFF556628),
    textAccent: Color(0xFF946419),
    textError: Color(0xFFA82E22),
    border: Color(0xFFE9DCC6),
    borderStrong: Color(0xFFD8C6A9),
    focus: Color(0xFFC0562F),
    mapLand: Color(0xFFEFE5D3),
    mapRoad: Color(0xFFFFFCF6),
    mapBuilding: Color(0xFFE3D5BC),
    mapGreen: Color(0xFFDCE0C0),
    mapWater: Color(0xFFCFE1E6),
    mapTree: Color(0xFF9AA866),
  );

  static const dark = AppColors(
    canvas: Color(0xFF120E0A),
    surface: Color(0xFF1C1611),
    surfaceMuted: Color(0xFF2A221A),
    brand: Color(0xFFC0562F),
    brandSubtle: Color(0xFF26100A),
    onBrand: Color(0xFFFFFDF9),
    accent: Color(0xFFE3B25A),
    accentSubtle: Color(0xFF2E1F09),
    lost: Color(0xFF5B8DAB),
    lostSubtle: Color(0xFF102430),
    found: Color(0xFF84964C),
    foundSubtle: Color(0xFF1F2711),
    errorSubtle: Color(0xFF3D1410),
    inverse: Color(0xFFFAF5EC),
    onInverse: Color(0xFF1C1611),
    textPrimary: Color(0xFFFAF5EC),
    textSecondary: Color(0xFFBEA785),
    textTertiary: Color(0xFF9A8465),
    textBrand: Color(0xFFE1906F),
    textLost: Color(0xFF84ACC4),
    textFound: Color(0xFFA3B271),
    textAccent: Color(0xFFE3B25A),
    textError: Color(0xFFE58B80),
    border: Color(0xFF2A221A),
    borderStrong: Color(0xFF3F3427),
    focus: Color(0xFFD3714B),
    mapLand: Color(0xFF17120D),
    mapRoad: Color(0xFF2E261D),
    mapBuilding: Color(0xFF231C15),
    mapGreen: Color(0xFF1F2516),
    mapWater: Color(0xFF13262E),
    mapTree: Color(0xFF55613A),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      canvas: l(canvas, other.canvas),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      brand: l(brand, other.brand),
      brandSubtle: l(brandSubtle, other.brandSubtle),
      onBrand: l(onBrand, other.onBrand),
      accent: l(accent, other.accent),
      accentSubtle: l(accentSubtle, other.accentSubtle),
      lost: l(lost, other.lost),
      lostSubtle: l(lostSubtle, other.lostSubtle),
      found: l(found, other.found),
      foundSubtle: l(foundSubtle, other.foundSubtle),
      errorSubtle: l(errorSubtle, other.errorSubtle),
      inverse: l(inverse, other.inverse),
      onInverse: l(onInverse, other.onInverse),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textTertiary: l(textTertiary, other.textTertiary),
      textBrand: l(textBrand, other.textBrand),
      textLost: l(textLost, other.textLost),
      textFound: l(textFound, other.textFound),
      textAccent: l(textAccent, other.textAccent),
      textError: l(textError, other.textError),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      focus: l(focus, other.focus),
      mapLand: l(mapLand, other.mapLand),
      mapRoad: l(mapRoad, other.mapRoad),
      mapBuilding: l(mapBuilding, other.mapBuilding),
      mapGreen: l(mapGreen, other.mapGreen),
      mapWater: l(mapWater, other.mapWater),
      mapTree: l(mapTree, other.mapTree),
    );
  }
}
