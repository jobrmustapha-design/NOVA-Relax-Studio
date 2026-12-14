# NOVA Relax Studio V3 Pro — Architecture

> Version 3.0.0+3 · `applicationId` : `com.elaprint.novarelax` · Flutter 3.51 / Dart 3.14
> Référence d'intégration : [`CONTRACT.md`](CONTRACT.md) (signatures figées, périmètres par agent).
> Ce document décrit la structure, les flux, les règles offline-first et de performance.
> Il ne remplace pas le contrat : en cas de divergence, le contrat fait foi.

## 1. Principes

1. **Offline-first, zéro réseau.** Aucun appel HTTP, aucune police téléchargée,
   aucun asset distant, aucune permission réseau. L'app fonctionne entièrement
   hors ligne, dès le premier lancement, en mode avion.
2. **Zéro compte, zéro secret.** Aucune authentification, aucune clé d'API,
   aucune télémétrie. Les seules données persistées sont locales (préférences).
3. **Dépendances minimales.** Trois paquets runtime seulement (voir §6).
   Chaque dépendance ajoutée doit être justifiée et approuvée (Agent 1).
4. **Contrats figés, modules découplés.** Les agents travaillent en parallèle
   sur des périmètres exclusifs ; les signatures publiques du contrat ne
   changent pas sans accord de l'Agent 1 (intégration).
5. **Calme par conception.** Aucune mécanique punitive (pas d'échec, pas de
   chrono qui sanctionne), respect du mouvement réduit, sons doux optionnels,
   haptiques désactivables.
6. **Trilingue natif.** EN / FR / AR avec RTL correct pour l'arabe, dès la
   conception — pas un ajout tardif.

## 2. Structure du projet

```
nova_relax_studio/
├── pubspec.yaml                  # dépendances + assets (Agent 6)
├── analysis_options.yaml         # flutter_lints + règles strictes (Agent 6)
├── assets/
│   └── sounds/                   # tap/pop/chime/breath/ripple/soft (.wav)
│                                 # synthèse originale : tools/generate_sounds.py
├── docs/
│   ├── CONTRACT.md               # contrat d'intégration (Agent 1)
│   └── ARCHITECTURE.md           # ce document (Agent 6)
├── lib/
│   ├── main.dart                 # bootstrap + MaterialApp + navigation (Agent 1)
│   ├── core/                     # fondations partagées, sans logique d'écran
│   │   ├── experience.dart       # ExperienceId, ExperienceInfo, kExperiences
│   │   ├── l10n.dart             # S : chaînes EN/FR/AR, fallback EN puis clé
│   │   ├── settings.dart         # NovaSettings (ChangeNotifier + persistance)
│   │   ├── sound.dart            # NovaSound (audioplayers) + novaHaptic()
│   │   ├── nova_theme.dart       # NovaColors + NovaTheme.dark()/light() (M3)
│   │   ├── widgets.dart          # GlassCard, PillChip, GradientOrb, SectionHeader
│   │   └── motion.dart           # FadeSlideIn, PressableScale, novaRoute()
│   ├── experiences/              # les 12 expériences tactiles
│   │   ├── experience_shell.dart # coquille commune (Scaffold, AppBar, favori…)
│   │   └── exp_<id>.dart         # un fichier par expérience (voir §8)
│   └── features/                 # écrans hors expériences
│       ├── home_page.dart        # accueil : hero, suggestion, recherche, grille
│       └── settings_page.dart    # thème, langue, son, haptiques, données…
├── test/                         # tests widget/unitaires (Agents 10/11)
└── tools/
    └── generate_sounds.py        # génération des .wav (aucun asset externe)
```

Règles de rangement :

- `core/` ne dépend ni de `experiences/` ni de `features/`.
- `experiences/` et `features/` dépendent de `core/`, jamais l'inverse.
- Une expérience = un fichier autonome `exp_<id>.dart` ; pas d'import croisé
  entre expériences (le code partagé remonte dans `core/` ou le shell).
- Aucun texte d'interface codé en dur hors `l10n.dart` (exceptions : `NOVA`,
  noms d'expériences via `strings.expName(id)`).

## 3. Modèle d'expérience

Le catalogue est une donnée, pas du code d'écran :

- `ExperienceId` : enum des 12 identifiants stables (`liquidFlow`,
  `zenGarden`, `softBubbles`, `lightCanvas`, `orbit`, `pebbleStack`,
  `breathingGlow`, `starDrift`, `rippleTouch`, `colorMatch`, `slowSpin`,
  `quietPatterns`). Ces noms servent aussi de clés de persistance
  (`id.name` dans les favoris et `lastExperience`) : **ne jamais les renommer**
  après publication, sous peine de perdre les favoris des utilisateurs.
- `ExperienceInfo { id, icon, color, category }` avec
  `category ∈ {flow, create, play, breathe}`.
- `kExperiences` : liste constante des 12, dans l'ordre d'affichage.
- `experienceById(id)` : résolution id → info.

L'accueil, la recherche, les catégories, les favoris et la suggestion du jour
lisent tous cette même liste : ajouter une expérience au catalogue la rend
visible partout sans toucher aux écrans (voir §8 pour la procédure complète).

## 4. Flux de données

Pas de framework d'état externe (pas de Provider/Riverpod/Bloc) : deux objets
partagés, créés une fois au démarrage et passés explicitement par constructeur.
C'est volontaire : l'arbre est petit, les dépendances restent visibles et
testables, et aucune dépendance supplémentaire n'est nécessaire.

```
main()
  │
  ├─ NovaSettings.load()          SharedPreferences → état en mémoire
  ├─ NovaSound().init()           prépare le lecteur audio local
  │
  └─ MaterialApp
       ├─ theme / darkTheme       NovaTheme.dark() / light()
       ├─ locale + Directionality selon settings.language (RTL si 'ar')
       └─ HomePage(settings, sound, onOpen)
            │  onOpen(info)
            ▼
          <Exp>Experience(settings, sound)   via novaRoute()
            └─ ExperienceShell(info, settings, sound, child…)
       Au retour d'une expérience :
          settings.recordSession(id, secondes)  → persistance + notify
```

### 4.1 État et persistance — `NovaSettings`

- `NovaSettings extends ChangeNotifier`, construit sur `SharedPreferences`.
- Champs : `dark`, `language` (`en`/`fr`/`ar`), `sound`, `haptics`,
  `reducedMotion`, `reminder`, `favorites` (`Set<String>` d'`id.name`),
  `sessions`, `totalSeconds`, `lastExperience`.
- Chaque setter : met à jour le champ, **persiste**, puis `notifyListeners()`.
  L'UI écoute via `ListenableBuilder`/`AnimatedBuilder` (ou équivalent du SDK)
  sur les zones concernées — pas de reconstruction globale inutile (§7).
- `settings.strings` expose `S(language)` : tout texte passe par là.
- Valeurs par défaut sûres et lectures en `try/catch` : une préférence
  corrompue ou d'une ancienne version ne doit jamais empêcher le démarrage ;
  on retombe sur le défaut.
- `clearAll()` efface les données locales (avec confirmation dans l'UI).
- Le rappel (`reminder`) est une **préférence locale seulement** : aucune
  notification système n'est branchée en V3, et l'UI le dit honnêtement.

### 4.2 Localisation — `S`

- `S(code).t(key)` avec fallback : langue demandée → anglais → clé elle-même.
  Un trou de traduction dégrade en anglais, jamais en crash ni en vide.
- `expName/expTagline/expDesc/expPrompt(id)` : noms propres EN conservés dans
  les 3 langues, tagline/description/prompt traduits.
- `isRtl` vrai pour `ar` ; `main.dart` pose la `Directionality` en conséquence.
  Dans les écrans : pas de `Positioned(left:/right:)` figé sans tenir compte
  de la direction — préférer `start`/`end` (`EdgeInsetsDirectional`,
  `AlignmentDirectional`, `PositionedDirectional`).

### 4.3 Son et haptiques — `NovaSound`

- `play(name)` pour `tap`, `pop`, `chime`, `breath`, `ripple`, `soft` ;
  fichiers `assets/sounds/<name>.wav` synthétisés localement
  (`tools/generate_sounds.py`), déclarés dans `pubspec.yaml`.
- `play()` ne lève **jamais** : `try/catch` interne, no-op si `!enabled`.
  Un échec audio ne doit jamais casser une interaction.
- `enabled` est synchronisé avec `settings.sound` par l'intégration.
- `novaHaptic(settings, {strong})` : `HapticFeedback` du SDK si
  `settings.haptics`. Aucune permission requise.

### 4.4 Navigation

- Navigation impérative simple (`Navigator.push`) avec `novaRoute()` :
  fondu + glissement doux, transition instantanée si `reducedMotion`.
- Pas de routeur déclaratif : 3 niveaux d'écran (accueil → expérience /
  réglages) ne le justifient pas.
- La durée de session est mesurée par l'intégration autour de la navigation
  et enregistrée au retour via `recordSession`.

## 5. Offline-first

- **Aucun réseau, nulle part** : pas de `http`, pas de police distante
  (police système + `fontFamilyFallback`), pas d'image distante, pas
  d'analytics. Le manifeste Android n'a pas besoin de la permission INTERNET
  pour le fonctionnement de l'app.
- **Assets embarqués** : seuls les 6 sons `.wav` locaux, déclarés dans le
  `pubspec.yaml` (`assets/sounds/`). Icônes : Material Icons du SDK
  (`uses-material-design: true`) et `cupertino_icons`.
- **Données locales uniquement** : `SharedPreferences` (réglages, favoris,
  compteurs de sessions). Rien ne quitte l'appareil ; la note de
  confidentialité de l'UI peut l'affirmer sans réserve.
- Conséquence produit : démarrage instantané, comportement identique en mode
  avion, aucune surface d'attaque réseau, aucune conformité RGPD lourde
  (pas de collecte), aucun coût serveur.

## 6. Dépendances

### 6.1 Dépendances retenues (V3)

| Paquet | Version | Rôle | Justification |
|---|---|---|---|
| `flutter` (SDK) | — | UI, animations, haptiques, thème M3 | socle |
| `cupertino_icons` | `^1.0.9` | icônes iOS de secours | convention Flutter, poids négligeable, évite les glyphes manquants |
| `shared_preferences` | `^2.5.6` | persistance locale des réglages/favoris/sessions | plugin officiel, stockage clé-valeur suffisant — une base SQL serait disproportionnée |
| `audioplayers` | `^6.8.1` | lecture des sons locaux `.wav` | lecture d'assets simple et fiable ; le SDK seul ne lit pas d'audio |
| `flutter_test` (dev) | SDK | tests | socle |
| `flutter_lints` (dev) | `^6.0.0` | règles d'analyse officielles | qualité/performance, zéro impact runtime |

Versions épinglées sur celles présentes dans le cache pub de la machine de
build (contrat) : le build ne dépend pas d'un téléchargement au moment de la
compilation. Toute nouvelle dépendance exige l'accord de l'Agent 1.

### 6.2 Dépendances retirées par rapport à la V2

La V2 (`nova_relax_studio_v2_pro/pubspec.yaml`) déclarait quatre paquets
supprimés en V3 :

| Paquet V2 | Raison du retrait |
|---|---|
| `google_fonts ^6.2.1` | **Incompatible offline-first** : télécharge les polices au runtime (réseau, premier lancement dégradé, empreinte de confidentialité). Remplacé par la police système + `fontFamilyFallback` dans `nova_theme.dart`. C'est le retrait le plus important. |
| `flutter_animate ^4.5.0` | **Inutilisé / redondant** : les animations V3 (entrée douce, échelle au toucher, transitions de route, animations des expériences) sont couvertes par le SDK (`AnimationController`, `Tween`, `AnimatedBuilder`, `CustomPainter`) via `core/motion.dart`. Retirer la dépendance réduit la surface de maintenance et force le respect de `reducedMotion` dans notre propre code. |
| `confetti ^0.8.0` | **Inutilisé et hors ton** : aucun effet confetti n'est prévu dans les 12 expériences V3 (ambiance calme, pas de célébration bruyante). Si un effet de particules est un jour voulu, il se fera en `CustomPainter` local, cohérent avec les autres expériences. |
| `flutter_svg ^2.0.10+1` | **Inutilisé** : aucun asset SVG dans la V3 ; icônes Material/Cupertino et dessins `CustomPainter` suffisent. Évite aussi le coût de parsing SVG au runtime. |

Bénéfices : APK plus léger, build reproductible hors ligne, moins de risques
de rupture lors des montées de version Flutter, audit de confidentialité
trivial (aucun paquet ne parle au réseau).

Les autres versions ont été relevées au passage : `cupertino_icons`
`^1.0.8 → ^1.0.9`, `shared_preferences` `^2.3.2 → ^2.5.6`,
`flutter_lints` `^5.0.0 → ^6.0.0`, et `audioplayers ^6.8.1` a été ajouté
(sons locaux, absent en V2). `version: 2.0.0+2 → 3.0.0+3` ; SDK inchangé
(`>=3.3.0 <4.0.0`).

## 7. Performance

Cible : 60 fps sur appareils modestes, démarrage rapide, mémoire stable
pendant les sessions longues. Règles appliquées dans tout le code :

### 7.1 Reconstructions ciblées

- `const` partout où c'est possible (constructeurs, littéraux) — vérifié par
  les lints `prefer_const_*`.
- Écouter `NovaSettings` au plus près des widgets concernés
  (`ListenableBuilder` local) plutôt qu'à la racine : changer un favori ne
  reconstruit pas toute la grille.
- Animations continues : `AnimatedBuilder`/`CustomPaint` avec `child` fixe
  passé en paramètre pour ne pas reconstruire le sous-arbre statique à
  chaque frame ; ne repeindre que via `repaint` du `CustomPainter` ou un
  `ValueNotifier` dédié quand c'est pertinent.
- `RepaintBoundary` autour des zones animées en continu (canvas des
  expériences, orbes décoratifs) pour isoler leur repeinture du reste de
  l'écran (AppBar, textes, boutons ne se repeignent pas à chaque frame).
- Listes/grilles : constructeurs paresseux (`GridView.builder`,
  `ListView.builder`) dès que le nombre d'éléments peut grandir ; la grille
  des 12 expériences reste légère mais suit la même règle.

### 7.2 Cycle de vie et dispose

- Tout `AnimationController`, `Timer`, `StreamSubscription` créé dans un
  `State` est libéré dans `dispose()` — sans exception. Lints
  `cancel_subscriptions` et `close_sinks` en garde-fous.
- Les timers périodiques des expériences sont annulés en pause et au
  `dispose` ; aucune animation ne tourne hors écran (pas de fuite CPU/batterie
  quand l'utilisateur est revenu à l'accueil).
- `NovaSound.dispose()` libère le lecteur audio à la fermeture de l'app.
- Vérifier `mounted` avant tout `setState` après un `await`.

### 7.3 Rendu et dessin

- Expériences dessinées en `CustomPainter` plutôt qu'en empilement de
  centaines de widgets : un seul nœud de rendu, repeinture maîtrisée.
- `shouldRepaint` honnête : ne repeindre que si un paramètre visuel a changé.
- Éviter les `Opacity`/`ClipRRect` animés sur de grandes surfaces (coût de
  compositing) ; préférer des couleurs alpha ou des dégradés pré-calculés.
- Ombres et flous (`BackdropFilter`, grosses `BoxShadow`) réservés aux
  surfaces statiques ou petites — ce sont les effets les plus coûteux sur
  GPU modestes.
- Images : aucune image bitmap lourde ; dégradés, formes et icônes
  vectorielles du SDK uniquement.

### 7.4 Démarrage et mémoire

- Bootstrap minimal : charger les préférences, préparer l'audio, afficher.
  Aucun travail lourd synchrone avant le premier frame.
- Pas de pré-chargement des 12 expériences : chacune n'est instanciée qu'à
  l'ouverture et libérée au retour.
- État borné : compteurs et favoris seulement ; aucun historique illimité
  n'est conservé (pas de croissance mémoire/stockage dans le temps).

### 7.5 Mouvement réduit et pause

- `reducedMotion` ralentit ou fige les animations décoratives et rend les
  transitions instantanées (`motion.dart`) : accessibilité et économie de
  batterie/GPU à la fois.
- Chaque expérience à animation continue expose une pause (via le shell) ;
  en pause, les controllers/timers sont arrêtés, pas seulement masqués.

### 7.6 Analyse statique

`analysis_options.yaml` inclut `flutter_lints` (règles officielles) plus
quelques lints de performance/qualité
(`avoid_print`, `prefer_const_*`, `use_super_parameters`, …). Objectif :
zéro avertissement avant livraison (vérification par les Agents 1/11 —
`flutter analyze` / `flutter test` ne sont pas lancés par chaque agent).

## 8. Ajouter une expérience

Procédure complète (exemple fictif : « Mist Walk », id `mistWalk`) :

1. **Catalogue** (`lib/core/experience.dart`) : ajouter `mistWalk` à
   `ExperienceId` (**à la fin** de l'enum, jamais au milieu, pour ne pas
   perturber les valeurs existantes) et son `ExperienceInfo` (icône,
   couleur, catégorie) à la fin de `kExperiences` — ou à la position
   d'affichage voulue dans la liste.
2. **Textes** (`lib/core/l10n.dart`) : ajouter nom/tagline/description/prompt
   en EN, FR et AR, plus les clés d'interface propres à la mécanique
   (compteurs, hints…) dans les trois langues. Aucun texte en dur dans
   l'écran.
3. **Écran** (`lib/experiences/exp_mist_walk.dart`) : créer
   `MistWalkExperience extends StatefulWidget` avec la signature exacte du
   contrat :
   `const MistWalkExperience({super.key, required this.settings, required this.sound})`.
   Le widget rend un `ExperienceShell(info, settings, sound, child: …)` et
   implémente une mécanique tactile réelle et distincte :
   - aucun échec, aucun chrono punitif ;
   - pause si animation continue (`paused`/`onTogglePause` du shell) ;
   - `dispose()` propre de tous les controllers/timers ;
   - respect de `settings.reducedMotion` ;
   - sons via `sound.play(...)`, haptiques via `novaHaptic(settings)` ;
   - textes uniquement via `settings.strings` ;
   - mise en page RTL-correcte (directionnel, pas de left/right figé).
4. **Navigation** (`lib/main.dart`, Agent 1) : brancher l'id sur le widget
   dans le routage des expériences. L'accueil, la recherche, les catégories
   et les favoris la prennent en charge automatiquement via `kExperiences`.
5. **Sons** (si nouveau son) : générer le `.wav` via
   `tools/generate_sounds.py` dans `assets/sounds/` (synthèse originale,
   aucun asset externe) et l'exposer dans `NovaSound`. Le dossier est déjà
   déclaré dans `pubspec.yaml`, rien à y changer.
6. **Vérifier** : relire la syntaxe, contrôler les imports (aucun inutilisé),
   puis laisser les Agents 1/11 lancer `flutter analyze` et les tests.
   Ajouter un test widget minimal (ouverture, interaction, pause, retour)
   dans `test/`.

Aucune étape ne requiert de nouvelle dépendance ni de réseau : si une idée
d'expérience semble en exiger, c'est un signal pour en discuter avec
l'Agent 1 avant d'écrire le code.

## 9. Limites connues (honnêtes)

- Le rappel est une préférence locale sans notification système branchée.
- Pas de synchronisation entre appareils (conséquence assumée du
  zéro-compte / offline-first) : favoris et statistiques vivent sur
  l'appareil et disparaissent avec `clearAll()` ou la désinstallation.
- `SharedPreferences` convient aux petits réglages ; si un jour un historique
  riche est voulu, il faudra réévaluer (fichier local ou base embarquée) —
  toujours sans réseau par défaut.
