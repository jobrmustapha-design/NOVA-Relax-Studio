import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('NovaSettings — valeurs par défaut', () {
    test('load() sur un stockage vide donne les défauts du contrat', () async {
      final settings = await NovaSettings.load();

      expect(settings.dark, isTrue);
      expect(settings.language, 'en');
      expect(settings.sound, isTrue);
      expect(settings.haptics, isTrue);
      expect(settings.reducedMotion, isFalse);
      expect(settings.reminder, isFalse);
      expect(settings.favorites, isEmpty);
      expect(settings.sessions, 0);
      expect(settings.totalSeconds, 0);
      expect(settings.lastExperience, isNull);
      expect(settings.strings.code, 'en');
      expect(settings.strings.isRtl, isFalse);
    });

    test('aucun favori par défaut', () async {
      final settings = await NovaSettings.load();
      for (final id in ExperienceId.values) {
        expect(settings.isFavorite(id), isFalse, reason: '$id');
      }
    });
  });

  group('NovaSettings — setters persistants', () {
    test('chaque setter met à jour, notifie et survit à un rechargement',
        () async {
      final settings = await NovaSettings.load();
      var notifications = 0;
      settings.addListener(() => notifications++);

      await settings.setDark(false);
      await settings.setLanguage('fr');
      await settings.setSound(false);
      await settings.setHaptics(false);
      await settings.setReducedMotion(true);
      await settings.setReminder(true);

      expect(settings.dark, isFalse);
      expect(settings.language, 'fr');
      expect(settings.sound, isFalse);
      expect(settings.haptics, isFalse);
      expect(settings.reducedMotion, isTrue);
      expect(settings.reminder, isTrue);
      expect(settings.strings.code, 'fr');
      expect(notifications, greaterThanOrEqualTo(6),
          reason: 'Chaque setter doit appeler notifyListeners');

      // Persistance réelle : une nouvelle instance relit le stockage.
      final reloaded = await NovaSettings.load();
      expect(reloaded.dark, isFalse);
      expect(reloaded.language, 'fr');
      expect(reloaded.sound, isFalse);
      expect(reloaded.haptics, isFalse);
      expect(reloaded.reducedMotion, isTrue);
      expect(reloaded.reminder, isTrue);
    });

    test('langue arabe : strings en RTL', () async {
      final settings = await NovaSettings.load();
      await settings.setLanguage('ar');
      expect(settings.strings.code, 'ar');
      expect(settings.strings.isRtl, isTrue);

      final reloaded = await NovaSettings.load();
      expect(reloaded.language, 'ar');
      expect(reloaded.strings.isRtl, isTrue);
    });

    test('revenir aux valeurs par défaut via les setters persiste aussi',
        () async {
      final settings = await NovaSettings.load();
      await settings.setDark(false);
      await settings.setDark(true);
      await settings.setLanguage('ar');
      await settings.setLanguage('en');

      final reloaded = await NovaSettings.load();
      expect(reloaded.dark, isTrue);
      expect(reloaded.language, 'en');
    });
  });

  group('NovaSettings — favoris', () {
    test('toggleFavorite ajoute, retire et persiste', () async {
      final settings = await NovaSettings.load();
      var notifications = 0;
      settings.addListener(() => notifications++);

      await settings.toggleFavorite(ExperienceId.zenGarden);
      await settings.toggleFavorite(ExperienceId.starDrift);

      expect(settings.isFavorite(ExperienceId.zenGarden), isTrue);
      expect(settings.isFavorite(ExperienceId.starDrift), isTrue);
      expect(settings.isFavorite(ExperienceId.orbit), isFalse);
      expect(settings.favorites, hasLength(2));
      expect(notifications, greaterThanOrEqualTo(2));

      var reloaded = await NovaSettings.load();
      expect(reloaded.isFavorite(ExperienceId.zenGarden), isTrue);
      expect(reloaded.isFavorite(ExperienceId.starDrift), isTrue);
      expect(reloaded.favorites, hasLength(2));

      await settings.toggleFavorite(ExperienceId.zenGarden);
      expect(settings.isFavorite(ExperienceId.zenGarden), isFalse);
      expect(settings.favorites, hasLength(1));

      reloaded = await NovaSettings.load();
      expect(reloaded.isFavorite(ExperienceId.zenGarden), isFalse);
      expect(reloaded.isFavorite(ExperienceId.starDrift), isTrue);
      expect(reloaded.favorites, hasLength(1));
    });
  });

  group('NovaSettings — sessions', () {
    test('recordSession cumule sessions, secondes et dernière expérience',
        () async {
      final settings = await NovaSettings.load();
      var notifications = 0;
      settings.addListener(() => notifications++);

      await settings.recordSession(ExperienceId.liquidFlow, 60);
      expect(settings.sessions, 1);
      expect(settings.totalSeconds, 60);
      expect(settings.lastExperience, ExperienceId.liquidFlow.name);

      await settings.recordSession(ExperienceId.breathingGlow, 180);
      expect(settings.sessions, 2);
      expect(settings.totalSeconds, 240);
      expect(settings.lastExperience, ExperienceId.breathingGlow.name);
      expect(notifications, greaterThanOrEqualTo(2));

      final reloaded = await NovaSettings.load();
      expect(reloaded.sessions, 2);
      expect(reloaded.totalSeconds, 240);
      expect(reloaded.lastExperience, ExperienceId.breathingGlow.name);
    });
  });

  group('NovaSettings — clearAll', () {
    test('clearAll réinitialise tout, y compris après rechargement', () async {
      final settings = await NovaSettings.load();
      await settings.setDark(false);
      await settings.setLanguage('ar');
      await settings.setSound(false);
      await settings.setHaptics(false);
      await settings.setReducedMotion(true);
      await settings.setReminder(true);
      await settings.toggleFavorite(ExperienceId.orbit);
      await settings.recordSession(ExperienceId.orbit, 300);

      var notifications = 0;
      settings.addListener(() => notifications++);
      await settings.clearAll();
      expect(notifications, greaterThanOrEqualTo(1));

      void expectDefaults(NovaSettings s, String label) {
        expect(s.dark, isTrue, reason: label);
        expect(s.language, 'en', reason: label);
        expect(s.sound, isTrue, reason: label);
        expect(s.haptics, isTrue, reason: label);
        expect(s.reducedMotion, isFalse, reason: label);
        expect(s.reminder, isFalse, reason: label);
        expect(s.favorites, isEmpty, reason: label);
        expect(s.sessions, 0, reason: label);
        expect(s.totalSeconds, 0, reason: label);
        expect(s.lastExperience, isNull, reason: label);
      }

      expectDefaults(settings, 'instance courante');
      expectDefaults(await NovaSettings.load(), 'après rechargement');
    });
  });
}
