import 'package:flutter/material.dart';

import '../core/experience.dart';

/// Premium catalogue and access rules for NOVA Relax Studio.
///
/// Honest by construction: the catalogue only lists advantages that
/// really exist in the app (the four premium themes in
/// `core/premium_themes.dart` and the three guided programs in
/// `features/programs_page.dart`). Nothing here talks to a store, an ad
/// network or the network at all — the integrator owns billing and the
/// rewarded-ad flow, and simply tells this layer the outcome:
///
/// * the user bought premium  -> `isPremium: true`,
/// * the user earned a rewarded unlock -> [TemporaryPremiumUnlock]
///   grants premium access for [kTemporaryUnlockDuration] (24 h).
///
/// Free guard: the twelve experiences are **always** accessible, premium
/// or not. Premium only adds themes and guided programs on top; it never
/// takes an experience away. [isExperienceAccessible] encodes that rule
/// and the test suite pins it for every [ExperienceId].

/// How long a rewarded temporary unlock lasts.
const Duration kTemporaryUnlockDuration = Duration(hours: 24);

/// The real premium advantages. One entry per shipped feature — do not
/// add an id here before the feature itself exists.
enum PremiumFeatureId {
  /// Four extra themes (forest, dusk, deepOcean, powderRose).
  premiumThemes,

  /// Three guided programs (sleep, breathing, focus).
  guidedPrograms,
}

/// One catalogue entry, ready for a paywall / premium sheet listing.
class PremiumFeature {
  const PremiumFeature({
    required this.id,
    required this.icon,
    required this.titleKey,
    required this.descKey,
  });

  final PremiumFeatureId id;
  final IconData icon;

  /// l10n key of the localised title, e.g. `premium.feature.themes.title`.
  final String titleKey;

  /// l10n key of the localised description.
  final String descKey;
}

/// The premium catalogue, in display order.
const List<PremiumFeature> kPremiumFeatures = <PremiumFeature>[
  PremiumFeature(
    id: PremiumFeatureId.premiumThemes,
    icon: Icons.palette_rounded,
    titleKey: 'premium.feature.themes.title',
    descKey: 'premium.feature.themes.desc',
  ),
  PremiumFeature(
    id: PremiumFeatureId.guidedPrograms,
    icon: Icons.route_rounded,
    titleKey: 'premium.feature.programs.title',
    descKey: 'premium.feature.programs.desc',
  ),
];

/// Looks up a catalogue entry by [id]. Never throws.
PremiumFeature premiumFeatureById(PremiumFeatureId id) =>
    kPremiumFeatures.firstWhere((feature) => feature.id == id);

/// Experiences that are free forever: all twelve of them.
///
/// This is a deliberate product guard, not an oversight — premium sells
/// extra themes and guided programs, never access to the core studio.
const List<ExperienceId> kFreeExperiences = ExperienceId.values;

/// True when [id] needs no premium access (currently: always).
bool isExperienceFree(ExperienceId id) => kFreeExperiences.contains(id);

/// True when the user may open experience [id].
///
/// Every experience is free, so this returns `true` regardless of
/// [hasPremiumAccess]; the parameter keeps call sites explicit and lets
/// the rule evolve without touching them.
bool isExperienceAccessible(
  ExperienceId id, {
  required bool hasPremiumAccess,
}) {
  return isExperienceFree(id) || hasPremiumAccess;
}

/// True when premium feature [id] is unlocked for this user.
bool isPremiumFeatureUnlocked(
  PremiumFeatureId id, {
  required bool hasPremiumAccess,
}) {
  return hasPremiumAccess;
}

/// Resolved premium access for the current user: a permanent purchase
/// and/or a still-active rewarded temporary unlock.
class PremiumAccess {
  const PremiumAccess({
    required this.isPremium,
    required this.temporaryUnlockActive,
  });

  /// Convenience constructor reading the live state of [unlock].
  factory PremiumAccess.from({
    required bool isPremium,
    required TemporaryPremiumUnlock unlock,
  }) {
    return PremiumAccess(
      isPremium: isPremium,
      temporaryUnlockActive: unlock.isActive,
    );
  }

  /// The user owns premium permanently (purchase / subscription).
  final bool isPremium;

  /// A rewarded temporary unlock is currently running.
  final bool temporaryUnlockActive;

  /// True when premium features may be used right now.
  bool get hasPremiumAccess => isPremium || temporaryUnlockActive;
}

/// Expiry instant of an unlock granted at [grantedAt].
DateTime temporaryUnlockExpiry(
  DateTime grantedAt, {
  Duration duration = kTemporaryUnlockDuration,
}) {
  return grantedAt.add(duration);
}

/// True when an unlock expiring at [expiresAt] is still active at [now].
///
/// The boundary is exclusive: at the exact expiry instant the unlock is
/// over. A `null` expiry (never granted / cleared) is inactive.
bool isTemporaryUnlockActiveAt(DateTime? expiresAt, DateTime now) {
  return expiresAt != null && now.isBefore(expiresAt);
}

/// A rewarded temporary premium unlock (24 h by default).
///
/// The clock is injectable so the whole lifecycle is unit-testable and
/// the integrator can restore a persisted expiry on launch:
///
/// ```dart
/// final unlock = TemporaryPremiumUnlock()..restore(prefsExpiryMs);
/// // after a rewarded ad completes:
/// final expiry = unlock.grantRewardedUnlock();
/// await prefs.setInt('nova4.premiumUnlockExpiryMs',
///     expiry.millisecondsSinceEpoch);
/// ```
///
/// Granting again while an unlock is still running never shortens it:
/// the new expiry is the later of the current expiry and now + duration.
class TemporaryPremiumUnlock {
  TemporaryPremiumUnlock({
    DateTime Function()? clock,
    this.duration = kTemporaryUnlockDuration,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// Length of one granted unlock (24 h unless overridden).
  final Duration duration;

  DateTime? _expiresAt;

  /// When the current unlock ends, or `null` if none was ever granted
  /// (or it was cleared). May be in the past once expired.
  DateTime? get expiresAt => _expiresAt;

  /// True while the unlock is running.
  bool get isActive => isTemporaryUnlockActiveAt(_expiresAt, _clock());

  /// Time left before expiry, or [Duration.zero] when inactive.
  Duration get remaining {
    final expiry = _expiresAt;
    if (expiry == null) return Duration.zero;
    final left = expiry.difference(_clock());
    return left.isNegative ? Duration.zero : left;
  }

  /// Grants (or extends) the unlock after a rewarded ad completes.
  ///
  /// Returns the resulting expiry instant so the integrator can persist
  /// it. Re-granting during an active unlock extends from now but never
  /// moves the expiry earlier.
  DateTime grantRewardedUnlock() {
    final candidate = temporaryUnlockExpiry(_clock(), duration: duration);
    final current = _expiresAt;
    _expiresAt =
        (current != null && current.isAfter(candidate)) ? current : candidate;
    return _expiresAt!;
  }

  /// Restores a persisted expiry (milliseconds since epoch, UTC-based
  /// as produced by [DateTime.millisecondsSinceEpoch]).
  ///
  /// `null` or non-positive values clear the unlock; a past expiry is
  /// kept as-is and simply reads as inactive.
  void restore(int? expiresAtEpochMs) {
    if (expiresAtEpochMs == null || expiresAtEpochMs <= 0) {
      _expiresAt = null;
      return;
    }
    _expiresAt = DateTime.fromMillisecondsSinceEpoch(expiresAtEpochMs);
  }

  /// Expiry as milliseconds since epoch, ready to persist, or `null`
  /// when no unlock was granted.
  int? get expiresAtEpochMs => _expiresAt?.millisecondsSinceEpoch;

  /// Removes the unlock immediately (e.g. data cleared by the user).
  void clear() {
    _expiresAt = null;
  }
}
