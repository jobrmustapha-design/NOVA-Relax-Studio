import 'package:flutter_test/flutter_test.dart';
import 'package:nova_relax_studio/core/experience.dart';

void main() {
  const validCategories = <String>{'flow', 'create', 'play', 'breathe'};

  group('kExperiences', () {
    test('contient exactement 12 expériences', () {
      expect(kExperiences, hasLength(12));
      expect(ExperienceId.values, hasLength(12));
    });

    test('les 12 ids sont uniques et couvrent tout l\'enum', () {
      final ids = kExperiences.map((e) => e.id).toList(growable: false);
      expect(ids.toSet(), hasLength(12), reason: 'Ids en double: $ids');
      expect(ids.toSet(), ExperienceId.values.toSet());
    });

    test('l\'ordre suit celui de l\'enum (contrat)', () {
      expect(
        kExperiences.map((e) => e.id).toList(growable: false),
        ExperienceId.values,
      );
    });

    test('chaque catégorie est valide', () {
      for (final info in kExperiences) {
        expect(validCategories, contains(info.category),
            reason: '${info.id} a une catégorie invalide: '
                '"${info.category}"');
      }
    });

    test('les 4 catégories sont représentées', () {
      final used = kExperiences.map((e) => e.category).toSet();
      expect(used, validCategories);
    });

    test('chaque expérience a une couleur et une icône distinctes', () {
      final colors = kExperiences.map((e) => e.color).toSet();
      final icons = kExperiences.map((e) => e.icon).toSet();
      expect(colors, hasLength(12), reason: 'Couleurs en double');
      expect(icons, hasLength(12), reason: 'Icônes en double');
    });
  });

  group('experienceById', () {
    test('retourne l\'info correspondant à chaque id', () {
      for (final id in ExperienceId.values) {
        final info = experienceById(id);
        expect(info.id, id);
        expect(kExperiences, contains(info));
      }
    });
  });
}
