import 'package:flutter/material.dart';

import '../core/experience.dart';

/// Modèle d'accès NOVA Relax Studio — décision Mustapha du 15/12/2026
/// (22:47), qui remplace l'ancienne règle « 12 expériences gratuites » :
///
/// * **Free** : 5 expériences (Breathing Glow, Soft Bubbles, Color Match,
///   Liquid Flow, Ripple Touch), pause du jour, série douce et onboarding
///   gratuits, bannière publicitaire sur l'accueil uniquement.
/// * **Premium** (abonnement ou lifetime, entitlement existant) : les
///   7 autres expériences + thèmes + ambiances + programmes + zéro pub.
/// * **Déblocage unique** (préparé, non vendu) : niveau d'entitlement
///   « 12 expériences + zéro pub », sans produit Play réel ni prix
///   approuvé — configurable, en attente de décision (voir
///   `entitlement.dart`, [NovaAccessTier.experiencesUnlock]).
/// * **Aperçu rewarded** : une séance d'UNE expérience Premium contre une
///   pub récompensée regardée jusqu'au bout, maximum 1 par jour,
///   expiration à la fin de la séance ou après 2 h. Remplace l'ancien
///   rewarded « Premium 24 h » partout.
///
/// Rien ici ne parle à un store ni à un réseau : l'intégrateur dit à
/// cette couche le niveau validé et l'aperçu gagné, elle répond qui
/// peut ouvrir quoi. Les règles sont pures et testées.

/// Niveau d'accès durable de l'utilisateur (hors aperçu rewarded,
/// qui est temporaire et propre à une expérience).
enum NovaAccessTier {
  /// Gratuit : 5 expériences, pause du jour, série, onboarding, pubs.
  free,

  /// Déblocage unique préparé (non vendu) : 12 expériences, zéro pub.
  /// Thèmes, ambiances et programmes restent Premium.
  experiencesUnlock,

  /// Premium (abonnement ou lifetime) : tout, zéro pub.
  premium,
}

/// Durée maximale d'un aperçu rewarded : fin de séance ou 2 h,
/// au premier des deux.
const Duration kPreviewDuration = Duration(hours: 2);

/// Quota d'aperçu rewarded : 1 séance par jour civil.
const int kPreviewDailyQuota = 1;

/// Les 5 expériences gratuites, pour toujours.
const List<ExperienceId> kFreeExperiences = <ExperienceId>[
  ExperienceId.breathingGlow,
  ExperienceId.softBubbles,
  ExperienceId.colorMatch,
  ExperienceId.liquidFlow,
  ExperienceId.rippleTouch,
];

/// Les 7 expériences Premium (visibles avec cadenas en Free).
const List<ExperienceId> kPremiumExperiences = <ExperienceId>[
  ExperienceId.zenGarden,
  ExperienceId.lightCanvas,
  ExperienceId.orbit,
  ExperienceId.pebbleStack,
  ExperienceId.starDrift,
  ExperienceId.slowSpin,
  ExperienceId.quietPatterns,
];

bool isExperienceFree(ExperienceId id) => kFreeExperiences.contains(id);

bool isExperiencePremium(ExperienceId id) => kPremiumExperiences.contains(id);

/// Expériences accessibles sans aperçu pour [tier] : 5 en Free,
/// les 12 dès le déblocage unique ou Premium. Sert notamment au
/// tirage de la pause du jour, qui ne doit jamais proposer un mur.
Set<ExperienceId> accessibleExperiences(NovaAccessTier tier) =>
    tier == NovaAccessTier.free
        ? kFreeExperiences.toSet()
        : ExperienceId.values.toSet();

/// Vrai si [id] peut être ouverte maintenant : gratuite, ou niveau
/// suffisant, ou aperçu rewarded actif pour exactement cette
/// expérience.
bool isExperienceAccessible(
  ExperienceId id, {
  required NovaAccessTier tier,
  ExperiencePreview? preview,
  DateTime? now,
}) {
  if (isExperienceFree(id)) return true;
  if (tier != NovaAccessTier.free) return true;
  return preview != null &&
      preview.experience == id &&
      preview.isActiveAt(now ?? DateTime.now());
}

/// Zéro publicité dès le déblocage unique ou Premium. L'aperçu
/// rewarded ne supprime pas la bannière d'accueil (il est lui-même
/// financé par une pub, hors session).
bool isAdsFree(NovaAccessTier tier) => tier != NovaAccessTier.free;

/// Thèmes, ambiances et programmes : Premium uniquement (le
/// déblocage unique et l'aperçu ne les ouvrent pas).
bool hasPremiumFeatures(NovaAccessTier tier) => tier == NovaAccessTier.premium;

/// Les avantages Premium réels, un par fonction livrée.
enum PremiumFeatureId {
  /// Les 7 expériences Premium.
  premiumExperiences,

  /// Quatre thèmes supplémentaires.
  premiumThemes,

  /// Ambiances sonores Premium.
  premiumAmbiences,

  /// Trois programmes guidés.
  guidedPrograms,

  /// Zéro publicité.
  noAds,
}

class PremiumFeature {
  const PremiumFeature({
    required this.id,
    required this.icon,
    required this.titleKey,
    required this.descKey,
  });

  final PremiumFeatureId id;
  final IconData icon;
  final String titleKey;
  final String descKey;
}

/// Catalogue Premium, dans l'ordre d'affichage.
const List<PremiumFeature> kPremiumFeatures = <PremiumFeature>[
  PremiumFeature(
    id: PremiumFeatureId.premiumExperiences,
    icon: Icons.lock_open_rounded,
    titleKey: 'premium.feature.experiences.title',
    descKey: 'premium.feature.experiences.desc',
  ),
  PremiumFeature(
    id: PremiumFeatureId.premiumThemes,
    icon: Icons.palette_rounded,
    titleKey: 'premium.feature.themes.title',
    descKey: 'premium.feature.themes.desc',
  ),
  PremiumFeature(
    id: PremiumFeatureId.premiumAmbiences,
    icon: Icons.music_note_rounded,
    titleKey: 'premium.feature.ambiences.title',
    descKey: 'premium.feature.ambiences.desc',
  ),
  PremiumFeature(
    id: PremiumFeatureId.guidedPrograms,
    icon: Icons.route_rounded,
    titleKey: 'premium.feature.programs.title',
    descKey: 'premium.feature.programs.desc',
  ),
  PremiumFeature(
    id: PremiumFeatureId.noAds,
    icon: Icons.block_rounded,
    titleKey: 'premium.feature.noAds.title',
    descKey: 'premium.feature.noAds.desc',
  ),
];

PremiumFeature premiumFeatureById(PremiumFeatureId id) =>
    kPremiumFeatures.firstWhere((feature) => feature.id == id);

/// Vrai si la fonction Premium [id] est débloquée pour [tier].
/// Les expériences et le zéro-pub suivent le déblocage unique ;
/// thèmes, ambiances et programmes exigent Premium.
bool isPremiumFeatureUnlocked(
  PremiumFeatureId id, {
  required NovaAccessTier tier,
}) {
  return switch (id) {
    PremiumFeatureId.premiumExperiences ||
    PremiumFeatureId.noAds =>
      tier != NovaAccessTier.free,
    PremiumFeatureId.premiumThemes ||
    PremiumFeatureId.premiumAmbiences ||
    PremiumFeatureId.guidedPrograms =>
      tier == NovaAccessTier.premium,
  };
}

/// Aperçu rewarded gagné : une séance d'[experience], valable
/// jusqu'à [expiresAt] (octroi + 2 h) ou la fin de la séance,
/// au premier des deux. Immuable ; la persistance vit dans
/// `NovaSettings`, l'octroi n'a lieu qu'après visionnage complet.
class ExperiencePreview {
  const ExperiencePreview({
    required this.experience,
    required this.grantedAt,
    required this.expiresAt,
    required this.grantOrdinal,
  });

  /// Crée l'aperçu gagné à [now] le jour civil [grantOrdinal].
  factory ExperiencePreview.granted({
    required ExperienceId experience,
    required DateTime now,
    required int grantOrdinal,
  }) =>
      ExperiencePreview(
        experience: experience,
        grantedAt: now,
        expiresAt: now.add(kPreviewDuration),
        grantOrdinal: grantOrdinal,
      );

  final ExperienceId experience;
  final DateTime grantedAt;
  final DateTime expiresAt;

  /// Jour civil de l'octroi : fonde le quota 1/jour, conservé même
  /// après la fin de la séance ou l'expiration.
  final int grantOrdinal;

  /// Actif à [now] : borne exclusive, à l'instant d'expiration
  /// l'aperçu est terminé.
  bool isActiveAt(DateTime now) => now.isBefore(expiresAt);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExperiencePreview &&
          other.experience == experience &&
          other.grantedAt == grantedAt &&
          other.expiresAt == expiresAt &&
          other.grantOrdinal == grantOrdinal;

  @override
  int get hashCode =>
      Object.hash(experience, grantedAt, expiresAt, grantOrdinal);

  @override
  String toString() =>
      'ExperiencePreview(${experience.name}, expires: $expiresAt)';
}

/// Le quota d'aperçu du jour civil [todayOrdinal] est-il encore
/// disponible, sachant le dernier octroi [lastGrantOrdinal]
/// (null si jamais) ? 1 par jour, même si la séance est finie
/// ou l'aperçu expiré.
bool canGrantPreviewToday({
  required int todayOrdinal,
  required int? lastGrantOrdinal,
}) =>
    lastGrantOrdinal == null || lastGrantOrdinal != todayOrdinal;
