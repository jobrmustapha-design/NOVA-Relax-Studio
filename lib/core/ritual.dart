import 'experience.dart';

/// Logique pure du rituel quotidien (Phase 0, blocs 1-2) : pause du
/// jour déterministe et série douce, selon le plan Phase 0 v2 §4.
///
/// Tout est local et hors ligne : objectif, moment et durée sont des
/// préférences de l'appareil, jamais transmises (§6.3). Aucune classe
/// de ce fichier ne fait d'E/S ; la persistance vit dans
/// `NovaSettings`, l'affichage dans `features/daily_pause.dart`.

/// Objectif choisi à l'onboarding, filtrant le catalogue étiqueté.
enum RitualGoal {
  /// Sommeil : expériences lentes et sombres.
  sleep,

  /// Stress : expériences tactiles douces.
  stress,

  /// Focus : expériences structurées.
  focus,

  /// Pause simple : tout le catalogue.
  pause,
}

/// Moment préféré de la pause, orientant l'ambiance suggérée.
enum RitualMoment { morning, daytime, evening }

/// Catalogue étiqueté par objectif (§4.2). L'ordre est stable : il
/// fait partie du tirage déterministe, ne pas le réordonner sans
/// assumer que les pauses déjà tirées changent.
const Map<RitualGoal, List<ExperienceId>> kRitualCatalogue =
    <RitualGoal, List<ExperienceId>>{
  RitualGoal.sleep: <ExperienceId>[
    ExperienceId.breathingGlow,
    ExperienceId.starDrift,
    ExperienceId.liquidFlow,
    ExperienceId.slowSpin,
    ExperienceId.orbit,
  ],
  RitualGoal.stress: <ExperienceId>[
    ExperienceId.rippleTouch,
    ExperienceId.softBubbles,
    ExperienceId.zenGarden,
    ExperienceId.lightCanvas,
    ExperienceId.liquidFlow,
  ],
  RitualGoal.focus: <ExperienceId>[
    ExperienceId.quietPatterns,
    ExperienceId.colorMatch,
    ExperienceId.pebbleStack,
    ExperienceId.zenGarden,
    ExperienceId.orbit,
  ],
  RitualGoal.pause: ExperienceId.values,
};

/// Ambiances suggérées par moment, par ordre de préférence. Les noms
/// sont ceux de `PremiumAmbience` (sons Premium, §4.3) ; en gratuit,
/// l'ambiance est seulement suggérée, les sons doux de l'expérience
/// restent ceux de base.
const Map<RitualMoment, List<String>> kAmbiencePoolByMoment =
    <RitualMoment, List<String>>{
  RitualMoment.morning: <String>['forest', 'waves', 'rain', 'night'],
  RitualMoment.daytime: <String>['waves', 'forest', 'rain', 'night'],
  RitualMoment.evening: <String>['night', 'rain', 'waves', 'forest'],
};

/// Numéro de jour civil (ordinal) d'une date locale : jours écoulés
/// depuis l'époque, calculés sur année-mois-jour uniquement. Un jour
/// de 23 h ou 25 h (DST) reste exactement un jour (§4.4) : on ne
/// soustrait jamais des instants.
int civilOrdinal(DateTime local) =>
    DateTime.utc(local.year, local.month, local.day)
        .difference(DateTime.utc(1970))
        .inDays;

/// Ordinal civil du jour local courant.
int todayOrdinal([DateTime? now]) => civilOrdinal(now ?? DateTime.now());

/// Hash FNV-1a 32 bits, stable entre exécutions, plateformes et
/// versions du SDK (contrairement à `String.hashCode`) : la graine
/// du jour doit donner la même pause toute la journée, et la même
/// pause de base à deux utilisateurs au même objectif/moment (§4.1).
int ritualSeed(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

/// Une pause tirée (ou remplacée) un jour donné, pour l'anti-répétition.
class PauseHistoryEntry {
  const PauseHistoryEntry({
    required this.ordinal,
    required this.experience,
    required this.ambience,
  });

  final int ordinal;
  final ExperienceId experience;

  /// Nom d'ambiance suggérée ce jour-là (jamais la même deux jours
  /// de suite).
  final String ambience;

  String encode() => '$ordinal:${experience.name}:$ambience';

  static PauseHistoryEntry? decode(String raw) {
    final parts = raw.split(':');
    if (parts.length != 3) return null;
    final ordinal = int.tryParse(parts[0]);
    if (ordinal == null) return null;
    for (final id in ExperienceId.values) {
      if (id.name == parts[1]) {
        return PauseHistoryEntry(
          ordinal: ordinal,
          experience: id,
          ambience: parts[2],
        );
      }
    }
    return null;
  }
}

/// La pause du jour : expérience + ambiance suggérée, pour un jour
/// civil donné. Identique toute la journée une fois tirée.
class DailyPausePick {
  const DailyPausePick({
    required this.ordinal,
    required this.experience,
    required this.ambience,
  });

  final int ordinal;
  final ExperienceId experience;
  final String ambience;
}

/// Fenêtre d'anti-répétition : 7 jours, ramenée à 4 si le catalogue
/// filtré par l'objectif est petit (§4.1).
int antiRepetitionWindow(RitualGoal goal) =>
    kRitualCatalogue[goal]!.length <= 6 ? 4 : 7;

/// Tire la pause du jour [ordinal] de façon déterministe :
/// graine `hash(date locale + objectif + moment [+ remplacement])`,
/// catalogue filtré par l'objectif, anti-répétition sur la fenêtre,
/// jamais la même ambiance que la veille.
///
/// [history] contient les pauses des jours précédents (et, lors d'un
/// remplacement, celle du jour même à exclure via [exclude]).
/// [replacementIndex] vaut 0 pour le tirage initial, puis 1, 2… pour
/// chaque « Autre pause » : chaque remplacement est lui aussi
/// déterministe et différent de l'expérience exclue.
DailyPausePick chooseDailyPause({
  required int ordinal,
  required RitualGoal goal,
  required RitualMoment moment,
  List<PauseHistoryEntry> history = const <PauseHistoryEntry>[],
  int replacementIndex = 0,
  ExperienceId? exclude,

  /// Restriction d'accès (modèle 5 gratuites / 7 Premium du
  /// 15/12/2026) : en Free, le tirage ne propose que des expériences
  /// accessibles — jamais un mur Premium dans la pause du jour.
  /// `null` = tout le catalogue de l'objectif (Premium/déblocage).
  Set<ExperienceId>? allowedExperiences,
}) {
  var catalogue = kRitualCatalogue[goal]!;
  if (allowedExperiences != null) {
    final restricted = catalogue.where(allowedExperiences.contains).toList();
    // Chaque objectif garde au moins une expérience gratuite ; si un
    // catalogue futur n'en avait aucune, on retombe sur les
    // expériences accessibles plutôt que sur un mur.
    catalogue =
        restricted.isNotEmpty ? restricted : allowedExperiences.toList();
  }
  final seed = ritualSeed(
    '$ordinal|${goal.name}|${moment.name}|$replacementIndex',
  );

  // Anti-répétition : exclure les expériences des `window` derniers
  // jours. Si l'historique (remplacements compris) vide le catalogue,
  // on resserre la fenêtre progressivement plutôt que d'échouer.
  var candidates = const <ExperienceId>[];
  for (var window = antiRepetitionWindow(goal); window >= 0; window--) {
    final recent = <ExperienceId>{
      for (final entry in history)
        if (entry.ordinal >= ordinal - window && entry.ordinal < ordinal)
          entry.experience,
    };
    candidates =
        catalogue.where((id) => !recent.contains(id) && id != exclude).toList();
    if (candidates.isNotEmpty) break;
  }
  if (candidates.isEmpty) {
    candidates = catalogue.where((id) => id != exclude).toList();
  }
  if (candidates.isEmpty) candidates = catalogue;

  final experience = candidates[seed % candidates.length];

  // Ambiance : pool du moment, décalé pour l'objectif sommeil, jamais
  // identique à celle de la veille.
  final pool = kAmbiencePoolByMoment[moment]!;
  var ambienceIndex = (seed >> 8) % pool.length;
  if (goal == RitualGoal.sleep) {
    ambienceIndex = pool.indexOf('night');
    if ((seed >> 8) % 2 == 1) ambienceIndex = pool.indexOf('rain');
  }
  var ambience = pool[ambienceIndex];
  for (final entry in history) {
    if (entry.ordinal == ordinal - 1 && entry.ambience == ambience) {
      ambience = pool[(ambienceIndex + 1) % pool.length];
    }
  }

  return DailyPausePick(
    ordinal: ordinal,
    experience: experience,
    ambience: ambience,
  );
}

/// Une pause est « faite » si la durée choisie s'est écoulée en
/// session active, ou si la fin manuelle intervient après au moins
/// 60 % de la durée (§4.4). En dessous, les minutes comptent dans
/// les statistiques, pas dans le rituel.
bool isPauseCompleted({
  required Duration elapsed,
  required Duration chosen,
}) {
  if (chosen <= Duration.zero) return false;
  return elapsed.inMilliseconds * 5 >= chosen.inMilliseconds * 3;
}

/// État persisté de la série douce (§4.4) : dates civiles complétées
/// du segment courant, dates de grâce consommées dans le segment,
/// meilleure série historique. Immuable ; [applyCompletion] est la
/// règle unique, recalculée à chaque complétion.
class StreakState {
  const StreakState({
    this.segmentDates = const <int>{},
    this.graceDates = const <int>{},
    this.best = 0,
  });

  /// Ordinaux civils complétés dans le segment courant.
  final Set<int> segmentDates;

  /// Ordinaux civils couverts par une grâce dans le segment courant.
  final Set<int> graceDates;

  /// Meilleure série historique (jours complétés), jamais effacée
  /// par une rupture.
  final int best;

  /// Longueur affichée : jours complétés du segment (le jour de
  /// grâce ne compte pas).
  int get length => segmentDates.length;

  int? get lastCompletion => segmentDates.isEmpty
      ? null
      : segmentDates.reduce((a, b) => a > b ? a : b);

  /// Une grâce est disponible pour couvrir le jour manqué [missed]
  /// si aucune grâce du segment n'a été consommée à une date
  /// postérieure à `missed - 7` : les grâces sont espacées d'au
  /// moins 7 jours calendaires (§4.4 règle 3).
  bool graceAvailableFor(int missed) =>
      !graceDates.any((grace) => grace > missed - 7);

  /// Applique la complétion du jour civil [day] selon la règle
  /// unique §4.4. Renvoie le nouvel état (inchangé si cas 1).
  StreakState applyCompletion(int day) {
    final last = lastCompletion;
    if (last == null) {
      return StreakState(
        segmentDates: <int>{day},
        graceDates: const <int>{},
        best: best < 1 ? 1 : best,
      );
    }
    // Cas 1 : déjà complété, ou antérieur à la dernière complétion
    // (voyage, date reculée) : aucun changement, pas de +1.
    if (day <= last) return this;

    final gap = day - last;
    if (gap == 1) {
      // Cas 2 : aucun jour manqué, le segment continue.
      final segment = <int>{...segmentDates, day};
      return StreakState(
        segmentDates: segment,
        graceDates: graceDates,
        best: best < segment.length ? segment.length : best,
      );
    }
    if (gap == 2 && graceAvailableFor(day - 1)) {
      // Cas 3 : exactement un jour manqué, couvert par une grâce.
      final segment = <int>{...segmentDates, day};
      return StreakState(
        segmentDates: segment,
        graceDates: <int>{...graceDates, day - 1},
        best: best < segment.length ? segment.length : best,
      );
    }
    // Cas 4 : nouveau segment, grâces réinitialisées, historique et
    // meilleure série conservés. Aucun message de perte.
    return StreakState(
      segmentDates: <int>{day},
      graceDates: const <int>{},
      best: best < 1 ? 1 : best,
    );
  }

  /// Affichage à l'ouverture, calculé sans rien écrire (§4.4).
  StreakDisplay displayFor(int today) {
    final last = lastCompletion;
    if (last == null) {
      return StreakDisplay(
        kind: StreakDisplayKind.none,
        length: 0,
        best: best,
      );
    }
    if (last >= today - 1) {
      return StreakDisplay(
        kind: StreakDisplayKind.alive,
        length: length,
        best: best,
      );
    }
    if (last == today - 2 && graceAvailableFor(today - 1)) {
      return StreakDisplay(
        kind: StreakDisplayKind.graceInProgress,
        length: length,
        best: best,
      );
    }
    return StreakDisplay(
      kind: StreakDisplayKind.restarted,
      length: length,
      best: best,
    );
  }
}

/// État d'affichage de la série à l'ouverture, jamais culpabilisant.
enum StreakDisplayKind {
  /// Aucune pause complétée pour l'instant.
  none,

  /// Segment vivant : dernière complétion hier ou aujourd'hui.
  alive,

  /// Hier manqué, grâce disponible : affichage calme, la série
  /// continue si la pause du jour est faite.
  graceInProgress,

  /// La prochaine pause commencera une nouvelle série ; l'historique
  /// (meilleure série) reste visible.
  restarted,
}

class StreakDisplay {
  const StreakDisplay({
    required this.kind,
    required this.length,
    required this.best,
  });

  final StreakDisplayKind kind;

  /// Jours complétés du segment courant.
  final int length;

  /// Meilleure série historique.
  final int best;
}
