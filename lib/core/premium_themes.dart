import 'package:flutter/material.dart';

import 'nova_theme.dart';

/// The four premium themes of NOVA Relax Studio.
///
/// Each palette is a complete Material 3 colour scheme for both
/// brightnesses, built on the same design system as [NovaTheme]
/// (deep tinted night surfaces, a luminous primary, the signature gold
/// as secondary, cyan-family tertiary, identical component shapes,
/// paddings and 48 dp touch targets). Applying a premium theme is
/// therefore a drop-in replacement:
///
/// ```dart
/// MaterialApp(
///   theme: premiumThemeById(PremiumThemeId.forest).themeData(Brightness.light),
///   darkTheme: premiumThemeById(PremiumThemeId.forest).themeData(Brightness.dark),
/// )
/// ```
///
/// Display names and descriptions are localised through the
/// `premium.theme.<id>.name` / `premium.theme.<id>.desc` l10n keys
/// (see [PremiumThemePalette.nameKey] and [PremiumThemePalette.descKey]).
enum PremiumThemeId {
  /// Deep green night, mint primary.
  forest,

  /// Plum twilight, coral primary.
  dusk,

  /// Abyssal blue, bright cyan primary.
  deepOcean,

  /// Powdered rose on dark plum.
  powderRose,
}

/// One premium theme: full light and dark palettes plus preview data.
class PremiumThemePalette {
  const PremiumThemePalette({
    required this.id,
    required this.icon,
    required this.swatches,
    required this.darkScheme,
    required this.lightScheme,
    required this.scaffoldDark,
    required this.scaffoldLight,
  });

  final PremiumThemeId id;

  /// Representative icon for pickers and store-style listings.
  final IconData icon;

  /// Three preview colours (night surface, primary, gold) for pickers.
  final List<Color> swatches;

  /// Complete dark [ColorScheme] (every role defined, no defaults).
  final ColorScheme darkScheme;

  /// Complete light [ColorScheme] (every role defined, no defaults).
  final ColorScheme lightScheme;

  /// Scaffold background paired with [darkScheme].
  final Color scaffoldDark;

  /// Scaffold background paired with [lightScheme].
  final Color scaffoldLight;

  /// l10n key of the localised theme name, e.g. `premium.theme.forest.name`.
  String get nameKey => 'premium.theme.${id.name}.name';

  /// l10n key of the localised theme description.
  String get descKey => 'premium.theme.${id.name}.desc';

  ColorScheme schemeFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkScheme : lightScheme;

  Color scaffoldFor(Brightness brightness) =>
      brightness == Brightness.dark ? scaffoldDark : scaffoldLight;

  /// Builds the full [ThemeData] for [brightness], with the same
  /// component styling as [NovaTheme] so every screen (cards, buttons,
  /// chips, switches, navigation…) really adopts the palette.
  ThemeData themeData(Brightness brightness) =>
      _buildPremiumTheme(schemeFor(brightness), scaffoldFor(brightness));

  /// Convenience getter for `MaterialApp.darkTheme`.
  ThemeData get darkTheme => themeData(Brightness.dark);

  /// Convenience getter for `MaterialApp.theme`.
  ThemeData get lightTheme => themeData(Brightness.light);
}

/// All premium themes, in display order.
const List<PremiumThemePalette> kPremiumThemes = <PremiumThemePalette>[
  _forest,
  _dusk,
  _deepOcean,
  _powderRose,
];

/// Looks up a premium theme by [id]. Never throws: every enum value has
/// a palette in [kPremiumThemes].
PremiumThemePalette premiumThemeById(PremiumThemeId id) =>
    kPremiumThemes.firstWhere((theme) => theme.id == id);

/// Parses a persisted [PremiumThemeId.name] (settings storage).
/// Returns `null` for `null`, empty or unknown values, so callers can
/// fall back to the free [NovaTheme].
PremiumThemeId? premiumThemeIdFromName(String? name) {
  for (final id in PremiumThemeId.values) {
    if (id.name == name) return id;
  }
  return null;
}

/// Shortcut for `premiumThemeById(id).themeData(brightness)`.
ThemeData premiumThemeData(PremiumThemeId id, Brightness brightness) =>
    premiumThemeById(id).themeData(brightness);

// --- Palettes ---------------------------------------------------------------
//
// Anchors shared with the free design system: signature gold
// (NovaColors.gold) as secondary in dark mode, its deepened variant
// 0xFF7A5B00 in light mode, and cyan-family tertiaries. Error roles are
// identical to NovaTheme so error states never change meaning.

const Color _goldDeep = Color(0xFF7A5B00);
const Color _goldContainerDark = Color(0xFF4A3A10);
const Color _onGoldContainerDark = Color(0xFFF7DC9A);
const Color _goldContainerLight = Color(0xFFFBE3A7);
const Color _onGoldContainerLight = Color(0xFF3D2E00);
const Color _onGoldDark = Color(0xFF241A02);

const Color _errorDark = Color(0xFFFFB4A8);
const Color _onErrorDark = Color(0xFF5F1410);
const Color _errorContainerDark = Color(0xFF7A271E);
const Color _onErrorContainerDark = Color(0xFFFFDAD4);
const Color _errorLight = Color(0xFFB3261E);
const Color _errorContainerLight = Color(0xFFF9DEDC);
const Color _onErrorContainerLight = Color(0xFF410E0B);

const PremiumThemePalette _forest = PremiumThemePalette(
  id: PremiumThemeId.forest,
  icon: Icons.forest_rounded,
  swatches: <Color>[Color(0xFF0B2417), Color(0xFF5FD68B), NovaColors.gold],
  scaffoldDark: Color(0xFF06170F),
  scaffoldLight: Color(0xFFF2F8F1),
  darkScheme: ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF5FD68B),
    onPrimary: Color(0xFF05240F),
    primaryContainer: Color(0xFF174A2C),
    onPrimaryContainer: Color(0xFFB9F2CC),
    secondary: NovaColors.gold,
    onSecondary: _onGoldDark,
    secondaryContainer: _goldContainerDark,
    onSecondaryContainer: _onGoldContainerDark,
    tertiary: Color(0xFF6FE3E8),
    onTertiary: Color(0xFF06303A),
    tertiaryContainer: Color(0xFF14424A),
    onTertiaryContainer: Color(0xFFC4F2F5),
    error: _errorDark,
    onError: _onErrorDark,
    errorContainer: _errorContainerDark,
    onErrorContainer: _onErrorContainerDark,
    surface: Color(0xFF0B2417),
    onSurface: Color(0xFFEAF6EE),
    onSurfaceVariant: Color(0xFFAEC9B6),
    surfaceContainerLowest: Color(0xFF06170F),
    surfaceContainerLow: Color(0xFF081D12),
    surfaceContainer: Color(0xFF0F2E1E),
    surfaceContainerHigh: Color(0xFF153B27),
    surfaceContainerHighest: Color(0xFF1C4A32),
    outline: Color(0xFF5F8570),
    outlineVariant: Color(0xFF274636),
    inverseSurface: Color(0xFFEAF6EE),
    onInverseSurface: Color(0xFF0B2417),
    inversePrimary: Color(0xFF1B7A43),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF5FD68B),
  ),
  lightScheme: ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1B7A43),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFC9EED2),
    onPrimaryContainer: Color(0xFF0A3D20),
    secondary: _goldDeep,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _goldContainerLight,
    onSecondaryContainer: _onGoldContainerLight,
    tertiary: Color(0xFF006B7D),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFC7EEF5),
    onTertiaryContainer: Color(0xFF00323B),
    error: _errorLight,
    onError: Color(0xFFFFFFFF),
    errorContainer: _errorContainerLight,
    onErrorContainer: _onErrorContainerLight,
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF10241A),
    onSurfaceVariant: Color(0xFF42584A),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFEAF4E8),
    surfaceContainer: Color(0xFFDDEEDB),
    surfaceContainerHigh: Color(0xFFD0E6CE),
    surfaceContainerHighest: Color(0xFFC2DCBE),
    outline: Color(0xFF6E8A78),
    outlineVariant: Color(0xFFC4D8C6),
    inverseSurface: Color(0xFF0B2417),
    onInverseSurface: Color(0xFFEAF6EE),
    inversePrimary: Color(0xFF5FD68B),
    shadow: Color(0xFF10241A),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF1B7A43),
  ),
);

const PremiumThemePalette _dusk = PremiumThemePalette(
  id: PremiumThemeId.dusk,
  icon: Icons.wb_twilight_rounded,
  swatches: <Color>[Color(0xFF211239), Color(0xFFFFA26B), NovaColors.gold],
  scaffoldDark: Color(0xFF150B26),
  scaffoldLight: Color(0xFFFBF4EE),
  darkScheme: ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFFFA26B),
    onPrimary: Color(0xFF3A1808),
    primaryContainer: Color(0xFF5A2E14),
    onPrimaryContainer: Color(0xFFFFDCC4),
    secondary: NovaColors.gold,
    onSecondary: _onGoldDark,
    secondaryContainer: _goldContainerDark,
    onSecondaryContainer: _onGoldContainerDark,
    tertiary: Color(0xFFC4A8FF),
    onTertiary: Color(0xFF2A1450),
    tertiaryContainer: Color(0xFF3E2A6B),
    onTertiaryContainer: Color(0xFFE6DBFF),
    error: _errorDark,
    onError: _onErrorDark,
    errorContainer: _errorContainerDark,
    onErrorContainer: _onErrorContainerDark,
    surface: Color(0xFF211239),
    onSurface: Color(0xFFF6EEFC),
    onSurfaceVariant: Color(0xFFC9B8DE),
    surfaceContainerLowest: Color(0xFF150B26),
    surfaceContainerLow: Color(0xFF1A0E30),
    surfaceContainer: Color(0xFF2A1847),
    surfaceContainerHigh: Color(0xFF36205A),
    surfaceContainerHighest: Color(0xFF432A6E),
    outline: Color(0xFF8A72AC),
    outlineVariant: Color(0xFF3E2C5C),
    inverseSurface: Color(0xFFF6EEFC),
    onInverseSurface: Color(0xFF211239),
    inversePrimary: Color(0xFFB3541E),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFFFA26B),
  ),
  lightScheme: ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFB3541E),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFDCC4),
    onPrimaryContainer: Color(0xFF4A2008),
    secondary: _goldDeep,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _goldContainerLight,
    onSecondaryContainer: _onGoldContainerLight,
    tertiary: Color(0xFF5B3FA8),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE6DBFF),
    onTertiaryContainer: Color(0xFF2A1450),
    error: _errorLight,
    onError: Color(0xFFFFFFFF),
    errorContainer: _errorContainerLight,
    onErrorContainer: _onErrorContainerLight,
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF2A1830),
    onSurfaceVariant: Color(0xFF5C4A63),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7EDE4),
    surfaceContainer: Color(0xFFF1E2D6),
    surfaceContainerHigh: Color(0xFFEAD6C6),
    surfaceContainerHighest: Color(0xFFE2C8B2),
    outline: Color(0xFF9A7F8E),
    outlineVariant: Color(0xFFDECBD2),
    inverseSurface: Color(0xFF211239),
    onInverseSurface: Color(0xFFF6EEFC),
    inversePrimary: Color(0xFFFFA26B),
    shadow: Color(0xFF2A1830),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFB3541E),
  ),
);

const PremiumThemePalette _deepOcean = PremiumThemePalette(
  id: PremiumThemeId.deepOcean,
  icon: Icons.waves_rounded,
  swatches: <Color>[Color(0xFF06263B), Color(0xFF38E1FF), NovaColors.gold],
  scaffoldDark: Color(0xFF02141F),
  scaffoldLight: Color(0xFFEFF8FB),
  darkScheme: ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF38E1FF),
    onPrimary: Color(0xFF02303D),
    primaryContainer: Color(0xFF0A4256),
    onPrimaryContainer: Color(0xFFB5F2FF),
    secondary: NovaColors.gold,
    onSecondary: _onGoldDark,
    secondaryContainer: _goldContainerDark,
    onSecondaryContainer: _onGoldContainerDark,
    tertiary: Color(0xFF4FE3C1),
    onTertiary: Color(0xFF04382B),
    tertiaryContainer: Color(0xFF0E4A3A),
    onTertiaryContainer: Color(0xFFBFF5E4),
    error: _errorDark,
    onError: _onErrorDark,
    errorContainer: _errorContainerDark,
    onErrorContainer: _onErrorContainerDark,
    surface: Color(0xFF06263B),
    onSurface: Color(0xFFEAF7FC),
    onSurfaceVariant: Color(0xFFA5C6D6),
    surfaceContainerLowest: Color(0xFF02141F),
    surfaceContainerLow: Color(0xFF041D2E),
    surfaceContainer: Color(0xFF0A324E),
    surfaceContainerHigh: Color(0xFF0F4062),
    surfaceContainerHighest: Color(0xFF154E77),
    outline: Color(0xFF5B84A0),
    outlineVariant: Color(0xFF1E4258),
    inverseSurface: Color(0xFFEAF7FC),
    onInverseSurface: Color(0xFF06263B),
    inversePrimary: Color(0xFF006E8A),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF38E1FF),
  ),
  lightScheme: ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF006E8A),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFBDEBF7),
    onPrimaryContainer: Color(0xFF02303D),
    secondary: _goldDeep,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _goldContainerLight,
    onSecondaryContainer: _onGoldContainerLight,
    tertiary: Color(0xFF00705A),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFBFF0E0),
    onTertiaryContainer: Color(0xFF04382B),
    error: _errorLight,
    onError: Color(0xFFFFFFFF),
    errorContainer: _errorContainerLight,
    onErrorContainer: _onErrorContainerLight,
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF0A2433),
    onSurfaceVariant: Color(0xFF3F5A6B),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFE2F1F7),
    surfaceContainer: Color(0xFFD2E8F2),
    surfaceContainerHigh: Color(0xFFC0DEEC),
    surfaceContainerHighest: Color(0xFFADD2E4),
    outline: Color(0xFF6E8FA3),
    outlineVariant: Color(0xFFBFD9E6),
    inverseSurface: Color(0xFF06263B),
    onInverseSurface: Color(0xFFEAF7FC),
    inversePrimary: Color(0xFF38E1FF),
    shadow: Color(0xFF0A2433),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF006E8A),
  ),
);

const PremiumThemePalette _powderRose = PremiumThemePalette(
  id: PremiumThemeId.powderRose,
  icon: Icons.local_florist_rounded,
  swatches: <Color>[Color(0xFF2C1830), Color(0xFFF2A7C3), NovaColors.gold],
  scaffoldDark: Color(0xFF1D0F1C),
  scaffoldLight: Color(0xFFFDF5F7),
  darkScheme: ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFF2A7C3),
    onPrimary: Color(0xFF3D1226),
    primaryContainer: Color(0xFF5A2742),
    onPrimaryContainer: Color(0xFFFFD9E6),
    secondary: NovaColors.gold,
    onSecondary: _onGoldDark,
    secondaryContainer: _goldContainerDark,
    onSecondaryContainer: _onGoldContainerDark,
    tertiary: Color(0xFF8FE8F2),
    onTertiary: Color(0xFF0A2E38),
    tertiaryContainer: Color(0xFF1E4550),
    onTertiaryContainer: Color(0xFFC9F2F8),
    error: _errorDark,
    onError: _onErrorDark,
    errorContainer: _errorContainerDark,
    onErrorContainer: _onErrorContainerDark,
    surface: Color(0xFF2C1830),
    onSurface: Color(0xFFFBF0F5),
    onSurfaceVariant: Color(0xFFD8BCC9),
    surfaceContainerLowest: Color(0xFF1D0F1C),
    surfaceContainerLow: Color(0xFF241325),
    surfaceContainer: Color(0xFF382040),
    surfaceContainerHigh: Color(0xFF452A50),
    surfaceContainerHighest: Color(0xFF533562),
    outline: Color(0xFFA07E96),
    outlineVariant: Color(0xFF4A3049),
    inverseSurface: Color(0xFFFBF0F5),
    onInverseSurface: Color(0xFF2C1830),
    inversePrimary: Color(0xFFA63D68),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFF2A7C3),
  ),
  lightScheme: ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFA63D68),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFD9E6),
    onPrimaryContainer: Color(0xFF4A122C),
    secondary: _goldDeep,
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: _goldContainerLight,
    onSecondaryContainer: _onGoldContainerLight,
    tertiary: Color(0xFF006B7D),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFC7EEF5),
    onTertiaryContainer: Color(0xFF00323B),
    error: _errorLight,
    onError: Color(0xFFFFFFFF),
    errorContainer: _errorContainerLight,
    onErrorContainer: _onErrorContainerLight,
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF33182A),
    onSurfaceVariant: Color(0xFF64475A),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFAEAF0),
    surfaceContainer: Color(0xFFF5DCE6),
    surfaceContainerHigh: Color(0xFFEFCCDB),
    surfaceContainerHighest: Color(0xFFE8BACE),
    outline: Color(0xFFA38095),
    outlineVariant: Color(0xFFE4C6D4),
    inverseSurface: Color(0xFF2C1830),
    onInverseSurface: Color(0xFFFBF0F5),
    inversePrimary: Color(0xFFF2A7C3),
    shadow: Color(0xFF33182A),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFA63D68),
  ),
);

// --- ThemeData construction -------------------------------------------------
//
// Mirrors NovaTheme._build (private there) so premium palettes keep the
// exact same shapes, typography and touch targets as the free theme;
// only the colours change. Keep the two builders in sync.

const List<String> _fontFamilyFallback = <String>[
  'Roboto',
  'Noto Sans Arabic',
  'Noto Sans',
  'sans-serif',
];

ThemeData _buildPremiumTheme(ColorScheme scheme, Color scaffold) {
  final textTheme = _textTheme(scheme);
  final isDark = scheme.brightness == Brightness.dark;

  final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  );
  const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
    EdgeInsets.symmetric(horizontal: 20, vertical: 14),
  );
  const buttonMinSize = WidgetStatePropertyAll<Size>(Size(48, 48));

  OutlineInputBorder inputBorder(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scaffold,
    canvasColor: scheme.surface,
    dividerColor: scheme.outlineVariant,
    shadowColor: scheme.shadow,
    hintColor: scheme.onSurfaceVariant,
    disabledColor: scheme.onSurface.withValues(alpha: 0.38),
    focusColor: scheme.primary.withValues(alpha: 0.14),
    hoverColor: scheme.primary.withValues(alpha: 0.08),
    highlightColor: scheme.primary.withValues(alpha: 0.10),
    splashColor: scheme.primary.withValues(alpha: 0.12),
    fontFamilyFallback: _fontFamilyFallback,
    textTheme: textTheme,
    iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
    primaryIconTheme: IconThemeData(color: scheme.onSurface, size: 24),
    visualDensity: VisualDensity.adaptivePlatformDensity,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: AppBarThemeData(
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 24),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      shadowColor: scheme.shadow.withValues(alpha: isDark ? 0.35 : 0.10),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.12);
          }
          return scheme.primary;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          return scheme.onPrimary;
        }),
        textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        padding: buttonPadding,
        minimumSize: buttonMinSize,
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          return scheme.primary;
        }),
        side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: scheme.onSurface.withValues(alpha: 0.12));
          }
          return BorderSide(color: scheme.outline);
        }),
        textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        padding: buttonPadding,
        minimumSize: buttonMinSize,
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          return scheme.primary;
        }),
        textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        padding: buttonPadding,
        minimumSize: buttonMinSize,
        shape: buttonShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStatePropertyAll<Color>(scheme.onSurface),
        minimumSize: buttonMinSize,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      disabledColor: scheme.onSurface.withValues(alpha: 0.08),
      checkmarkColor: scheme.onPrimaryContainer,
      labelStyle: textTheme.labelLarge,
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(
        color: scheme.onPrimaryContainer,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
      elevation: 0,
      pressElevation: 0,
      showCheckmark: true,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      hintStyle: textTheme.bodyLarge?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      labelStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      floatingLabelStyle: textTheme.bodySmall?.copyWith(
        color: scheme.primary,
        fontWeight: FontWeight.w600,
      ),
      prefixIconColor: scheme.onSurfaceVariant,
      suffixIconColor: scheme.onSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: inputBorder(scheme.outlineVariant),
      enabledBorder: inputBorder(scheme.outlineVariant),
      focusedBorder: inputBorder(scheme.primary, 2),
      errorBorder: inputBorder(scheme.error),
      focusedErrorBorder: inputBorder(scheme.error, 2),
      disabledBorder: inputBorder(
        scheme.outlineVariant.withValues(alpha: 0.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurface.withValues(alpha: 0.38);
        }
        if (states.contains(WidgetState.selected)) {
          return scheme.onPrimary;
        }
        return scheme.onSurfaceVariant;
      }),
      trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurface.withValues(alpha: 0.12);
        }
        if (states.contains(WidgetState.selected)) {
          return scheme.primary;
        }
        return scheme.surfaceContainerHighest;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.transparent;
        }
        return scheme.outline;
      }),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.14),
      valueIndicatorColor: scheme.inverseSurface,
      valueIndicatorTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
      circularTrackColor: scheme.surfaceContainerHighest,
      refreshBackgroundColor: scheme.surfaceContainer,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      tileColor: Colors.transparent,
      selectedTileColor: scheme.primaryContainer,
      selectedColor: scheme.onPrimaryContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minTileHeight: 56,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: textTheme.titleMedium,
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      height: 68,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          size: 24,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.secondary,
      dividerColor: Colors.transparent,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelLarge,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: textTheme.headlineSmall,
      contentTextStyle: textTheme.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      modalBackgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: textTheme.bodyLarge,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: scheme.inversePrimary,
      elevation: 6,
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: textTheme.bodySmall?.copyWith(
        color: scheme.onInverseSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: scheme.primary,
      selectionColor: scheme.primary.withValues(alpha: 0.28),
      selectionHandleColor: scheme.primary,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll<Color>(
        scheme.outline.withValues(alpha: 0.7),
      ),
      thickness: const WidgetStatePropertyAll<double>(4),
      radius: const Radius.circular(999),
      interactive: true,
    ),
  );
}

/// Same type scale as [NovaTheme] (kept in sync manually).
TextTheme _textTheme(ColorScheme scheme) {
  final base = TextStyle(
    color: scheme.onSurface,
    fontFamilyFallback: _fontFamilyFallback,
  );
  return TextTheme(
    displaySmall: base.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w700,
      height: 1.15,
      letterSpacing: -0.5,
    ),
    headlineMedium: base.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.25,
    ),
    headlineSmall: base.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.25,
    ),
    titleLarge: base.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.3,
    ),
    titleMedium: base.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleSmall: base.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    bodyLarge: base.copyWith(fontSize: 16, height: 1.5),
    bodyMedium: base.copyWith(fontSize: 14, height: 1.45),
    bodySmall: base.copyWith(
      fontSize: 12,
      height: 1.4,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: base.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    labelMedium: base.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: 0.4,
    ),
    labelSmall: base.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: 0.5,
    ),
  );
}
