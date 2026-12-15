import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';
import 'package:nova_relax_studio/core/ritual.dart';
import 'package:nova_relax_studio/core/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ordinal civil d'une date (année, mois, jour).
int ord(int year, int month, int day) =>
    civilOrdinal(DateTime(year, month, day));

/// Applique une suite de complétions datées (janvier 2027 par défaut).
StreakState applyDays(List<int> days, {int year = 2027, int month = 1}) {
  var state = const StreakState();
  for (final day in days) {
    state = state.applyCompletion(ord(year, month, day));
  }
  return state;
}

void main() {
  group('Série douce — les 12 cas datés du plan §4.4', () {
    test('cas 1 : complétions 1, 2, 3 janv. 2027 → série 3', () {
      final state = applyDays(<int>[1, 2, 3]);
      expect(state.length, 3);
      expect(state.graceDates, isEmpty);
      expect(state.best, 3);
    });

    test('cas 2 : 1, 3 janv. (2 manqué, 1re grâce) → série 2, grâce du 2', () {
      final state = applyDays(<int>[1, 3]);
      expect(state.length, 2);
      expect(state.graceDates, <int>{ord(2027, 1, 2)});
    });

    test('cas 3 : suite du 2, complétion 5 janv. → grâce refusée, série 1', () {
      final state = applyDays(<int>[1, 3, 5]);
      expect(state.length, 1);
      expect(state.segmentDates, <int>{ord(2027, 1, 5)});
      expect(state.graceDates, isEmpty);
      expect(state.best, 2, reason: 'meilleure série conservée');
    });

    test(
        'cas 4 : 1,3,4,5,6,7,8,10 janv. (grâces 2 et 9, écart 7 j) '
        '→ série conservée, 8 jours complétés', () {
      final state = applyDays(<int>[1, 3, 4, 5, 6, 7, 8, 10]);
      expect(state.length, 8);
      expect(
        state.graceDates,
        <int>{ord(2027, 1, 2), ord(2027, 1, 9)},
      );
    });

    test(
        'cas 5 : comme 4 mais complétion 9 janv. (grâces 2 et 8, écart 6 j) '
        '→ grâce refusée, nouveau segment', () {
      final state = applyDays(<int>[1, 3, 4, 5, 6, 7, 9]);
      expect(state.length, 1);
      expect(state.segmentDates, <int>{ord(2027, 1, 9)});
      expect(state.graceDates, isEmpty);
      expect(state.best, 6);
    });

    test('cas 6 : un jour sur deux 1, 3, 5, 7 → rupture dès le 5', () {
      final after5 = applyDays(<int>[1, 3, 5]);
      expect(after5.length, 1, reason: 'rupture dès le 5 janvier');
      // Après la rupture, le nouveau segment repart avec une grâce
      // fraîche : {5, 7} série 2. À 50 % de présence, la série
      // oscille entre 1 et 2 et ne grandit jamais (plan §4.4 :
      // présence minimale 6 jours sur 7 en régime établi).
      final after7 = applyDays(<int>[1, 3, 5, 7]);
      expect(after7.length, 2);
      expect(after7.segmentDates, <int>{ord(2027, 1, 5), ord(2027, 1, 7)});
      final longRun = applyDays(<int>[1, 3, 5, 7, 9, 11, 13, 15]);
      expect(longRun.length, lessThanOrEqualTo(2));
      expect(longRun.best, 2);
    });

    test(
        'cas 7 : absence longue 1 janv. → retour 20 janv. : nouveau '
        'segment série 1, historique conservé', () {
      final state = applyDays(<int>[1, 20]);
      expect(state.length, 1);
      expect(state.best, 1);
      // L'affichage avant le retour est « repartie », jamais punitif.
      final before = applyDays(<int>[1]).displayFor(ord(2027, 1, 20));
      expect(before.kind, StreakDisplayKind.restarted);
      expect(before.best, 1);
    });

    test(
        'cas 8 : DST printemps Paris 28 mars 2027 (jour de 23 h) : '
        '27, 28, 29 mars → série 3, aucun jour fantôme', () {
      var state = const StreakState();
      for (final day in <int>[27, 28, 29]) {
        state = state.applyCompletion(ord(2027, 3, day));
      }
      expect(state.length, 3);
      // Les ordinaux civils sont consécutifs malgré le jour de 23 h.
      expect(ord(2027, 3, 28) - ord(2027, 3, 27), 1);
      expect(ord(2027, 3, 29) - ord(2027, 3, 28), 1);
    });

    test(
        'cas 9 : DST automne Paris 31 oct. 2027 (jour de 25 h) : '
        '30, 31 oct., 1er nov. → série 3', () {
      var state = const StreakState();
      state = state.applyCompletion(ord(2027, 10, 30));
      state = state.applyCompletion(ord(2027, 10, 31));
      state = state.applyCompletion(ord(2027, 11, 1));
      expect(state.length, 3);
      expect(ord(2027, 11, 1) - ord(2027, 10, 31), 1);
    });

    test(
        'cas 10 : voyage fuseau, 1 janv. 23 h Paris puis 2 janv. 01 h '
        'locale après vol vers l\u2019est → pas de double comptage', () {
      // Les dates civiles locales sont le 1er puis le 2 : deux jours
      // civils distincts, chacun compté une fois. Refaire le 2 (même
      // date civile relue après le vol) ne compte pas double.
      var state = const StreakState();
      state = state.applyCompletion(civilOrdinal(DateTime(2027, 1, 1, 23)));
      state = state.applyCompletion(civilOrdinal(DateTime(2027, 1, 2, 1)));
      expect(state.length, 2);
      final again =
          state.applyCompletion(civilOrdinal(DateTime(2027, 1, 2, 23)));
      expect(again.length, 2);
      expect(again.segmentDates, state.segmentDates);
    });

    test(
        'cas 11 : date reculée manuellement, complétion « hier » '
        '→ aucun changement (cas 1)', () {
      final state = applyDays(<int>[1, 2, 3]);
      final back = state.applyCompletion(ord(2027, 1, 2));
      expect(back.length, 3);
      expect(back.segmentDates, state.segmentDates);
      expect(back.graceDates, state.graceDates);
      final sameDay = state.applyCompletion(ord(2027, 1, 3));
      expect(sameDay.length, 3, reason: 'refaire le même jour : pas de +1');
    });

    test(
        'cas 12 : réouverture après 1 jour manqué avec grâce disponible '
        '→ « grâce en cours », état persisté inchangé', () {
      final state = applyDays(<int>[1, 2, 3]);
      final display = state.displayFor(ord(2027, 1, 5));
      expect(display.kind, StreakDisplayKind.graceInProgress);
      expect(display.length, 3);
      // L'affichage ne modifie rien.
      expect(state.segmentDates, hasLength(3));
      expect(state.graceDates, isEmpty);
      // Et la complétion du 5 consomme bien la grâce du 4.
      final after = state.applyCompletion(ord(2027, 1, 5));
      expect(after.length, 4);
      expect(after.graceDates, <int>{ord(2027, 1, 4)});
    });

    test('affichage : vivant hier/aujourd\u2019hui, repartie si grâce épuisée',
        () {
      final state = applyDays(<int>[1, 3]);
      expect(
        state.displayFor(ord(2027, 1, 3)).kind,
        StreakDisplayKind.alive,
      );
      expect(
        state.displayFor(ord(2027, 1, 4)).kind,
        StreakDisplayKind.alive,
      );
      // 5 janv. : hier (4) manqué mais grâce du 2 trop récente.
      expect(
        state.displayFor(ord(2027, 1, 5)).kind,
        StreakDisplayKind.restarted,
      );
      expect(
        const StreakState().displayFor(ord(2027, 1, 5)).kind,
        StreakDisplayKind.none,
      );
    });
  });

  group('Pause du jour — tirage déterministe §4.1/§4.2', () {
    test('même jour, même objectif/moment → même pause de base', () {
      final a = chooseDailyPause(
        ordinal: ord(2027, 1, 10),
        goal: RitualGoal.stress,
        moment: RitualMoment.evening,
      );
      final b = chooseDailyPause(
        ordinal: ord(2027, 1, 10),
        goal: RitualGoal.stress,
        moment: RitualMoment.evening,
      );
      expect(a.experience, b.experience);
      expect(a.ambience, b.ambience);
    });

    test('catalogue filtré par objectif', () {
      for (final goal in RitualGoal.values) {
        for (var day = 1; day <= 28; day++) {
          final pick = chooseDailyPause(
            ordinal: ord(2027, 2, day),
            goal: goal,
            moment: RitualMoment.daytime,
          );
          expect(
            kRitualCatalogue[goal],
            contains(pick.experience),
            reason: '$goal jour $day hors catalogue',
          );
        }
      }
      expect(kRitualCatalogue[RitualGoal.pause], hasLength(12));
    });

    test('anti-répétition : 14 jours sans répéter dans la fenêtre', () {
      for (final goal in RitualGoal.values) {
        final history = <PauseHistoryEntry>[];
        final picks = <ExperienceId>[];
        for (var day = 1; day <= 14; day++) {
          final ordinal = ord(2027, 3, day);
          final pick = chooseDailyPause(
            ordinal: ordinal,
            goal: goal,
            moment: RitualMoment.morning,
            history: history,
          );
          final window = antiRepetitionWindow(goal);
          final recent = picks.length <= window
              ? picks
              : picks.sublist(picks.length - window);
          expect(
            recent,
            isNot(contains(pick.experience)),
            reason: '$goal répète ${pick.experience} le $day mars '
                '(fenêtre $window)',
          );
          picks.add(pick.experience);
          history.add(
            PauseHistoryEntry(
              ordinal: ordinal,
              experience: pick.experience,
              ambience: pick.ambience,
            ),
          );
        }
      }
      expect(antiRepetitionWindow(RitualGoal.pause), 7);
      expect(antiRepetitionWindow(RitualGoal.sleep), 4);
    });

    test('jamais la même ambiance deux jours de suite', () {
      for (final goal in RitualGoal.values) {
        for (final moment in RitualMoment.values) {
          final history = <PauseHistoryEntry>[];
          String? yesterday;
          for (var day = 1; day <= 21; day++) {
            final ordinal = ord(2027, 4, day);
            final pick = chooseDailyPause(
              ordinal: ordinal,
              goal: goal,
              moment: moment,
              history: history,
            );
            expect(
              pick.ambience,
              isNot(yesterday),
              reason: '$goal/$moment ambiance répétée le $day avril',
            );
            yesterday = pick.ambience;
            history.add(
              PauseHistoryEntry(
                ordinal: ordinal,
                experience: pick.experience,
                ambience: pick.ambience,
              ),
            );
          }
        }
      }
    });

    test('remplacement déterministe et différent de l\u2019exclue', () {
      final base = chooseDailyPause(
        ordinal: ord(2027, 5, 10),
        goal: RitualGoal.pause,
        moment: RitualMoment.daytime,
      );
      final replaced = chooseDailyPause(
        ordinal: ord(2027, 5, 10),
        goal: RitualGoal.pause,
        moment: RitualMoment.daytime,
        replacementIndex: 1,
        exclude: base.experience,
      );
      expect(replaced.experience, isNot(base.experience));
    });
  });

  group('Complétion §4.4', () {
    test('durée écoulée ou fin manuelle ≥ 60 %', () {
      const chosen = Duration(minutes: 3);
      expect(
        isPauseCompleted(elapsed: chosen, chosen: chosen),
        isTrue,
      );
      expect(
        isPauseCompleted(
          elapsed: const Duration(seconds: 108),
          chosen: chosen,
        ),
        isTrue,
        reason: 'exactement 60 % de 3 min',
      );
      expect(
        isPauseCompleted(
          elapsed: const Duration(seconds: 107),
          chosen: chosen,
        ),
        isFalse,
      );
      expect(
        isPauseCompleted(elapsed: Duration.zero, chosen: chosen),
        isFalse,
      );
    });
  });

  group('NovaSettings — rituel local persistant', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('onboarding : choix persistés, affiché une seule fois', () async {
      final settings = await NovaSettings.load();
      expect(settings.onboardingDone, isFalse);
      await settings.completeOnboarding(
        goal: RitualGoal.sleep,
        moment: RitualMoment.evening,
        durationMinutes: 5,
      );
      final reloaded = await NovaSettings.load();
      expect(reloaded.onboardingDone, isTrue);
      expect(reloaded.goal, RitualGoal.sleep);
      expect(reloaded.moment, RitualMoment.evening);
      expect(reloaded.durationMinutes, 5);
    });

    test('pause du jour identique toute la journée, persistée', () async {
      final settings = await NovaSettings.load();
      final ordinal = ord(2027, 6, 15);
      final first = settings.dailyPickFor(ordinal);
      final second = settings.dailyPickFor(ordinal);
      expect(second.experience, first.experience);
      // Laisse la persistance d'arrière-plan se terminer.
      await Future<void>.delayed(Duration.zero);
      final reloaded = await NovaSettings.load();
      expect(reloaded.dailyPick?.experience, first.experience);
      expect(reloaded.dailyPickFor(ordinal).experience, first.experience);
    });

    test(
        'remplacement : 1 gratuit/jour en Free, illimité en Premium, '
        'quota remis le lendemain', () async {
      final settings = await NovaSettings.load();
      final ordinal = ord(2027, 6, 15);
      final first = settings.dailyPickFor(ordinal);
      expect(
        await settings.replaceDailyPause(ordinal, isPremiumEntitled: false),
        isTrue,
      );
      expect(settings.dailyPick!.experience, isNot(first.experience));
      expect(
        await settings.replaceDailyPause(ordinal, isPremiumEntitled: false),
        isFalse,
        reason: 'quota gratuit épuisé',
      );
      expect(
        await settings.replaceDailyPause(ordinal, isPremiumEntitled: true),
        isTrue,
        reason: 'Premium illimité',
      );
      // Lendemain : nouveau tirage, quota gratuit de nouveau ouvert.
      final tomorrow = ordinal + 1;
      settings.dailyPickFor(tomorrow);
      expect(settings.replacementsUsed, 0);
      expect(
        await settings.replaceDailyPause(tomorrow, isPremiumEntitled: false),
        isTrue,
      );
    });

    test(
        'complétion persistée : fait aujourd\u2019hui, série, '
        'refaire sans double comptage', () async {
      final settings = await NovaSettings.load();
      final ordinal = ord(2027, 6, 15);
      await settings.completeDailyPause(ordinal - 1);
      await settings.completeDailyPause(ordinal);
      expect(settings.isPauseDone(ordinal), isTrue);
      expect(settings.streak.length, 2);
      await settings.completeDailyPause(ordinal);
      expect(settings.streak.length, 2, reason: 'pas de double comptage');
      final reloaded = await NovaSettings.load();
      expect(reloaded.isPauseDone(ordinal), isTrue);
      expect(reloaded.streak.length, 2);
      expect(reloaded.streak.best, 2);
    });

    test('clearAll réinitialise le rituel', () async {
      final settings = await NovaSettings.load();
      await settings.completeOnboarding(goal: RitualGoal.focus);
      await settings.completeDailyPause(ord(2027, 6, 15));
      await settings.clearAll();
      expect(settings.onboardingDone, isFalse);
      expect(settings.streak.length, 0);
      expect(settings.dailyPick, isNull);
      final reloaded = await NovaSettings.load();
      expect(reloaded.onboardingDone, isFalse);
      expect(reloaded.streak.length, 0);
    });
  });

  group('l10n — parité des nouvelles clés blocs 1-3', () {
    const keys = <String>[
      'pause.title',
      'pause.subtitle',
      'pause.doneToday',
      'pause.doAgain',
      'pause.other',
      'pause.otherUsed',
      'pause.otherNote',
      'pause.ambienceSuggested',
      'pause.ambiencePremium',
      'pause.streak',
      'pause.streakDays',
      'pause.streakDay',
      'pause.streakGrace',
      'pause.streakRestart',
      'pause.streakBest',
      'pause.streakStart',
      'pause.finish',
      'pause.completedTitle',
      'pause.completedBody',
      'pause.continueFree',
      'pause.backHome',
      'pause.guidedHint',
      'pause.partialNote',
      'pause.remaining',
      'goal.sleep',
      'goal.sleep.desc',
      'goal.stress',
      'goal.stress.desc',
      'goal.focus',
      'goal.focus.desc',
      'goal.pause',
      'goal.pause.desc',
      'moment.morning',
      'moment.daytime',
      'moment.evening',
      'onboarding.welcomeTitle',
      'onboarding.welcomeBody',
      'onboarding.goalTitle',
      'onboarding.momentTitle',
      'onboarding.durationTitle',
      'onboarding.skip',
      'onboarding.next',
      'onboarding.back',
      'onboarding.readyTitle',
      'onboarding.readyBody',
      'onboarding.startFirst',
      'onboarding.later',
      'onboarding.localNote',
      'settings.ritualTitle',
      'settings.ritualBody',
      'settings.ritualLocalNote',
    ];

    test('51 clés traduites en EN, FR et AR', () {
      expect(keys, hasLength(51));
      for (final code in <String>['en', 'fr', 'ar']) {
        final s = S(code);
        for (final key in keys) {
          final value = s.t(key);
          expect(value.trim(), isNotEmpty, reason: '$key vide en $code');
          expect(value, isNot(key), reason: '$key non traduite en $code');
        }
      }
    });

    test('FR et AR réellement traduits (différents de EN)', () {
      const en = S('en');
      for (final code in <String>['fr', 'ar']) {
        final s = S(code);
        for (final key in keys) {
          expect(
            s.t(key),
            isNot(en.t(key)),
            reason: '$key identique à EN en $code',
          );
        }
      }
    });
  });
}
