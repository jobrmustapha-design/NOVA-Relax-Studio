/// Tests smoke V4 — indépendants des modules en cours d'intégration.
///
/// Trois vérifications, sans dépendre de l'UI ni des services V4 :
/// 1. les 12 expériences sont toujours présentes (enum + catalogue) ;
/// 2. les clés l10n `paywall.*` et `program.*` existent et sont
///    réellement traduites en en/fr/ar (le fallback de `S.t` vers
///    l'anglais ne doit pas masquer une traduction manquante) ;
/// 3. si `lib/business/products.dart` existe, ses IDs produits sont
///    cohérents (uniques, format store, les 3 formules présentes).
///    Le fichier est lu comme du texte : aucun import, donc ce test
///    compile et passe (en skip) avant son arrivée, puis s'active
///    tout seul après intégration.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';
import 'package:nova_relax_studio/core/l10n.dart';

const List<String> _languages = <String>['en', 'fr', 'ar'];

/// Clés V4 attendues. Si une clé est renommée pendant l'intégration,
/// mettre cette liste à jour dans le même commit que le renommage.
const List<String> _paywallKeys = <String>[
  'paywall.title',
  'paywall.subtitle',
  'paywall.free',
  'paywall.premium',
  'paywall.monthly',
  'paywall.annual',
  'paywall.lifetime',
  'paywall.restore',
  'paywall.indicative',
  'paywall.privacy',
  'paywall.terms',
  'paywall.current',
  'paywall.bestValue',
  'paywall.perMonth',
  'paywall.perYear',
  'paywall.once',
  'paywall.feature.noAds',
  'paywall.feature.themes',
  'paywall.feature.ambiences',
  'paywall.feature.programs',
  'paywall.feature.customization',
];

const List<String> _programKeys = <String>[
  'program.sleep.title',
  'program.sleep.desc',
  'program.sleep.description',
  'program.breath.title',
  'program.breath.desc',
  'program.breath.description',
  'program.focus.title',
  'program.focus.desc',
  'program.focus.description',
  'program.start',
  'program.step',
  'program.locked',
];

/// Valeurs légitimement identiques à l'anglais (nom de marque / mot
/// identique en français). Tout le reste doit différer de l'EN, sinon
/// c'est le fallback de `S.t` qui parle, pas une traduction.
const Map<String, Set<String>> _sameAsEnglishOk = <String, Set<String>>{
  'fr': <String>{'paywall.title', 'paywall.premium'},
  'ar': <String>{'paywall.title'},
};

void main() {
  group('V4 smoke — les 12 expériences', () {
    test('enum et catalogue contiennent exactement 12 expériences', () {
      expect(ExperienceId.values, hasLength(12));
      expect(kExperiences, hasLength(12));
      expect(
        kExperiences.map((e) => e.id).toSet(),
        ExperienceId.values.toSet(),
        reason: 'Le catalogue doit couvrir tout l\'enum, sans doublon',
      );
    });

    test('chaque expérience a nom et tagline dans les 3 langues', () {
      for (final code in _languages) {
        final strings = S(code);
        for (final id in ExperienceId.values) {
          expect(strings.expName(id).trim(), isNotEmpty,
              reason: 'expName($id) vide en "$code"');
          final tagline = strings.expTagline(id);
          expect(tagline.trim(), isNotEmpty,
              reason: 'expTagline($id) vide en "$code"');
          expect(tagline, isNot('exp.${id.name}.tagline'),
              reason: 'expTagline($id) non traduit en "$code"');
        }
      }
    });
  });

  group('V4 smoke — clés l10n paywall/program', () {
    for (final code in _languages) {
      test('toutes les clés paywall/program existent en "$code"', () {
        final strings = S(code);
        for (final key in <String>[..._paywallKeys, ..._programKeys]) {
          final value = strings.t(key);
          expect(value.trim(), isNotEmpty,
              reason: 'Clé "$key" vide en "$code"');
          expect(value, isNot(key),
              reason: 'Clé "$key" absente en "$code" '
                  '(fallback sur la clé elle-même)');
        }
      });
    }

    test('fr et ar sont de vraies traductions, pas le fallback EN', () {
      const english = S('en');
      for (final code in const <String>['fr', 'ar']) {
        final strings = S(code);
        final allowed = _sameAsEnglishOk[code] ?? const <String>{};
        for (final key in <String>[..._paywallKeys, ..._programKeys]) {
          if (allowed.contains(key)) continue;
          expect(strings.t(key), isNot(english.t(key)),
              reason: 'Clé "$key" identique à l\'anglais en "$code" : '
                  'traduction manquante ou fallback silencieux');
        }
      }
    });

    test('les 3 programmes guidés ont des titres distincts par langue', () {
      for (final code in _languages) {
        final strings = S(code);
        final titles = <String>{
          strings.t('program.sleep.title'),
          strings.t('program.breath.title'),
          strings.t('program.focus.title'),
        };
        expect(titles, hasLength(3),
            reason: 'Titres de programmes en double en "$code": $titles');
      }
    });
  });

  group('V4 smoke — IDs produits (lib/business/products.dart)', () {
    final file = File('lib/business/products.dart');

    test('IDs uniques, format store, 3 formules présentes', () {
      if (!file.existsSync()) {
        markTestSkipped(
          'lib/business/products.dart absent : test inactif, '
          'il s\'activera automatiquement après intégration.',
        );
        return;
      }

      final source = file.readAsStringSync();
      // Littéraux qui ressemblent à des IDs produits store :
      // minuscules/chiffres séparés par . ou _, contenant un marqueur
      // de formule. Ex. nova.premium.monthly, premium_annual...
      final literal = RegExp(r"""['"]([a-z0-9]+(?:[._][a-z0-9]+)+)['"]""");
      final marker = RegExp(r'month|annual|year|lifetime|premium|pro\b');
      final ids = <String>[
        for (final match in literal.allMatches(source))
          if (marker.hasMatch(match.group(1)!)) match.group(1)!,
      ];

      expect(ids, isNotEmpty,
          reason: 'Aucun ID produit littéral trouvé dans '
              'lib/business/products.dart : les IDs doivent y être '
              'déclarés en clair (constantes), pas construits '
              'dynamiquement, pour rester vérifiables et alignés '
              'avec Google Play / App Store Connect.');

      expect(ids.toSet(), hasLength(ids.length),
          reason: 'IDs produits en double : $ids');

      for (final id in ids) {
        expect(id, matches(RegExp(r'^[a-z0-9]+(?:[._][a-z0-9]+)+$')),
            reason: 'ID produit "$id" : minuscules, chiffres, . et _ '
                'uniquement (contrainte Google Play)');
        expect(id.length, lessThanOrEqualTo(64),
            reason: 'ID produit "$id" trop long pour les stores');
      }

      // Les 3 formules du paywall doivent chacune être achetable.
      // Deux modèles Play acceptés : 3 produits distincts, ou 1 produit
      // d'abonnement avec base plans 'monthly'/'annual' + 1 produit
      // lifetime (modèle retenu : nova_premium + nova_premium_lifetime).
      final basePlans = <String>{
        for (final match in RegExp(r"""['"](monthly|annual|yearly)['"]""")
            .allMatches(source))
          match.group(1)!,
      };
      bool hasPlan(List<String> words) =>
          ids.any((id) => words.any(id.contains)) ||
          words.any(basePlans.contains);
      expect(hasPlan(const <String>['month', 'monthly']), isTrue,
          reason: 'Aucune formule mensuelle (produit ou base plan) '
              'dans ids=$ids basePlans=$basePlans');
      expect(hasPlan(const <String>['annual', 'year', 'yearly']), isTrue,
          reason: 'Aucune formule annuelle (produit ou base plan) '
              'dans ids=$ids basePlans=$basePlans');
      expect(ids.any((id) => id.contains('lifetime')), isTrue,
          reason: 'Aucun produit à vie (lifetime) dans $ids');
      if (basePlans.isNotEmpty) {
        expect(
          ids.any((id) =>
              !id.contains('lifetime') &&
              !id.contains('month') &&
              !id.contains('annual')),
          isTrue,
          reason: 'Base plans $basePlans sans produit d\'abonnement '
              'parent dans $ids',
        );
      }
    });
  });
}
