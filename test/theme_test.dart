import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/nova_theme.dart';

void main() {
  group('NovaTheme', () {
    test('dark() est un thème sombre Material 3', () {
      final theme = NovaTheme.dark();
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.brightness, Brightness.dark);
      expect(theme.useMaterial3, isTrue);
    });

    test('light() est un thème clair Material 3', () {
      final theme = NovaTheme.light();
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.brightness, Brightness.light);
      expect(theme.useMaterial3, isTrue);
    });

    test('le fond sombre est réellement plus sombre que le fond clair', () {
      final dark = NovaTheme.dark();
      final light = NovaTheme.light();
      expect(
          dark.scaffoldBackgroundColor, isNot(light.scaffoldBackgroundColor));
      expect(
        dark.scaffoldBackgroundColor.computeLuminance(),
        lessThan(light.scaffoldBackgroundColor.computeLuminance()),
      );
      expect(
        dark.colorScheme.surface.computeLuminance(),
        lessThan(light.colorScheme.surface.computeLuminance()),
      );
    });

    test('le texte principal contraste avec le fond dans les deux thèmes', () {
      final dark = NovaTheme.dark();
      final light = NovaTheme.light();
      // Thème sombre : texte clair sur fond sombre.
      expect(
        dark.colorScheme.onSurface.computeLuminance(),
        greaterThan(dark.scaffoldBackgroundColor.computeLuminance()),
      );
      // Thème clair : texte sombre sur fond clair.
      expect(
        light.colorScheme.onSurface.computeLuminance(),
        lessThan(light.scaffoldBackgroundColor.computeLuminance()),
      );
    });

    test('dark() et light() sont stables entre deux appels', () {
      expect(NovaTheme.dark().scaffoldBackgroundColor,
          NovaTheme.dark().scaffoldBackgroundColor);
      expect(NovaTheme.light().scaffoldBackgroundColor,
          NovaTheme.light().scaffoldBackgroundColor);
      expect(NovaTheme.dark().colorScheme.primary,
          NovaTheme.dark().colorScheme.primary);
    });
  });

  group('NovaColors', () {
    test('les 9 couleurs de la palette sont distinctes', () {
      final palette = <Color>{
        NovaColors.navy,
        NovaColors.deepNavy,
        NovaColors.surface,
        NovaColors.surface2,
        NovaColors.cyan,
        NovaColors.gold,
        NovaColors.muted,
        NovaColors.ink,
        NovaColors.paper,
      };
      expect(palette, hasLength(9));
    });

    test('deepNavy est plus sombre que navy, paper plus clair que ink', () {
      expect(NovaColors.deepNavy.computeLuminance(),
          lessThan(NovaColors.navy.computeLuminance()));
      expect(NovaColors.paper.computeLuminance(),
          greaterThan(NovaColors.ink.computeLuminance()));
    });
  });
}
