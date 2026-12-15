# Cahier des charges — NOVA Relax Studio

> **Document de référence officiel du projet.** Il décrit ce que l'application
> doit être, ce qu'elle est réellement à la date d'écriture, et ce qui reste
> à faire. Aucune fonctionnalité n'y est présentée comme terminée si elle ne
> l'est pas : chaque affirmation renvoie à du code, des tests ou une preuve
> de lancement.
>
> - **Version concernée :** 4.2.0+8 (15 décembre 2026, corrections retours Redmi)
> - **Dépôt :** https://github.com/jobrmustapha-design/NOVA-Relax-Studio (branche `main`)
> - **Application ID Android :** `com.elaprint.novarelax` (inchangé depuis la V3, définitif)
> - **Porteur / décideur :** Mustapha (Elaprint)
> - **Documents liés :** [`MIGRATION_V4.md`](MIGRATION_V4.md) (décisions V4),
>   [`SECURITY.md`](SECURITY.md) (validation des achats), [`ARCHITECTURE.md`](ARCHITECTURE.md),
>   [`LIVRAISON.md`](LIVRAISON.md), [`../README.md`](../README.md)

---

## 1. Vision et positionnement

NOVA Relax Studio est une application Android de **mini-expériences tactiles
relaxantes** : douze expériences courtes, sans score à battre, sans minuteur
qui presse, sans échec possible. On touche, on respire, on crée, on ralentit.

- **Promesse :** « Un moment de calme, quand vous en avez besoin. »
- **Différenciation :** chaque expérience a une vraie mécanique tactile
  distincte (aucune n'est un recoloriage d'une autre), un design premium
  bleu nuit / cyan / or, trois langues dont l'arabe en RTL complet, et un
  fonctionnement hors ligne du cœur de l'application.
- **Public visé :** grand public cherchant des pauses courtes anti-stress
  (respiration, coloriage lumineux, bulles, jardin zen…), marchés
  anglophone, francophone et arabophone.
- **Origine :** première application du « Projet 2 » (portefeuille
  d'applications Android rentables lancé le 14/12/2026), choisie après une
  étude de marché Google Play : les mini-jeux relax figurent parmi les
  catégories les plus téléchargées, avec une monétisation hybride
  (publicité respectueuse + Premium) éprouvée par les leaders du genre.
  Mécaniques inspirées des succès du marché, **marques, logos et ressources
  propriétaires jamais repris** : nom, identité, sons et code sont originaux.

### Principes non négociables

1. **Qualité avant vitesse de développement**, détail du détail.
2. **Aucune fonctionnalité déclarée terminée sans implémentation et test
   réels** ; jamais un système simulé présenté comme fini.
3. **Preuves vérifiables** avant livraison : tests verts, captures inspectées
   visuellement, lancement réel de la version exacte livrée (voir §10).
4. **Zéro dépense sans accord explicite de Mustapha** (publicité,
   abonnement, frais de service, déploiement payant).
5. **Ne vendre que des fonctions réellement disponibles** ; prix affichés
   toujours issus de Google Play, jamais codés en dur.
6. **Protéger les comptes avant de les faire grandir** : règles de chaque
   plateforme vérifiées avant tout travail en masse.
7. Validation finale par Mustapha sur son téléphone (Redmi Note 12 Pro 5G) ;
   rien n'est « validé » avant son verdict.

---

## 2. Les 12 expériences

Catégories : **Fluidité (Flow) · Création (Create) · Jeu (Play) · Respiration (Breathe)**.
**Modèle d'accès décidé par Mustapha le 15/12/2026 à 22:47** (remplace
l'ancienne règle « 12 expériences gratuites ») : **5 gratuites** — Breathing
Glow, Soft Bubbles, Color Match, Liquid Flow, Ripple Touch — et **7 Premium**
— Zen Garden, Light Canvas, Orbit, Pebble Stack, Star Drift, Slow Spin,
Quiet Patterns — visibles avec cadenas Premium en Free. Toutes fonctionnent
hors ligne une fois accessibles. Chacune possède son écran propre
(`lib/experiences/exp_*.dart`), un coquillage commun (description, favori,
réinitialisation, pause/reprise pour les animations continues, compteur de
« moments » doux — jamais un score punitif ni un compte à rebours).

| # | Expérience | Catégorie | Mécanique réelle |
|---|---|---|---|
| 1 | **Liquid Flow** | Fluidité | Guider des rubans de liquide coloré du bout du doigt ; réglages vitesse et traînée |
| 2 | **Zen Garden** | Création | Poser des pierres dans le sable, tracer de lentes lignes autour d'elles, retirer une pierre |
| 3 | **Soft Bubbles** | Jeu | Toucher les bulles qui montent pour les faire éclater en douceur ; réglage de vitesse |
| 4 | **Light Canvas** | Création | Peindre des traits lumineux ; palette de couleurs, taille du pinceau, annuler, effacer |
| 5 | **Orbit** | Fluidité | Guider une lune autour d'une planète, petits mondes en orbite avec traînées ; vitesse et traînée réglables |
| 6 | **Pebble Stack** | Jeu | Poser des galets lisses un par un et construire une tour en équilibre ; ajouter/retirer un galet |
| 7 | **Breathing Glow** | Respiration | Suivre une lueur qui grandit puis s'adoucit (inspirer / retenir / expirer), pause possible |
| 8 | **Star Drift** | Fluidité | Libérer des étoiles dans un ciel nocturne lent et les regarder dériver |
| 9 | **Ripple Touch** | Fluidité | Toucher la surface de l'eau et suivre les ondulations qui s'étendent |
| 10 | **Color Match** | Jeu | Retrouver les paires de couleurs assorties à son rythme, bouton « Mélanger » |
| 11 | **Slow Spin** | Fluidité | Lancer une roue apaisante d'un geste doux et la laisser tourner puis se poser |
| 12 | **Quiet Patterns** | Jeu | Compléter un motif calme tuile par tuile, sans erreur possible, nouveau motif à la demande |

### Écran d'accueil

- En-tête NOVA + slogan, accès réglages.
- Carte « Faites une pause douce » (hero bleu nuit/cyan/or).
- Statistiques locales : nombre de séances, minutes de calme.
- **Suggestion du jour** déterministe (même suggestion pour tous un jour donné).
- Reprise de la dernière expérience (« Continuer »).
- Sessions courtes proposées (1 / 3 / 5 minutes), recherche, filtres par
  catégorie, favoris, grille des 12 cartes d'expériences.
- Bannière publicitaire ancrée en bas, **uniquement sur cet écran** (voir §7),
  étiquetée « Publicité », avec état honnête (chargement / consentement /
  échec + réessai) tant que la vraie pub n'est pas chargée.

### Réglages

Thème clair/sombre, langue (EN/FR/AR), son activé/coupé, haptiques
activées/coupées, mode mouvement réduit, préférence de rappel doux
(**préférence locale uniquement : aucune notification système n'est branchée**),
état hors ligne, effacement des données locales avec confirmation.
Favoris, séances, minutes et préférences sont stockés **uniquement sur
l'appareil** (`shared_preferences`), sans compte ni serveur.

---

## 3. Design et interfaces

- **Identité :** bleu nuit profond, cyan lumineux, accents dorés. Material 3.
- **Thèmes de base :** sombre et clair, appliqués à toute l'application.
- **4 thèmes Premium réels** (`lib/core/premium_themes.dart`), chacun avec
  palettes claire et sombre complètes :
  - *Forest* — nuit vert profond, primaire menthe ;
  - *Dusk* — crépuscule prune, primaire corail ;
  - *Deep Ocean* — bleu abyssal, primaire cyan vif ;
  - *Powder Rose* — rose poudré sur prune sombre.
- **Exigences d'interface permanentes :** aucun texte tronqué ou déformé,
  aucune superposition, contrôles jamais collés aux bords ni coupés,
  scènes animées contenues dans leur cadre (particules/bulles jamais par-dessus
  les textes), boutons de même taille, libellés lisibles. Les défauts relevés
  sur les captures V3 (titres tronqués, orbe sur le texte, bouton « Mélanger »
  coupé…) ont été corrigés en V4 ; reste mineur connu : les libellés des
  boutons Pebble Stack passent en ellipsis (« Retirer une pie… »).
- **Captures de référence :** [`docs/screenshots/`](screenshots/) — accueil +
  12 expériences (français, thème sombre) et capture du lancement réel sur
  émulateur de la 4.0.2. Toute évolution d'interface doit mettre ces captures
  à jour après inspection visuelle.
- **Accessibilité :** mode mouvement réduit (ralentit/gèle les animations
  décoratives), libellés sémantiques sur les contrôles clés, aucun texte
  intégré dans des images.

---

## 4. Langues

- **Anglais, français, arabe**, arabe en **RTL complet** (mise en page inversée).
- **Premier lancement : langue du téléphone** (fr → FR, ar → AR, sinon EN),
  sans permission de localisation ; **choix EN/FR/AR visible sur le premier
  écran d'onboarding**, persisté dès le tap et modifiable dans les réglages.
- Source unique des textes : `lib/core/l10n.dart` ; parité des clés entre les
  trois langues vérifiée par test (`test/l10n_test.dart`).
- Les noms des 12 expériences sont des noms propres conservés en anglais ;
  slogans, descriptions et consignes sont traduits.
- Contenu publiable pour les marchés anglophones en anglais ; chaque fiche
  store dans la langue de son marché (pack Google Play EN/FR/AR préparé,
  voir §11).

---

## 5. Audio et haptiques

- **6 effets sonores originaux synthétisés** (tap, pop, chime, ripple, soft,
  breath) dans `assets/sounds/`, régénérables par `tools/generate_sounds.py`.
  Aucun asset audio externe, aucune musique synthétisée bas de gamme.
- **4 ambiances sonores Premium originales** en boucle sans clic, avec fondu
  d'entrée/sortie : pluie, forêt, vagues, nuit (`ambience_*.wav`,
  générées par `tool/generate_premium_audio.py`). Non encore écoutées par une
  oreille humaine sur l'appareil de Mustapha : à valider lors de son test.
- Sons et haptiques réglables séparément dans les réglages ; l'audio est
  différé après le premier affichage et tolérant aux pannes (voir §10).

---

## 6. Modèle économique — hybride Free / Premium

Décision validée par Mustapha le 14/12/2026 (« Oui go a partir de v3 ») :
intégrer le cahier des charges business V4 dans la base V3, sans régression.
**Modèle d'accès révisé par Mustapha le 15/12/2026 à 22:47** après ses retours
Redmi : 5 expériences gratuites / 7 Premium. Ce changement remplace la règle
« 12 expériences gratuites » du plan Phase 0 v2, sur sa décision explicite.

### NOVA Free (gratuit)

- **5 expériences gratuites** (Breathing Glow, Soft Bubbles, Color Match,
  Liquid Flow, Ripple Touch), **pause du jour, série douce et onboarding
  gratuits**. Le tirage de la pause du jour Free ne propose que des
  expériences accessibles : jamais un mur Premium dans le rituel.
- Bannière publicitaire ancrée sur l'accueil uniquement.
- Publicité récompensée **facultative**, uniquement à l'initiative de
  l'utilisateur, contre un vrai bonus : **l'aperçu d'UNE expérience Premium
  pour une séance** (expiration fin de séance ou 2 h, **maximum 1 par jour**).
  Remplace l'ancien rewarded « Premium 24 h » partout.
- **Aucun paiement obligatoire**, jamais.

### NOVA Premium (payant, abonnement ou lifetime)

- **Les 7 expériences Premium**, **zéro publicité**.
- 4 thèmes Premium, 4 ambiances sonores Premium, 3 programmes guidés réels
  (Sommeil, Respiration, Concentration — `lib/features/programs_page.dart`).

### Déblocage unique (préparé, non vendu)

- Niveau d'entitlement préparé le 15/12/2026 : **12 expériences + zéro pub**
  (thèmes, ambiances et programmes restent Premium).
- **Aucun produit Play réel, aucun prix approuvé, rien dans le paywall** :
  configurable (`ExperiencesUnlockConfig.productId`, `null` = inactif),
  en attente de décision de Mustapha. Ne jamais vendre ce qui n'existe pas.
- Paywall honnête : formules, prix issus du store, restauration des achats,
  messages d'erreur explicites, aucune formule vendue si le store ne la propose pas.

### Tarifs et produits Google Play

| Formule | Produit Play Console | Tarif indicatif de lancement |
|---|---|---|
| Mensuel | `nova_premium`, base plan `monthly` (P1M) | 4,99 €/mois |
| Annuel | `nova_premium`, base plan `annual` (P1Y) | 29,99 €/an |
| À vie | `nova_premium_lifetime` (one-time non consommable) | 49,99 € une fois |

- Les tarifs sont **indicatifs** : le prix affiché à l'utilisateur est toujours
  `ProductDetails.price` renvoyé par Google Play (devise, taxes et pays du
  compte), jamais une constante du code. Une phase d'introduction éventuelle
  doit afficher aussi le prix récurrent.
- Les identifiants produits sont **immuables** une fois créés dans Play Console :
  les créer exactement comme ci-dessus (`lib/business/products.dart` est la
  source unique de vérité côté code).
- **État réel :** ces produits **n'existent pas encore dans Play Console**.
  Aucun achat réel n'a été testé. Tant qu'ils ne sont pas créés, le paywall
  désactive proprement les formules absentes et l'app reste en mode gratuit.

---

## 7. Règles Billing et publicité (contractuelles)

### Google Play Billing (`in_app_purchase` 3.3.2)

- Premium accordé **si et seulement si** un abonnement actif validé **ou**
  l'achat à vie validé existe ; révoqué à expiration, remboursement ou révocation.
- **Jamais un booléen local comme preuve d'achat.** Le droit (entitlement) est
  dérivé des achats validés (`lib/business/entitlement.dart`).
- États gérés : achat en attente (pending), renouvellements, restauration,
  erreurs store, store indisponible ou muet — dans tous les cas l'app reste
  utilisable en mode gratuit, sans crash (durcissement 4.0.1, §10).
- Validation serveur : un Worker Cloudflare est **prêt à déployer** dans
  `server/` (validation via Play Developer API, notifications RTDN, assertion
  signée Ed25519, smoke test 10 scénarios, voir [`SECURITY.md`](SECURITY.md)).
  Il n'est **pas déployé** (aucun coût sans autorisation) ; en attendant, la
  validation d'achat est locale et provisoire.
- Aucun paiement simulé, aucun faux revenu, aucune fonctionnalité Premium
  factice : tout ce qui est vendu existe et fonctionne dans l'app.

### AdMob et consentement (`google_mobile_ads` 8.0.0, UMP)

- **État réel : identifiants de TEST Google uniquement** (App ID de test dans
  le manifest, unités bannière/rewarded de test dans
  `lib/business/ads_config.dart`). Zéro revenu tant que les identifiants de
  production de Mustapha ne sont pas branchés ; ne jamais réutiliser les
  unités d'une autre application (ex. FROST RUN).
- Consentement UMP quand requis, avant tout chargement publicitaire ;
  politique publicitaire testée unitairement (`test/ads_policy_test.dart`).
- **Interdictions permanentes :** jamais de publicité pendant une session/
  expérience, jamais au lancement, jamais d'interstitiel imposé, aucun clic
  artificiel ou incité, rien près des contrôles tactiles, aucune publicité
  trompeuse. Rewarded uniquement sur action explicite, bonus réel (aperçu
  d'une expérience Premium, une séance, 1/jour, récompense seulement après
  visionnage complet).
- **Premium et déblocage unique = zéro publicité.** L'aperçu rewarded ne
  supprime pas la bannière d'accueil.
- **Cause du bug « clic pub sans réponse » (Redmi 15/12/2026), corrigée en
  4.2.0 :** timeout de 15 s couvrant tout le flux UMP formulaire compris
  (SDK jamais initialisé si le choix prenait plus longtemps, aucun réessai),
  bannière à hauteur zéro au bas d'une liste défilante et masquée
  définitivement au premier échec, bouton rewarded répondant par une erreur
  d'achat générique quand la vidéo n'était pas préchargée. Le flux UMP
  lui-même est inchangé : aucun contournement du consentement.

### Permissions Android (minimales, justifiées dans le manifest)

- `INTERNET` — chargement AdMob + Billing uniquement ; les expériences n'en ont pas besoin.
- `com.google.android.gms.permission.AD_ID` — identifiant publicitaire AdMob
  (déclaré explicitement pour aligner le formulaire Data safety).
- `com.android.vending.BILLING` — fusionnée automatiquement par le plugin,
  jamais déclarée à la main.
- Rien d'autre : ni localisation, contacts, stockage, caméra, micro, notifications.
- Cœur **100 % hors ligne** : expériences, préférences et progression sans réseau ;
  en mode avion, seules la publicité et les achats sont indisponibles.

---

## 8. Technique

- **Flutter** (stable en CI ; développé contre Flutter 3.51 / Dart 3.14),
  Material 3, environ 15 000 lignes de Dart (`lib/`), Android d'abord
  (le code Dart est portable ; aucune cible iOS compilée à ce jour).
- **Structure :** `lib/main.dart` (entrée, filet anti-crash), `lib/core/`
  (thèmes, i18n, réglages, son, widgets, motion), `lib/experiences/`
  (12 expériences + coquillage), `lib/features/` (accueil, programmes,
  réglages), `lib/business/` (produits, Billing, entitlement, paywall,
  publicité), `server/` (validation d'achats, non déployé), `test/`
  (10 fichiers), `tool/` + `tools/` (générateurs audio/icône, captures).
- **Dépendances :** `shared_preferences`, `audioplayers`,
  `in_app_purchase` 3.3.2, `google_mobile_ads` 8.0.0, `cupertino_icons`.
  `pubspec.lock` commité volontairement (application, pas bibliothèque :
  mêmes versions en local et en CI).
- **Android :** compileSdk/targetSdk 36, minSdk 24 (défauts Flutter, requis
  par `google_mobile_ads` 8.0.0), Java 17 côté Gradle, JDK 21 en CI.
- **Signature :** aucun keystore ni `key.properties` dans le dépôt (secrets
  ignorés par git). Les APK/AAB release actuels sont signés avec la **clé
  debug** : test personnel uniquement, **non publiables sur Google Play**.
  Le keystore de production sera créé et conservé par Mustapha, hors dépôt.
- **CI GitHub Actions** (`.github/workflows/build.yml`) à chaque push sur
  `main` : `pub get`, `analyze`, `test`, APK debug, APK release minifié,
  AAB, publication en Release de test, puis **smoke test émulateur**
  (voir §10). Le tag de Release est codé en dur dans le workflow
  (`v4.0.2-test` à ce jour) : le mettre à jour à chaque version livrée.

---

## 9. Qualité et tests

- `flutter analyze` : **aucun problème** exigé avant tout commit livré.
- `flutter test` : **130/130 verts** en 4.0.2 (expériences, i18n et parité des
  clés, thèmes, réglages, politique publicitaire, Billing/entitlement,
  fonctions Premium, durcissement du démarrage, smoke V4).
- Toute correction de bug s'accompagne d'un test de régression quand c'est
  possible (ex. `test/startup_hardening_test.dart`).
- Captures d'interface inspectées visuellement avant envoi à Mustapha ;
  défauts signalés honnêtement, jamais masqués.
- Aucun secret réel dans le dépôt ni dans l'historique (scan effectué) ;
  secrets uniquement via saisie sécurisée, jamais dans le chat ni dans le code.

---

## 10. Leçons des crashs 4.0.0 / 4.0.1 — règles obligatoires

Historique réel, à ne jamais répéter :

1. **4.0.0 (14/12/2026)** livrée après tests et CI verts, mais **sans aucun
   test de lancement sur appareil ou émulateur** → crash systématique au
   lancement sur le Redmi de Mustapha.
2. **4.0.1 (15/12/2026)** : durcissement Dart du démarrage (Billing, publicité,
   audio et réglages tolérants aux pannes, filet global anti-crash) sur une
   cause supposée — mais le crash persistait, car il était **natif, avant tout
   code Dart**.
3. **Cause prouvée par les captures de Mustapha** (pile d'erreur Xiaomi) :
   `InitializationProvider` → `WorkManagerInitializer` → échec de création de
   `androidx.work.impl.WorkDatabase`. WorkManager (dépendance transitive de
   `google_mobile_ads`) instancie sa base Room par réflexion
   (`WorkDatabase_Impl`) ; **R8 en release avait supprimé/renommé
   l'implémentation générée**, et aucun `proguardFiles` n'était branché dans
   `android/app/build.gradle.kts`.
4. **4.0.2 (15/12/2026)** : `android/app/proguard-rules.pro` avec keeps ciblés
   WorkManager/Room, minification R8 explicite, retrait de
   `WorkManagerInitializer` rejeté et documenté (le SDK Ads peut appeler
   `WorkManager.getInstance()`), classes vérifiées présentes sous leurs vrais
   noms dans le dex de l'APK release.

### Règles qui en découlent (permanentes)

- **Règles ProGuard/R8 obligatoires** pour toute classe instanciée par
  réflexion (WorkManager, Room et `*_Impl`, startup, SDK publicité/Billing).
  Ne jamais retirer `proguard-rules.pro` ni désactiver la minification pour
  « faire passer » un build sans comprendre l'impact.
- **Smoke test émulateur obligatoire avant toute livraison** : installer
  l'**APK release minifié exact** qui sera livré, le lancer, vérifier le
  processus vivant après 25 s, logcat sans `FATAL EXCEPTION` ni signature
  `WorkDatabase`, capture d'écran inspectée. C'est intégré à la CI
  (job `emulator-smoke`, émulateur API 29) et ses preuves (logcat, capture)
  sont publiées avec la Release de test.
- **Le test de Mustapha sur son Redmi reste le juge final** : « prouvé sur
  émulateur » ne vaut jamais « corrigé sur Redmi » avant sa confirmation.
  Au 15/12/2026, la 4.0.2 est prouvée sur émulateur et **en attente de son
  test sur l'appareil réel**.
- Une cause supposée n'est pas une cause prouvée : demander la pile d'erreur
  réelle (capture « Voir le résumé » ou logcat) avant de conclure.

---

## 11. État réel au 15 décembre 2026 (4.2.0+8, en attente du test Redmi)

### Terminé et prouvé

- 12 expériences aux mécaniques distinctes (5 gratuites / 7 Premium),
  pause du jour et série douce gratuites, accueil complet, réglages,
  favoris/sessions/progression locaux, hors ligne.
- Design bleu nuit/cyan/or, thèmes clair/sombre + 4 thèmes Premium appliqués.
- EN/FR/AR complets avec RTL, parité des clés testée.
- 6 effets sonores + 4 ambiances Premium originaux, haptiques réglables.
- 3 programmes guidés réels (Premium), aperçu rewarded d'une expérience
  Premium pour une séance (1/jour, 2 h max).
- Billing intégré (produits, pending, expiration, restauration, erreurs),
  entitlement dérivé des achats validés, 31 tests dédiés.
- AdMob + consentement UMP intégrés en identifiants de test, politique
  publicitaire testée, Premium sans publicité.
- Backend de validation d'achats prêt à déployer (non déployé).
- Démarrage durci : aucun service (Billing, publicité, audio, réglages) ne
  peut plus fermer l'application.
- Crash R8/WorkManager corrigé, lancement de l'APK release minifié prouvé
  sur émulateur en CI (accueil affiché, aucun crash, processus vivant).
- `flutter analyze` propre, tests verts (nombre exact dans le rapport de
  livraison 4.2.0), CI verte, dépôt GitHub à jour.
- Pack Google Play préparé (fiches EN/FR/AR aux limites Play, ordre des
  captures, brief feature graphic, produits à créer, unités AdMob à créer,
  brouillon de politique de confidentialité, réponses Data safety de départ).

### Partiel / honnête

- Rappel quotidien : préférence locale sans notification système.
- Ambiances Premium non encore écoutées par une oreille humaine.
- URLs légales du paywall (conditions, confidentialité) à brancher sur des
  pages hébergées.
- Validation d'achat locale provisoire tant que le backend n'est pas déployé.
- Libellés des boutons Pebble Stack en ellipsis (défaut mineur connu).
- Aucune cible iOS compilée ; Android uniquement à ce jour.

### Bloqué — reste du côté de Mustapha

1. **Test de la 4.0.2 sur son Redmi** et verdict (validation finale).
2. **Décision du titre de fiche Play** : « Nova Relax: Calm Mini Games »
   recommandé (Play refuse les titres tout en majuscules hors marque établie ;
   le nom dans l'app resterait « NOVA Relax Studio ») ou garder
   « NOVA Relax Studio ». Aucune application Play portant exactement ce nom
   n'a été trouvée lors de la vérification du 14/12, sans garantie d'homonyme.
3. **Compte Google Play Console** (25 $) et création des produits
   `nova_premium` (base plans `monthly`/`annual`) et `nova_premium_lifetime`,
   prix par pays, testeurs licence.
4. **App ID et unités AdMob de production** + message de consentement UMP
   configuré, à brancher à la place des identifiants de test.
5. **Keystore de production** (créé et conservé par Mustapha, hors dépôt)
   et Play App Signing.
6. Politique de confidentialité hébergée, formulaire Data safety validé,
   test fermé Play si le compte l'exige (12 testeurs / 14 jours).

Aucune dépense ne sera engagée sans son accord explicite, y compris pour le
déploiement du backend de validation.

---

## 12. Feuille de route

1. **Validation Redmi de la 4.0.2** par Mustapha ; corrections d'après ses
   retours (interface, audio, sensations) en priorité absolue.
2. **Mise en production monétisation** dès ses comptes prêts : produits Play,
   identifiants AdMob réels, keystore, politique de confidentialité, Data
   safety, achat de test avec testeur licence, déploiement du backend de
   validation si autorisé.
3. **Publication Google Play** avec le pack préparé ; suivi des premiers
   signaux (installations, rétention, avis) sans promesse de revenus :
   sans budget publicitaire, la croissance passe par l'ASO et les contenus.
4. **Itérations qualité** : nouvelles expériences ou programmes uniquement
   réels et testés, captures et ce cahier des charges mis à jour à chaque
   version, smoke émulateur release à chaque livraison.
5. **Application n°2 du portefeuille** (block puzzle zen recommandé par
   l'étude de marché) en réutilisant le socle éprouvé, une fois NOVA validée
   et publiée.

---

## 13. Gouvernance du document

- Ce cahier des charges est la **référence officielle** : toute évolution du
  produit (fonctionnalité, prix, règle publicitaire, exigence qualité) y est
  consignée dans le même commit que le code correspondant.
- En cas d'écart entre ce document et le code, corriger le document ou
  signaler l'écart — jamais laisser une promesse non tenue dans le texte.
- Historique des versions : V3 Pro (14/12/2026, 12 expériences, 35 tests),
  V4 Pro Business 4.0.0 (14/12, hybride Free/Premium, 125 tests),
  4.0.1 (15/12, durcissement démarrage, 130 tests),
  4.0.2 (15/12, correctif R8/WorkManager + smoke émulateur prouvé).
