import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';

/// Clés obligatoires du contrat (docs/CONTRACT.md, section l10n).
const List<String> kMandatoryKeys = <String>[
  'appTagline',
  'homeTitle',
  'homeSubtitle',
  'explore',
  'exploreSub',
  'all',
  'favorites',
  'searchHint',
  'noResults',
  'settings',
  'appearance',
  'darkMode',
  'lightMode',
  'language',
  'sound',
  'soundSub',
  'haptics',
  'hapticsSub',
  'reducedMotion',
  'reducedMotionSub',
  'offline',
  'offlineSub',
  'sessions',
  'minutes',
  'moments',
  'beginAgain',
  'pause',
  'resume',
  'reset',
  'suggestionTitle',
  'suggestionSub',
  'startSession',
  'oneMinute',
  'threeMinutes',
  'fiveMinutes',
  'categoryFlow',
  'categoryCreate',
  'categoryPlay',
  'categoryBreathe',
  'favorite',
  'unfavorite',
  'back',
  'done',
  'gentleReminder',
  'reminderSub',
  'reminderOff',
  'about',
  'version',
  'privacyNote',
  'chooseFeeling',
  'todaySuggestion',
  'continueSession',
  'lastSession',
  'clearData',
  'clearDataConfirm',
  'cancel',
  'confirm',
  'inhale',
  'exhale',
  'hold',
  'tapToBegin',
  'wellDone',
  'pairsFound',
  'stonesPlaced',
  'bubblesPopped',
  'starsReleased',
  'ripplesMade',
  'patternComplete',
  'newPattern',
  'shuffle',
  'clearCanvas',
  'undo',
  'colorPalette',
  'brushSize',
  'speed',
  'gravity',
  'trail',
  'stones',
  'addStone',
  'removeStone',
  'gardenHint',
  'orbitHint',
  'spinHint',
  'flowHint',
  'canvasHint',
  'bubblesHint',
  'starsHint',
  'rippleHint',
  'matchHint',
  'patternHint',
  'stackHint',
  'breathHint',
];

const List<String> kLanguages = <String>['en', 'fr', 'ar'];

void main() {
  group('S — clés obligatoires', () {
    for (final code in kLanguages) {
      test('toutes les clés sont traduites en "$code"', () {
        final s = S(code);
        expect(s.code, code);
        for (final key in kMandatoryKeys) {
          final value = s.t(key);
          expect(value.trim(), isNotEmpty,
              reason: 'Clé "$key" vide en "$code"');
          // 'minutes'/'moments' are spelled identically in English and French.
          if (key != 'minutes' && key != 'moments') {
            expect(value, isNot(key),
                reason: 'Clé "$key" non traduite en "$code" '
                    '(fallback sur la clé elle-même)');
          }
        }
      });
    }

    test('les clés obligatoires sont uniques dans la liste du contrat', () {
      expect(kMandatoryKeys.toSet(), hasLength(kMandatoryKeys.length));
    });

    test('une clé inconnue retombe sur la clé elle-même', () {
      for (final code in kLanguages) {
        expect(S(code).t('__nova_unknown_key__'), '__nova_unknown_key__');
      }
    });
  });

  group('S — expériences', () {
    test(
        '12 expériences, nom/tagline/description/prompt non vides '
        'dans les 3 langues', () {
      expect(ExperienceId.values, hasLength(12));
      for (final code in kLanguages) {
        final s = S(code);
        for (final id in ExperienceId.values) {
          expect(s.expName(id).trim(), isNotEmpty,
              reason: 'expName($id) vide en "$code"');
          expect(s.expTagline(id).trim(), isNotEmpty,
              reason: 'expTagline($id) vide en "$code"');
          expect(s.expDesc(id).trim(), isNotEmpty,
              reason: 'expDesc($id) vide en "$code"');
          expect(s.expPrompt(id).trim(), isNotEmpty,
              reason: 'expPrompt($id) vide en "$code"');
        }
      }
    });

    test('les 12 noms sont distincts dans chaque langue', () {
      for (final code in kLanguages) {
        final s = S(code);
        final names =
            ExperienceId.values.map(s.expName).toList(growable: false);
        expect(names.toSet(), hasLength(12),
            reason: 'Noms d\'expériences en double en "$code": $names');
      }
    });

    test(
        'les noms propres EN sont conservés tels quels en fr et ar '
        '(contrat)', () {
      const en = S('en');
      const fr = S('fr');
      const ar = S('ar');
      for (final id in ExperienceId.values) {
        expect(fr.expName(id), en.expName(id),
            reason: 'expName($id) devrait rester le nom propre EN en fr');
        expect(ar.expName(id), en.expName(id),
            reason: 'expName($id) devrait rester le nom propre EN en ar');
      }
    });

    test(
        'tagline/description/prompt sont réellement traduits '
        '(différents de l\'anglais)', () {
      const en = S('en');
      for (final code in <String>['fr', 'ar']) {
        final s = S(code);
        for (final id in ExperienceId.values) {
          expect(s.expTagline(id), isNot(en.expTagline(id)),
              reason: 'expTagline($id) identique à EN en "$code"');
          expect(s.expDesc(id), isNot(en.expDesc(id)),
              reason: 'expDesc($id) identique à EN en "$code"');
          expect(s.expPrompt(id), isNot(en.expPrompt(id)),
              reason: 'expPrompt($id) identique à EN en "$code"');
        }
      }
    });
  });

  group('S — direction du texte', () {
    test('isRtl vrai uniquement pour l\'arabe', () {
      expect(const S('ar').isRtl, isTrue);
      expect(const S('en').isRtl, isFalse);
      expect(const S('fr').isRtl, isFalse);
    });
  });
}
