# NOVA Relax Studio — Animations (V4)

> Périmètre : `lib/core/motion.dart` uniquement. Ce document décrit l'API
> publique, les tokens du design system, le respect du mouvement réduit et
> les garde-fous performance. Aucune dépendance ajoutée, 100 % Flutter.

## 1. Principes

1. **Calme par conception** : animations lentes, courtes distances, aucun
   rebond, aucun flash, aucun zoom agressif. L'animation accompagne, elle
   ne demande jamais l'attention.
2. **Mouvement réduit prioritaire** : deux sources, l'une OU l'autre suffit
   (voir §4). Quand il est actif : entrées statiques, appuis sans échelle,
   transitions de page instantanées, wrappers supprimés (zéro surcoût).
3. **Vertical uniquement** pour les entrées et les routes : lecture
   identique en LTR et en RTL (arabe), aucun `Offset` horizontal à inverser.
4. **Opacity + Transform uniquement** : pas d'animation de taille, padding,
   flou ou ombre via ces primitives (voir §6).
5. **Tokens, pas de valeurs codées en dur** aux points d'appel : durées et
   courbes viennent de `NovaMotion`.

## 2. Tokens du design system — `NovaMotion`

### Durées

| Token | Valeur | Usage |
|---|---|---|
| `NovaMotion.instant` | 0 ms | Mouvement réduit, état statique |
| `NovaMotion.press` | 160 ms | Retour d'appui (cartes, chips) |
| `NovaMotion.quickFade` | 240 ms | Fondu de contenu dans une page |
| `NovaMotion.route` | 380 ms | Transition de page aller (fondu+montée+échelle) |
| `NovaMotion.routeReverse` | 300 ms | Transition de page retour |
| `NovaMotion.fadeRoute` | 300 ms | Transition fondu seul, aller |
| `NovaMotion.fadeRouteReverse` | 240 ms | Transition fondu seul, retour |
| `NovaMotion.entrance` | 520 ms | Entrée d'un élément (hors délai de cascade) |
| `NovaMotion.cascadeStep` | 60 ms | Délai entre deux éléments en cascade |
| `NovaMotion.cascadeMaxDelay` | 360 ms | Plafond du délai de cascade |

Plafonds de sécurité (valeurs demandées bornées automatiquement) :
`maxEntranceDelay` 600 ms, `maxEntranceDuration` 900 ms,
`maxPressDuration` 320 ms, `maxCascadeStep` 120 ms.

### Courbes (aucun rebond, aucun dépassement)

| Token | Courbe | Usage |
|---|---|---|
| `NovaMotion.enter` | `easeOutCubic` | Éléments qui arrivent |
| `NovaMotion.exit` | `easeInCubic` | Éléments qui partent |
| `NovaMotion.standard` | `easeInOutCubic` | Changements d'état sur place |
| `NovaMotion.pressCurve` | `easeOutCubic` | Retour d'appui |

### Distances et échelles

| Token | Valeur | Usage |
|---|---|---|
| `NovaMotion.entranceRise` | 16 px logiques | Montée d'entrée (plafond `maxEntranceRise` 32) |
| `NovaMotion.routeRiseFraction` | 0,035 | Montée de page (3,5 % de la hauteur) |
| `NovaMotion.routeScaleBegin` | 0,985 | Échelle de départ d'une page entrante |
| `NovaMotion.coveredScale` | 0,992 | Échelle d'une page recouverte par une autre |
| `NovaMotion.pressScale` | 0,97 | Échelle d'une carte pressée (plancher `minPressScale` 0,94) |

### Helpers

```dart
// Mouvement réduit effectif : réglage in-app OU réglage système.
final bool reduced =
    NovaMotion.isReduced(context, setting: settings.reducedMotion);

// Durée neutralisée si mouvement réduit (pour AnimatedOpacity, etc.).
duration: NovaMotion.effectiveDuration(NovaMotion.quickFade, reduced: reduced),

// Raccourci système seul :
final bool osReduced = context.novaReducedMotion;
```

## 3. API publique

Compatibilité : les signatures historiques sont inchangées
(`FadeSlideIn{child, delay, reducedMotion}`,
`PressableScale{child, onTap, reducedMotion, semanticLabel}`,
`novaRoute(page, {reducedMotion})`). Tout le reste est un ajout, ou un
paramètre optionnel avec la valeur historique par défaut.

### 3.1 Transitions de page

**Recommandé — `NovaRoutes` (lit le réglage système avant de créer la route,
donc durée réellement nulle si mouvement réduit) :**

```dart
await Navigator.of(context).push(
  NovaRoutes.fadeScale<void>(
    context,
    SettingsPage(settings: settings),
    reducedMotion: settings.reducedMotion,
  ),
);

// Variante plus discrète (fondu seul) pour les surfaces secondaires :
NovaRoutes.fade<void>(context, AboutPage(...),
    reducedMotion: settings.reducedMotion);
```

`fadeScale` : fondu + montée de 3,5 % + échelle 0,985 → 1, courbe
`enter`/`exit`, et la page recouverte se tasse à 0,992 (profondeur douce).
Paramètres optionnels transmis à `PageRouteBuilder` : `settings`,
`fullscreenDialog`, `opaque`, `barrierDismissible`, `barrierColor`,
`barrierLabel`, `maintainState`.

**Historique — `novaRoute`** : mêmes visuels et mêmes paramètres optionnels.
Sans `BuildContext` à la création, il ne peut pas connaître le réglage
système à l'avance : il l'honore visuellement (page affichée statiquement)
mais l'horloge de transition tourne quand même. Les appels existants
(`main.dart`, `home_page.dart`, `experience_shell.dart`) passent déjà
`settings.reducedMotion` : comportement correct et inchangé. Migration
optionnelle vers `NovaRoutes.fadeScale` quand un contexte est disponible.

**Thème global — `NovaPageTransitionsBuilder`** : même transition via
`ThemeData.pageTransitionsTheme` (toutes plateformes). Le builder ne peut
pas changer la durée de route du framework ; `NovaRoutes` reste donc la
voie préférée dans cette app. Intégration optionnelle (agent thème/main,
hors périmètre animations) :

```dart
pageTransitionsTheme: PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android:
        NovaPageTransitionsBuilder(reducedMotion: settings.reducedMotion),
    TargetPlatform.iOS:
        NovaPageTransitionsBuilder(reducedMotion: settings.reducedMotion),
  },
),
```

### 3.2 Entrées en cascade (listes et cartes)

**Liste statique entière** — `NovaMotion.stagger` renvoie une
`List<Widget>` prête à étaler dans un `Column`/`ListView`/grille. En
mouvement réduit, les enfants sont renvoyés sans wrapper.

```dart
ListView(
  children: NovaMotion.stagger(
    <Widget>[header, hero, stats, suggestion],
    reducedMotion: settings.reducedMotion,
  ),
)
```

**Élément par élément** — `StaggeredEntrance` dérive le délai de l'index
(`NovaMotion.cascadeDelay` : 60 ms par position, plafonné à 360 ms, donc
les éléments au-delà du 7e apparaissent ensemble au lieu de défiler
indéfiniment). Adapté aux `itemBuilder` de listes/grilles :

```dart
itemBuilder: (context, index) => StaggeredEntrance(
  index: index,
  reducedMotion: settings.reducedMotion,
  child: ExperienceCard(...),
),
```

Options communes : `baseDelay`, `step`, `duration`, `rise` (bornées par les
plafonds §2). Pour une liste réordonnée dynamiquement, donner une clé stable
au `StaggeredEntrance` ; avec `NovaMotion.stagger`, les clés restent sur les
enfants.

Remplace les délais codés en dur actuels (60/120/180/220/260 ms dans
`home_page.dart`, idem `settings_page.dart`) par un index — migration
optionnelle, au rythme des agents propriétaires de ces écrans, aucun
changement de comportement visuel attendu (même pas de 60 ms).

### 3.3 Entrée unitaire — `FadeSlideIn`

Fondu + montée de 16 px en 520 ms, une seule fois, après `delay` optionnel.
Nouveaux paramètres optionnels : `duration`, `rise`, `curve` (défauts =
tokens historiques, valeurs bornées). Pour rejouer l'entrée lors d'un
remplacement de contenu, changer la `ValueKey` du widget.

### 3.4 Retour d'appui — `PressableScale`

Échelle 0,97 pendant l'appui, retour en douceur, sans ripple ni rebond.
Sémantique bouton inchangée (`semanticLabel` remplace celle de l'enfant).
Nouveaux paramètres optionnels : `pressedScale` (borné 0,94–1) et
`duration` (bornée à 320 ms). Désactivé (`onTap: null`) ou mouvement réduit
⇒ aucune échelle.

## 4. Mouvement réduit

| Source | Mécanisme | Effet |
|---|---|---|
| Réglage in-app | `settings.reducedMotion` passé en paramètre (existant, inchangé) | Entrées statiques, appuis sans échelle, routes de durée nulle |
| Réglage système (OS) | `MediaQuery.disableAnimations`, lu automatiquement | Idem ; pour les routes, durée nulle via `NovaRoutes`, affichage statique via `novaRoute` |

`NovaMotion.isReduced(context, setting: ...)` combine les deux (OU logique) :
si l'utilisateur a demandé du calme quelque part, il l'obtient partout.
Les expériences qui animent en continu (particules, rotations…) gardent leur
logique propre de ralentissement/figeage basée sur `settings.reducedMotion` ;
elles peuvent adopter `NovaMotion.isReduced` pour honorer aussi le réglage
système (hors périmètre de ce fichier).

## 5. Exemples d'intégration (à faire par les agents propriétaires)

- `home_page.dart` / `settings_page.dart` : remplacer les `delay:` codés en
  dur par `StaggeredEntrance(index: …)` ou `NovaMotion.stagger([...])`.
- Grille des 12 expériences : `StaggeredEntrance(index: index, …)` dans le
  builder de cartes — plafond de 360 ms, la grille entière est visible en
  moins d'une seconde.
- Navigation : `NovaRoutes.fadeScale(context, page, reducedMotion:
  settings.reducedMotion)` à la place de `novaRoute(...)` quand un contexte
  est disponible (durée nulle aussi sous réglage système).

Aucune de ces migrations n'est requise : l'API historique continue de
fonctionner à l'identique.

## 6. Garde-fous performance

- **Compositor uniquement** : `Opacity` + `Transform` (translate/scale).
  L'enfant est passé par le slot `child` mis en cache des builders : il
  n'est ni reconstruit ni repeint pendant l'animation. Ne jamais animer
  `width`/`height`/`padding` (layout), `BoxShadow` ou flou (repaint coûteux)
  pour une entrée ou une transition.
- **Plafonds intégrés** : durées, distances, échelles et délais de cascade
  sont bornés (§2) ; une valeur aberrante à un point d'appel ne peut pas
  produire une animation agressive ou interminable.
- **Cascade bornée** : délai maximal 360 ms quel que soit le nombre
  d'éléments. Dans une liste paresseuse très longue, les éléments construits
  au scroll animent aussi leur entrée (doux par conception) ; au-delà du
  premier écran, envisager `reducedMotion: true` ou n'animer que les
  premiers éléments.
- **Aucune boucle dans ce fichier** : les entrées jouent une fois. Les
  animations continues vivent dans les expériences, qui doivent les mettre
  en pause hors écran / en arrière-plan et les calmer en mouvement réduit.
- **Mouvement réduit = zéro surcoût** : les wrappers renvoient l'enfant tel
  quel, sans `TweenAnimationBuilder` ni couche supplémentaire.
- **`RepaintBoundary`** : à réserver, au cas par cas, aux cartes lourdes
  animées en cascade ; inutile (et coûteux en mémoire de couches) sur des
  enfants simples.
- **Transitions de route** : 3 `Transform` + 1 `Opacity` pendant 380 ms
  maximum, page jamais reconstruite. `maintainState` reste à `true` par
  défaut (retour instantané, état conservé).

## 7. Vérification suggérée (agent tests/intégration)

- Widget test : `FadeSlideIn(reducedMotion: true)` rend l'enfant sans
  `Opacity`/`Transform` ; idem avec `MediaQuery(disableAnimations: true)`.
- Widget test : `StaggeredEntrance(index: 20)` a le même délai que
  `index: 6` (plafond 360 ms) — via `NovaMotion.cascadeDelay` en unitaire.
- Unitaire : `cascadeDelay` borne index négatif, `step` excessif et
  `base` excessif ; `effectiveDuration` renvoie `Duration.zero` si réduit.
- Navigation : `NovaRoutes.fadeScale` sous `disableAnimations` a
  `transitionDuration == Duration.zero` ; `novaRoute` historique inchangé.
- Manuel (Redmi) : accueil et grille en cascade fluides, retour de page
  doux, bascule « Mouvement réduit » ⇒ tout devient statique immédiatement
  au prochain écran, RTL arabe sans décalage horizontal.
