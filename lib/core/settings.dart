import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'experience.dart';
import 'l10n.dart';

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

  /// Localized strings for the current [language].
  S get strings => S(language);

  /// Loads persisted settings, validating every value and falling back to
  /// the safe defaults above for anything missing or corrupt.
  static Future<NovaSettings> load() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return NovaSettings._inMemory();
    }

    final settings = NovaSettings(prefs);
    settings.dark = _readBool(prefs, _kDark, true);
    settings.language = _validLanguage(_readString(prefs, _kLanguage));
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

  /// Removes every persisted `nova3.` value and resets all in-memory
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
