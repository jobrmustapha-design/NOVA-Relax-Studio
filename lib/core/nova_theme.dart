import 'package:flutter/material.dart';

/// Palette NOVA : bleu nuit profond, cyan lumineux et or doux.
///
/// Les valeurs publiques sont pensées pour le thème sombre (signature de
/// l'app). Le thème clair réutilise les mêmes teintes assombries dans le
/// [ColorScheme] afin de garder des contrastes accessibles sur fond clair.
abstract final class NovaColors {
  /// Bleu nuit principal (surfaces sombres, texte sur fond clair).
  static const Color navy = Color(0xFF0A1B33);

  /// Bleu nuit le plus profond (fond du thème sombre).
  static const Color deepNavy = Color(0xFF050E1F);

  /// Surface sombre surélevée.
  static const Color surface = Color(0xFF102642);

  /// Surface sombre encore plus surélevée (cartes, feuilles).
  static const Color surface2 = Color(0xFF16304F);

  /// Cyan signature (accent principal sur fond sombre).
  static const Color cyan = Color(0xFF22D3EE);

  /// Or signature (accent secondaire, récompenses, sélection douce).
  static const Color gold = Color(0xFFE8B84B);

  /// Texte secondaire sur fond sombre (contraste > 7:1 sur [deepNavy]).
  static const Color muted = Color(0xFFA9BED6);

  /// Encre : texte principal sur fond clair, texte sur cyan/or.
  static const Color ink = Color(0xFF0B1D33);

  /// Papier : fond du thème clair, texte principal sur fond sombre.
  static const Color paper = Color(0xFFF4F8FC);
}

/// Thèmes Material 3 de NOVA Relax Studio.
///
/// Aucune police externe (pas de google_fonts, aucun réseau) : police
/// système avec replis couvrant le latin et l'arabe.
abstract final class NovaTheme {
  static const List<String> _fontFamilyFallback = <String>[
    'Roboto',
    'Noto Sans Arabic',
    'Noto Sans',
    'sans-serif',
  ];

  // Variantes assombries pour le thème clair : le cyan et l'or vifs n'ont
  // pas un contraste suffisant en texte sur fond clair.
  static const Color _cyanDeep = Color(0xFF006B7D);
  static const Color _goldDeep = Color(0xFF7A5B00);
  static const Color _mutedLight = Color(0xFF44586F);

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: NovaColors.cyan,
      onPrimary: NovaColors.deepNavy,
      primaryContainer: Color(0xFF0E3A4A),
      onPrimaryContainer: Color(0xFFA5ECF7),
      secondary: NovaColors.gold,
      onSecondary: NovaColors.deepNavy,
      secondaryContainer: Color(0xFF4A3A10),
      onSecondaryContainer: Color(0xFFF7DC9A),
      tertiary: Color(0xFF8FE8F2),
      onTertiary: NovaColors.deepNavy,
      tertiaryContainer: Color(0xFF173F52),
      onTertiaryContainer: Color(0xFFC9F2F8),
      error: Color(0xFFFFB4A8),
      onError: Color(0xFF5F1410),
      errorContainer: Color(0xFF7A271E),
      onErrorContainer: Color(0xFFFFDAD4),
      surface: NovaColors.navy,
      onSurface: NovaColors.paper,
      onSurfaceVariant: NovaColors.muted,
      surfaceContainerLowest: NovaColors.deepNavy,
      surfaceContainerLow: Color(0xFF07162B),
      surfaceContainer: NovaColors.surface,
      surfaceContainerHigh: NovaColors.surface2,
      surfaceContainerHighest: Color(0xFF1D3A5F),
      outline: Color(0xFF5E7CA3),
      outlineVariant: Color(0xFF2A4568),
      inverseSurface: NovaColors.paper,
      onInverseSurface: NovaColors.ink,
      inversePrimary: _cyanDeep,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      surfaceTint: NovaColors.cyan,
    );
    return _build(scheme, scaffold: NovaColors.deepNavy);
  }

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: _cyanDeep,
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFC7EEF5),
      onPrimaryContainer: Color(0xFF00323B),
      secondary: _goldDeep,
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFFBE3A7),
      onSecondaryContainer: Color(0xFF3D2E00),
      tertiary: Color(0xFF315C8A),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFD6E6F5),
      onTertiaryContainer: Color(0xFF0E2C47),
      error: Color(0xFFB3261E),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFF9DEDC),
      onErrorContainer: Color(0xFF410E0B),
      surface: Color(0xFFFFFFFF),
      onSurface: NovaColors.ink,
      onSurfaceVariant: _mutedLight,
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFEFF5FA),
      surfaceContainer: Color(0xFFE6EFF7),
      surfaceContainerHigh: Color(0xFFDCE9F4),
      surfaceContainerHighest: Color(0xFFCFDFEE),
      outline: Color(0xFF6B8199),
      outlineVariant: Color(0xFFC2D2E2),
      inverseSurface: NovaColors.navy,
      onInverseSurface: NovaColors.paper,
      inversePrimary: NovaColors.cyan,
      shadow: Color(0xFF0B1D33),
      scrim: Color(0xFF000000),
      surfaceTint: _cyanDeep,
    );
    return _build(scheme, scaffold: NovaColors.paper);
  }

  static ThemeData _build(ColorScheme scheme, {required Color scaffold}) {
    final textTheme = _textTheme(scheme);
    final isDark = scheme.brightness == Brightness.dark;

    final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    );
    // Cibles tactiles d'au moins 48 dp, même sur petits écrans.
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
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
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
          textStyle: WidgetStatePropertyAll<TextStyle?>(
            textTheme.labelLarge,
          ),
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
              return BorderSide(
                color: scheme.onSurface.withValues(alpha: 0.12),
              );
            }
            return BorderSide(color: scheme.outline);
          }),
          textStyle: WidgetStatePropertyAll<TextStyle?>(
            textTheme.labelLarge,
          ),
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
          textStyle: WidgetStatePropertyAll<TextStyle?>(
            textTheme.labelLarge,
          ),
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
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
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        tileColor: Colors.transparent,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minTileHeight: 56,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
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
            color:
                selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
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

  /// Échelle typographique sobre : lisible sur petit écran, jamais géante,
  /// interlignes généreux pour l'arabe comme pour le latin.
  static TextTheme _textTheme(ColorScheme scheme) {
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
}
