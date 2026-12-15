import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../business/premium_features.dart';
import 'experience.dart';
import 'l10n.dart';
import 'ritual.dart';

/// Local-only settings and gentle progress for NOVA Relax Studio V3 Pro.
///
/// Every value is stored on-device in [SharedPreferences] under a
/// `nova3.`-prefixed key. Reads fall back to safe defaults and writes are
/// best-effort: no method in this class throws, so a storage failure can
/// never interrupt a relaxing session.
class NovaSettings extends ChangeNotifier {
  NovaSettings(this._prefs);

  /// Fallback used only if [SharedPreferences] itself is unavailable:
  /// settings then live in memory for the current run.
  NovaSettings._inMemory() : _prefs = null;

  /// Réglages en mémoire (repli si le stockage est indisponible ou
  /// trop lent au démarrage : l'app doit toujours s'ouvrir).
  factory NovaSettings.inMemory({String? deviceLanguageCode}) {
    final settings = NovaSettings._inMemory();
    settings.language = resolveInitialLanguage(deviceLanguageCode);
    return settings;
  }

  final SharedPreferences? _prefs;

  static const String _kDark = 'nova3.dark';
  static const String _kLanguage = 'nova3.language';
  static const String _kSound = 'nova3.sound';
  static const String _kHaptics = 'nova3.haptics';
  static const String _kReducedMotion = 'nova3.reducedMotion';
  static const String _kReminder = 'nova3.reminder';
  static const String _kFavorites = 'nova3.favorites';
  static const String _kSessions = 'nova3.sessions';
  static const String _kTotalSeconds = 'nova3.totalSeconds';
  static const String _kLastExperience = 'nova3.lastExperience';
  static const String _kPremiumTheme = 'nova4.premiumTheme';
  // Aperçu rewarded (15/12/2026) : remplace l'ancien déblocage
  // Premium 24 h (clé nova4.premiumUnlockExpiryMs abandonnée, jamais
  // relue : un ancien octroi ne devient pas un aperçu).
  static const String _kPreviewExperience = 'nova6.previewExperience';
  static const String _kPreviewGrantedMs = 'nova6.previewGrantedMs';
  static const String _kPreviewExpiryMs = 'nova6.previewExpiryMs';
  static const String _kPreviewGrantOrdinal = 'nova6.previewGrantOrdinal';
  static const String _kAmbience = 'nova4.ambience';
  static const String _kAmbienceVolume = 'nova4.ambienceVolume';
  // Phase 0 blocs 1-3 : rituel quotidien, 100 % local, jamais transmis
  // (plan v2 §6.3). Objectif/moment/durée, pause du jour, série douce.
  static const String _kGoal = 'nova5.goal';
  static const String _kMoment = 'nova5.moment';
  static const String _kDurationMinutes = 'nova5.durationMinutes';
  static const String _kOnboardingDone = 'nova5.onboardingDone';
  static const String _kStreakSegment = 'nova5.streakSegment';
  static const String _kStreakGraces = 'nova5.streakGraces';
  static const String _kStreakBest = 'nova5.streakBest';
  static const String _kPickOrdinal = 'nova5.pickOrdinal';
  static const String _kPickExperience = 'nova5.pickExperience';
  static const String _kPickAmbience = 'nova5.pickAmbience';
  static const String _kReplacements = 'nova5.replacements';
  static const String _kReplacementsOrdinal = 'nova5.replacementsOrdinal';
  static const String _kPauseDoneOrdinal = 'nova5.pauseDoneOrdinal';
  static const String _kPauseHistory = 'nova5.pauseHistory';

  static const Set<String> _supportedLanguages = <String>{'en', 'fr', 'ar'};

  bool dark = true;
  String language = 'en';
  bool sound = true;
  bool haptics = true;
  bool reducedMotion = false;
  bool reminder = false;
  Set<String> favorites = <String>{};
  int sessions = 0;
  int totalSeconds = 0;

  /// [ExperienceId.name] of the most recently completed session, if any.
  String? lastExperience;

  /// Selected premium theme id name (only applied with premium access).
  String? premiumTheme;

  /// Aperçu rewarded actif ou expiré (une expérience Premium, fin de
  /// séance ou 2 h) ; `null` si aucun ou séance terminée. Le quota
  /// 1/jour survit à la fin de séance via [previewGrantOrdinal].
  ExperiencePreview? preview;

  /// Jour civil du dernier octroi d'aperçu (quota 1/jour).
  int? previewGrantOrdinal;

  /// Selected premium ambience name, or null for none.
  String? ambience;
  double ambienceVolume = 0.6;

  // --- Rituel quotidien (Phase 0 blocs 1-3, local uniquement) ---

  /// Objectif d'onboarding filtrant la pause du jour.
  RitualGoal goal = RitualGoal.pause;

  /// Moment préféré de la pause.
  RitualMoment moment = RitualMoment.daytime;

  /// Durée choisie de la pause : 1, 3 ou 5 minutes.
  int durationMinutes = 3;

  /// Onboarding déjà affiché (une seule fois, persisté).
  bool onboardingDone = false;

  /// Série douce (§4.4) : segment, grâces, meilleure série.
  StreakState streak = const StreakState();

  /// Pause du jour tirée, identique toute la journée.
  DailyPausePick? dailyPick;

  /// Remplacements « Autre pause » utilisés le jour du tirage.
  int replacementsUsed = 0;

  /// Jour civil auquel [replacementsUsed] se rapporte : changer
  /// d'objectif ne remet pas le quota gratuit à zéro.
  int replacementsOrdinal = 0;

  /// Ordinal civil du dernier jour « pause faite », si applicable.
  int? pauseDoneOrdinal;

  /// Pauses des jours précédents (anti-répétition), borné à 30.
  List<PauseHistoryEntry> pauseHistory = <PauseHistoryEntry>[];

  /// Localized strings for the current [language].
  S get strings => S(language);

  /// Loads persisted settings, validating every value and falling back to
  /// the safe defaults above for anything missing or corrupt.
  /// [deviceLanguageCode] : langue du téléphone au premier lancement
  /// (fr → FR, ar → AR RTL, sinon EN), sans permission de
  /// localisation. Un choix persisté (onboarding/réglages) prime
  /// toujours ; l'absence de choix = premier lancement.
  static Future<NovaSettings> load({String? deviceLanguageCode}) async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return NovaSettings.inMemory(deviceLanguageCode: deviceLanguageCode);
    }

    final settings = NovaSettings(prefs);
    settings.dark = _readBool(prefs, _kDark, true);
    final storedLanguage = _readString(prefs, _kLanguage);
    settings.language =
        storedLanguage != null && _supportedLanguages.contains(storedLanguage)
            ? storedLanguage
            : resolveInitialLanguage(deviceLanguageCode);
    settings.sound = _readBool(prefs, _kSound, true);
    settings.haptics = _readBool(prefs, _kHaptics, true);
    settings.reducedMotion = _readBool(prefs, _kReducedMotion, false);
    settings.reminder = _readBool(prefs, _kReminder, false);
    settings.favorites =
        _readStringList(prefs, _kFavorites).where(_isExperienceName).toSet();
    settings.sessions = _nonNegative(_readInt(prefs, _kSessions, 0));
    settings.totalSeconds = _nonNegative(_readInt(prefs, _kTotalSeconds, 0));
    final last = _readString(prefs, _kLastExperience);
    settings.lastExperience =
        (last != null && _isExperienceName(last)) ? last : null;
    settings.premiumTheme = _readString(prefs, _kPremiumTheme);
    final previewName = _readString(prefs, _kPreviewExperience);
    final previewGrantedMs = _readInt(prefs, _kPreviewGrantedMs, 0);
    final previewExpiryMs = _readInt(prefs, _kPreviewExpiryMs, 0);
    final previewOrdinal = _readInt(prefs, _kPreviewGrantOrdinal, 0);
    settings.previewGrantOrdinal = previewOrdinal > 0 ? previewOrdinal : null;
    if (previewName != null &&
        _isExperienceName(previewName) &&
        previewGrantedMs > 0 &&
        previewExpiryMs > previewGrantedMs &&
        previewOrdinal > 0) {
      settings.preview = ExperiencePreview(
        experience:
            ExperienceId.values.firstWhere((id) => id.name == previewName),
        grantedAt: DateTime.fromMillisecondsSinceEpoch(previewGrantedMs),
        expiresAt: DateTime.fromMillisecondsSinceEpoch(previewExpiryMs),
        grantOrdinal: previewOrdinal,
      );
    }
    settings.ambience = _readString(prefs, _kAmbience);
    try {
      settings.ambienceVolume =
          (prefs.getDouble(_kAmbienceVolume) ?? 0.6).clamp(0.0, 1.0);
    } catch (_) {
      settings.ambienceVolume = 0.6;
    }
    settings.goal = _validGoal(_readString(prefs, _kGoal));
    settings.moment = _validMoment(_readString(prefs, _kMoment));
    settings.durationMinutes =
        _validDuration(_readInt(prefs, _kDurationMinutes, 3));
    settings.onboardingDone = _readBool(prefs, _kOnboardingDone, false);
    settings.streak = StreakState(
      segmentDates: _readOrdinals(prefs, _kStreakSegment),
      graceDates: _readOrdinals(prefs, _kStreakGraces),
      best: _nonNegative(_readInt(prefs, _kStreakBest, 0)),
    );
    final pickOrdinal = _readInt(prefs, _kPickOrdinal, 0);
    final pickExperience = _readString(prefs, _kPickExperience);
    final pickAmbience = _readString(prefs, _kPickAmbience);
    if (pickOrdinal > 0 &&
        pickExperience != null &&
        _isExperienceName(pickExperience) &&
        pickAmbience != null &&
        pickAmbience.isNotEmpty) {
      settings.dailyPick = DailyPausePick(
        ordinal: pickOrdinal,
        experience:
            ExperienceId.values.firstWhere((id) => id.name == pickExperience),
        ambience: pickAmbience,
      );
    }
    settings.replacementsUsed =
        _nonNegative(_readInt(prefs, _kReplacements, 0));
    settings.replacementsOrdinal =
        _nonNegative(_readInt(prefs, _kReplacementsOrdinal, 0));
    final doneOrdinal = _readInt(prefs, _kPauseDoneOrdinal, 0);
    settings.pauseDoneOrdinal = doneOrdinal > 0 ? doneOrdinal : null;
    settings.pauseHistory = _readStringList(prefs, _kPauseHistory)
        .map(PauseHistoryEntry.decode)
        .whereType<PauseHistoryEntry>()
        .toList();
    return settings;
  }

  Future<void> setDark(bool v) async {
    dark = v;
    notifyListeners();
    await _writeBool(_kDark, v);
  }

  Future<void> setLanguage(String v) async {
    language = _validLanguage(v);
    notifyListeners();
    await _writeString(_kLanguage, language);
  }

  Future<void> setSound(bool v) async {
    sound = v;
    notifyListeners();
    await _writeBool(_kSound, v);
  }

  Future<void> setHaptics(bool v) async {
    haptics = v;
    notifyListeners();
    await _writeBool(_kHaptics, v);
  }

  Future<void> setReducedMotion(bool v) async {
    reducedMotion = v;
    notifyListeners();
    await _writeBool(_kReducedMotion, v);
  }

  Future<void> setReminder(bool v) async {
    reminder = v;
    notifyListeners();
    await _writeBool(_kReminder, v);
  }

  Future<void> setPremiumTheme(String? v) async {
    premiumTheme = v;
    notifyListeners();
    if (v == null) {
      try {
        await _prefs?.remove(_kPremiumTheme);
      } catch (_) {}
    } else {
      await _writeString(_kPremiumTheme, v);
    }
  }

  /// Octroie l'aperçu gagné après visionnage complet du rewarded.
  /// Le quota 1/jour est vérifié par l'appelant via
  /// [canGrantPreviewToday] ; ici on persiste l'octroi et son jour.
  Future<void> grantPreview(ExperiencePreview value) async {
    preview = value;
    previewGrantOrdinal = value.grantOrdinal;
    notifyListeners();
    await _writeString(_kPreviewExperience, value.experience.name);
    await _writeInt(_kPreviewGrantedMs, value.grantedAt.millisecondsSinceEpoch);
    await _writeInt(_kPreviewExpiryMs, value.expiresAt.millisecondsSinceEpoch);
    await _writeInt(_kPreviewGrantOrdinal, value.grantOrdinal);
  }

  /// Fin de la séance d'aperçu (ou expiration constatée) : l'accès
  /// se referme, le quota du jour reste consommé.
  Future<void> endPreview() async {
    if (preview == null) return;
    preview = null;
    notifyListeners();
    try {
      await _prefs?.remove(_kPreviewExperience);
      await _prefs?.remove(_kPreviewGrantedMs);
      await _prefs?.remove(_kPreviewExpiryMs);
    } catch (_) {}
  }

  /// L'aperçu encore actif à [now], ou `null` (expiré = terminé).
  ExperiencePreview? activePreview([DateTime? now]) {
    final current = preview;
    if (current == null) return null;
    return current.isActiveAt(now ?? DateTime.now()) ? current : null;
  }

  Future<void> setAmbience(String? v) async {
    ambience = v;
    notifyListeners();
    if (v == null) {
      try {
        await _prefs?.remove(_kAmbience);
      } catch (_) {}
    } else {
      await _writeString(_kAmbience, v);
    }
  }

  Future<void> setAmbienceVolume(double v) async {
    ambienceVolume = v.clamp(0.0, 1.0);
    notifyListeners();
    try {
      await _prefs?.setDouble(_kAmbienceVolume, ambienceVolume);
    } catch (_) {}
  }

  bool isFavorite(ExperienceId id) => favorites.contains(id.name);

  Future<void> toggleFavorite(ExperienceId id) async {
    if (!favorites.remove(id.name)) {
      favorites.add(id.name);
    }
    notifyListeners();
    await _writeStringList(_kFavorites, favorites.toList());
  }

  /// Records one completed session of [seconds] (clamped at zero) in
  /// experience [id], updating the counters and [lastExperience].
  Future<void> recordSession(ExperienceId id, int seconds) async {
    sessions += 1;
    totalSeconds += _nonNegative(seconds);
    lastExperience = id.name;
    notifyListeners();
    await _writeInt(_kSessions, sessions);
    await _writeInt(_kTotalSeconds, totalSeconds);
    await _writeString(_kLastExperience, id.name);
  }

  // --- Rituel quotidien : préférences, pause du jour, série ---

  Future<void> setGoal(RitualGoal v) async {
    goal = v;
    // Un nouvel objectif retire la pause du jour : elle est retirée
    // avec le nouveau filtre, sans consommer de remplacement.
    dailyPick = null;
    notifyListeners();
    await _writeString(_kGoal, v.name);
    await _persistPick();
  }

  Future<void> setMoment(RitualMoment v) async {
    moment = v;
    dailyPick = null;
    notifyListeners();
    await _writeString(_kMoment, v.name);
    await _persistPick();
  }

  Future<void> setDurationMinutes(int v) async {
    durationMinutes = _validDuration(v);
    notifyListeners();
    await _writeInt(_kDurationMinutes, durationMinutes);
  }

  /// Termine l'onboarding (choix faits ou passé) : affiché une seule
  /// fois. Les préférences restent modifiables dans les réglages.
  Future<void> completeOnboarding({
    RitualGoal? goal,
    RitualMoment? moment,
    int? durationMinutes,
  }) async {
    if (goal != null) this.goal = goal;
    if (moment != null) this.moment = moment;
    if (durationMinutes != null) {
      this.durationMinutes = _validDuration(durationMinutes);
    }
    onboardingDone = true;
    dailyPick = null;
    notifyListeners();
    // Le choix de langue du premier écran (ou la langue du téléphone
    // si l'utilisateur n'y a pas touché) devient le choix persisté.
    await _writeString(_kLanguage, language);
    await _writeString(_kGoal, this.goal.name);
    await _writeString(_kMoment, this.moment.name);
    await _writeInt(_kDurationMinutes, this.durationMinutes);
    await _writeBool(_kOnboardingDone, true);
    await _persistPick();
  }

  /// La pause du jour civil [ordinal] : tirée une fois, identique
  /// toute la journée, persistée. Appelable pendant un build : la
  /// persistance part en arrière-plan, sans notification (la valeur
  /// retournée est déjà la bonne).
  DailyPausePick dailyPickFor(
    int ordinal, {
    Set<ExperienceId>? allowedExperiences,
  }) {
    final current = dailyPick;
    if (current != null &&
        current.ordinal == ordinal &&
        (allowedExperiences == null ||
            allowedExperiences.contains(current.experience))) {
      return current;
    }
    // Un tirage persisté devenu inaccessible (passage au modèle
    // 5/7, expiration Premium) est retiré sans consommer le
    // remplacement gratuit : jamais un mur dans la pause du jour.
    final pick = chooseDailyPause(
      ordinal: ordinal,
      goal: goal,
      moment: moment,
      history: pauseHistory,
      allowedExperiences: allowedExperiences,
    );
    dailyPick = pick;
    if (replacementsOrdinal != ordinal) {
      replacementsOrdinal = ordinal;
      replacementsUsed = 0;
    }
    _recordHistory(pick);
    _persistPickSoon();
    return pick;
  }

  /// « Autre pause » : 1 remplacement gratuit par jour en Free (et
  /// Déblocage, bloc 5 à venir), illimité en Premium via
  /// l'entitlement existant. Renvoie faux si le quota gratuit est
  /// épuisé ; aucun paywall n'est forcé ici.
  Future<bool> replaceDailyPause(
    int ordinal, {
    required bool isPremiumEntitled,
    Set<ExperienceId>? allowedExperiences,
  }) async {
    final current =
        dailyPickFor(ordinal, allowedExperiences: allowedExperiences);
    if (!isPremiumEntitled && replacementsUsed >= 1) return false;
    replacementsUsed += 1;
    final pick = chooseDailyPause(
      ordinal: ordinal,
      goal: goal,
      moment: moment,
      history: pauseHistory,
      replacementIndex: replacementsUsed,
      exclude: current.experience,
      allowedExperiences: allowedExperiences,
    );
    // L'ambiance choisie/suggérée du jour est conservée : seul le
    // contenu de la pause change.
    dailyPick = DailyPausePick(
      ordinal: ordinal,
      experience: pick.experience,
      ambience: current.ambience,
    );
    _recordHistory(dailyPick!);
    notifyListeners();
    await _persistPick();
    return true;
  }

  /// Ambiance modifiable avant de commencer (§4.2).
  Future<void> setDailyAmbience(
    int ordinal,
    String ambienceName, {
    Set<ExperienceId>? allowedExperiences,
  }) async {
    final current =
        dailyPickFor(ordinal, allowedExperiences: allowedExperiences);
    dailyPick = DailyPausePick(
      ordinal: ordinal,
      experience: current.experience,
      ambience: ambienceName,
    );
    _recordHistory(dailyPick!);
    notifyListeners();
    await _persistPick();
  }

  /// Vrai si la pause du jour civil [ordinal] est déjà faite.
  bool isPauseDone(int ordinal) => pauseDoneOrdinal == ordinal;

  /// Marque la pause du jour civil [ordinal] comme faite et applique
  /// la règle unique de série (§4.4). Refaire une pause déjà faite
  /// est libre et ne compte pas double : la règle elle-même ignore
  /// une complétion déjà enregistrée.
  Future<void> completeDailyPause(int ordinal) async {
    pauseDoneOrdinal = ordinal;
    streak = streak.applyCompletion(ordinal);
    notifyListeners();
    await _writeInt(_kPauseDoneOrdinal, ordinal);
    await _writeStringList(
      _kStreakSegment,
      streak.segmentDates.map((o) => '$o').toList(),
    );
    await _writeStringList(
      _kStreakGraces,
      streak.graceDates.map((o) => '$o').toList(),
    );
    await _writeInt(_kStreakBest, streak.best);
  }

  void _recordHistory(DailyPausePick pick) {
    pauseHistory = <PauseHistoryEntry>[
      for (final entry in pauseHistory)
        if (entry.ordinal != pick.ordinal) entry,
      PauseHistoryEntry(
        ordinal: pick.ordinal,
        experience: pick.experience,
        ambience: pick.ambience,
      ),
    ]..sort((a, b) => a.ordinal.compareTo(b.ordinal));
    if (pauseHistory.length > 30) {
      pauseHistory = pauseHistory.sublist(pauseHistory.length - 30);
    }
  }

  void _persistPickSoon() {
    // Arrière-plan, jamais bloquant, jamais d'exception propagée.
    _persistPick().catchError((Object _) {});
  }

  Future<void> _persistPick() async {
    final pick = dailyPick;
    if (pick == null) {
      try {
        await _prefs?.remove(_kPickOrdinal);
        await _prefs?.remove(_kPickExperience);
        await _prefs?.remove(_kPickAmbience);
      } catch (_) {}
    } else {
      await _writeInt(_kPickOrdinal, pick.ordinal);
      await _writeString(_kPickExperience, pick.experience.name);
      await _writeString(_kPickAmbience, pick.ambience);
    }
    await _writeInt(_kReplacements, replacementsUsed);
    await _writeInt(_kReplacementsOrdinal, replacementsOrdinal);
    await _writeStringList(
      _kPauseHistory,
      pauseHistory.map((entry) => entry.encode()).toList(),
    );
  }

  /// Removes every persisted `nova3.`/`nova4.`/`nova5.` value and resets all in-memory
  /// fields to their defaults.
  Future<void> clearAll() async {
    dark = true;
    language = 'en';
    sound = true;
    haptics = true;
    reducedMotion = false;
    reminder = false;
    favorites = <String>{};
    sessions = 0;
    totalSeconds = 0;
    lastExperience = null;
    premiumTheme = null;
    preview = null;
    previewGrantOrdinal = null;
    ambience = null;
    ambienceVolume = 0.6;
    goal = RitualGoal.pause;
    moment = RitualMoment.daytime;
    durationMinutes = 3;
    onboardingDone = false;
    streak = const StreakState();
    dailyPick = null;
    replacementsUsed = 0;
    replacementsOrdinal = 0;
    pauseDoneOrdinal = null;
    pauseHistory = <PauseHistoryEntry>[];
    notifyListeners();

    final prefs = _prefs;
    if (prefs == null) return;
    for (final key in const <String>[
      _kDark,
      _kLanguage,
      _kSound,
      _kHaptics,
      _kReducedMotion,
      _kReminder,
      _kFavorites,
      _kSessions,
      _kTotalSeconds,
      _kLastExperience,
      _kPremiumTheme,
      _kPreviewExperience,
      _kPreviewGrantedMs,
      _kPreviewExpiryMs,
      _kPreviewGrantOrdinal,
      _kAmbience,
      _kAmbienceVolume,
      _kGoal,
      _kMoment,
      _kDurationMinutes,
      _kOnboardingDone,
      _kStreakSegment,
      _kStreakGraces,
      _kStreakBest,
      _kPickOrdinal,
      _kPickExperience,
      _kPickAmbience,
      _kReplacements,
      _kReplacementsOrdinal,
      _kPauseDoneOrdinal,
      _kPauseHistory,
    ]) {
      try {
        await prefs.remove(key);
      } catch (_) {
        // Best-effort: keep removing the remaining keys.
      }
    }
  }

  // --- Validation helpers -------------------------------------------------

  static String _validLanguage(String? value) =>
      (value != null && _supportedLanguages.contains(value)) ? value : 'en';

  static bool _isExperienceName(String value) =>
      ExperienceId.values.any((id) => id.name == value);

  static int _nonNegative(int value) => value < 0 ? 0 : value;

  static RitualGoal _validGoal(String? value) => RitualGoal.values
      .firstWhere((g) => g.name == value, orElse: () => RitualGoal.pause);

  static RitualMoment _validMoment(String? value) => RitualMoment.values
      .firstWhere((m) => m.name == value, orElse: () => RitualMoment.daytime);

  static int _validDuration(int value) =>
      const <int>{1, 3, 5}.contains(value) ? value : 3;

  static Set<int> _readOrdinals(SharedPreferences prefs, String key) =>
      _readStringList(prefs, key)
          .map(int.tryParse)
          .whereType<int>()
          .where((ordinal) => ordinal > 0)
          .toSet();

  // --- Safe reads (corrupt types fall back instead of throwing) -----------

  static bool _readBool(SharedPreferences prefs, String key, bool fallback) {
    try {
      return prefs.getBool(key) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static int _readInt(SharedPreferences prefs, String key, int fallback) {
    try {
      return prefs.getInt(key) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static String? _readString(SharedPreferences prefs, String key) {
    try {
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  static List<String> _readStringList(SharedPreferences prefs, String key) {
    try {
      return prefs.getStringList(key) ?? const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  // --- Best-effort writes (never throw) -----------------------------------

  Future<void> _writeBool(String key, bool value) async {
    try {
      await _prefs?.setBool(key, value);
    } catch (_) {
      // In-memory state already updated; persistence is best-effort.
    }
  }

  Future<void> _writeInt(String key, int value) async {
    try {
      await _prefs?.setInt(key, value);
    } catch (_) {
      // In-memory state already updated; persistence is best-effort.
    }
  }

  Future<void> _writeString(String key, String value) async {
    try {
      await _prefs?.setString(key, value);
    } catch (_) {
      // In-memory state already updated; persistence is best-effort.
    }
  }

  Future<void> _writeStringList(String key, List<String> value) async {
    try {
      await _prefs?.setStringList(key, value);
    } catch (_) {
      // In-memory state already updated; persistence is best-effort.
    }
  }
}
