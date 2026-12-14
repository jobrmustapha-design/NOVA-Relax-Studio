# NOVA Relax Studio V3 Pro — Contrat d'intégration (Agent 1)

Projet : `~/workspace/goals/portefeuille-d-applications-android-rentables/nova-relax-studio/nova_relax_studio/`
Version : 3.0.0+3 · applicationId : `com.elaprint.novarelax` · Flutter 3.51 / Dart 3.14
Dépendances autorisées (en cache pub) : shared_preferences ^2.5.6, audioplayers ^6.8.1, cupertino_icons ^1.0.9, flutter_lints ^6.0.0 (dev). AUCUNE autre sans accord Agent 1. Pas de google_fonts (réseau).

## APIs figées (ne pas changer les signatures)

### lib/core/experience.dart (Agent 1, déjà écrit)
- `enum ExperienceId { liquidFlow, zenGarden, softBubbles, lightCanvas, orbit, pebbleStack, breathingGlow, starDrift, rippleTouch, colorMatch, slowSpin, quietPatterns }`
- `class ExperienceInfo { final ExperienceId id; final IconData icon; final Color color; final String category; }` category ∈ flow/create/play/breathe
- `const List<ExperienceInfo> kExperiences` (12, ordre ci-dessus)
- `ExperienceInfo experienceById(ExperienceId id)`

### lib/core/l10n.dart (Agent 7)
- `class S { const S(this.code); final String code; // 'en'|'fr'|'ar'
    String t(String key); // fallback: en, puis key
    String expName(ExperienceId id); String expTagline(ExperienceId id); String expDesc(ExperienceId id); String expPrompt(ExperienceId id);
    bool get isRtl; }`
- Clés obligatoires (en/fr/ar toutes) : appTagline, homeTitle, homeSubtitle, explore, exploreSub, all, favorites, searchHint, noResults, settings, appearance, darkMode, lightMode, language, sound, soundSub, haptics, hapticsSub, reducedMotion, reducedMotionSub, offline, offlineSub, sessions, minutes, moments, beginAgain, pause, resume, reset, suggestionTitle, suggestionSub, startSession, oneMinute, threeMinutes, fiveMinutes, categoryFlow, categoryCreate, categoryPlay, categoryBreathe, favorite, unfavorite, back, done, gentleReminder, reminderSub, reminderOff, about, version, privacyNote, chooseFeeling, todaySuggestion, continueSession, lastSession, clearData, clearDataConfirm, cancel, confirm, inhale, exhale, hold, tapToBegin, wellDone, pairsFound, stonesPlaced, bubblesPopped, starsReleased, ripplesMade, patternComplete, newPattern, shuffle, clearCanvas, undo, colorPalette, brushSize, speed, gravity, trail, stones, addStone, removeStone, gardenHint, orbitHint, spinHint, flowHint, canvasHint, bubblesHint, starsHint, rippleHint, matchHint, patternHint, stackHint, breathHint
- Noms/taglines/descriptions/prompts des 12 expériences dans les 3 langues (noms propres EN conservés tels quels dans les 3 langues, tagline/desc/prompt traduits).

### lib/core/settings.dart (Agent 8)
- `class NovaSettings extends ChangeNotifier { NovaSettings(this._prefs); final SharedPreferences _prefs;
    static Future<NovaSettings> load();
    bool dark=true; String language='en'; bool sound=true; bool haptics=true; bool reducedMotion=false; bool reminder=false;
    Set<String> favorites={}; int sessions=0; int totalSeconds=0; String? lastExperience; // id.name
    S get strings; // S(language)
    Future<void> setDark(bool v); setLanguage(String v); setSound(bool); setHaptics(bool); setReducedMotion(bool); setReminder(bool);
    bool isFavorite(ExperienceId id); Future<void> toggleFavorite(ExperienceId id);
    Future<void> recordSession(ExperienceId id, int seconds); Future<void> clearAll();
  }` Chaque setter persiste + notifyListeners. Valeurs par défaut sûres, try/catch.

### lib/core/sound.dart (Agent 5)
- `class NovaSound { NovaSound(); bool enabled=true; Future<void> init(); Future<void> play(String name); Future<void> dispose(); }`
- Noms : 'tap','pop','chime','breath','ripple','soft'. Fichiers assets/sounds/<name>.wav générés par tools/generate_sounds.py (synthèse originale). play() ne doit jamais throw (try/catch), no-op si !enabled.
- `void novaHaptic(NovaSettings s, {bool strong=false})` dans sound.dart : HapticFeedback si s.haptics.

### lib/core/nova_theme.dart (Agent 2)
- `class NovaColors { static const navy, deepNavy, surface, surface2, cyan, gold, muted, ink, paper; }`
- `class NovaTheme { static ThemeData dark(); static ThemeData light(); }` Material 3, bleu nuit/cyan/or, aucun google_fonts (police système, fontFamilyFallback).

### lib/core/widgets.dart (Agent 2)
- `class GlassCard extends StatelessWidget {child, padding, onTap, borderColor}`
- `class PillChip extends StatelessWidget {label, selected, onTap, icon?}`
- `class GradientOrb extends StatelessWidget {color, size}` décoration premium
- `class SectionHeader extends StatelessWidget {title, subtitle?, trailing?}`

### lib/core/motion.dart (Agent 4)
- `class FadeSlideIn extends StatelessWidget {child, delay=Duration.zero, reducedMotion=false}` entrée douce, statique si reducedMotion.
- `class PressableScale extends StatefulWidget {child, onTap, reducedMotion=false, semanticLabel?}`
- `Route<T> novaRoute<T>(Widget page, {bool reducedMotion=false})` transition fondu+glissement doux (ou instantanée si reducedMotion).

### lib/experiences/experience_shell.dart (Agent 4)
- `class ExperienceShell extends StatelessWidget { required ExperienceInfo info; required NovaSettings settings; required NovaSound sound; required Widget child; String? footerText; VoidCallback? onReset; bool paused=false; VoidCallback? onTogglePause; }`
- Scaffold + AppBar (retour, titre = strings.expName, favori toggle, reset si fourni, pause si fourni, réglages → push SettingsPage(settings: settings)), fond dégradé subtil couleur expérience, description en haut, footer moments si fourni. RTL correct (pas de Positioned left/right figés sans Directionality).

### lib/experiences/exp_<id>.dart (Agent 3, 3 sous-groupes)
- Classe publique par expérience, signature EXACTE :
  `class LiquidFlowExperience extends StatefulWidget { const LiquidFlowExperience({super.key, required this.settings, required this.sound}); final NovaSettings settings; final NovaSound sound; }`
  Idem ZenGarden, SoftBubbles, LightCanvas, Orbit, PebbleStack, BreathingGlow, StarDrift, RippleTouch, ColorMatch, SlowSpin, QuietPatterns (suffixe Experience).
- Chaque widget utilise ExperienceShell, mécanique tactile réelle et distincte, aucun échec/chrono punitif, pause si animation continue, dispose propre des controllers/timers, respect reducedMotion (ralentir/figer les animations décoratives), sons via sound.play + novaHaptic(settings), textes via settings.strings uniquement.
- Fichiers : exp_liquid_flow.dart, exp_zen_garden.dart, exp_soft_bubbles.dart, exp_light_canvas.dart, exp_orbit.dart, exp_pebble_stack.dart, exp_breathing_glow.dart, exp_star_drift.dart, exp_ripple_touch.dart, exp_color_match.dart, exp_slow_spin.dart, exp_quiet_patterns.dart

### lib/features/home_page.dart (Agent 9)
- `class HomePage extends StatelessWidget { const HomePage({super.key, required this.settings, required this.sound, required this.onOpen}); final NovaSettings settings; final NovaSound sound; final void Function(ExperienceInfo) onOpen; }`
- Accueil premium : en-tête NOVA, hero, suggestion du jour (déterministe par date), sessions courtes 1/3/5 min (ouvre une expérience adaptée), recherche, catégories, favoris, grille des 12 cartes, accès réglages. État local via StatefulWidget interne si besoin (classe publique peut être StatefulWidget avec même constructeur).

### lib/features/settings_page.dart (Agent 9)
- `class SettingsPage extends StatelessWidget { const SettingsPage({super.key, required this.settings}); final NovaSettings settings; }`
- Thème, langue EN/FR/AR, son, haptiques, mouvement réduit, rappel facultatif (préférence locale seulement, aucune notification système branchée — le dire honnêtement dans le sous-titre), hors ligne, effacer les données (confirmation), version 3.0.0.

### lib/main.dart (Agent 1, intégration finale)
- Charge settings+sound, MaterialApp locale/direction RTL selon langue, thème, HomePage, navigation vers les 12 expériences, recordSession au retour.

## Règles pour tous les agents
- Ne modifier QUE son périmètre. Ne pas lancer flutter analyze/test/build (Agent 1/11 le feront) sauf Agent 10/11 sur demande du contrat. Vérifier sa syntaxe en relisant.
- Aucun texte UI codé en dur hors l10n (sauf 'NOVA', noms d'expériences via expName).
- Aucune permission, aucun réseau, aucun secret, aucun asset externe.
- Code Dart null-safe, pas d'import inutilisé, const quand possible.
- Rapport final court : fichiers créés, choix, limites honnêtes.
