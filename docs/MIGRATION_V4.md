# NOVA Relax Studio — Migration V4 (business)

> Document historique de la migration V4 (14/12/2026). État actuel et référence officielle : [`CAHIER_DES_CHARGES.md`](CAHIER_DES_CHARGES.md).
>
> Date : 14 décembre 2026 · Version : **4.0.0+4** · applicationId inchangé :
`com.elaprint.novarelax`

## 1. Décision de base

La V4 est construite **sur la base V3 Pro** (12 expériences, EN/FR/AR + RTL,
thèmes clair/sombre, sons synthétisés originaux, hors-ligne), et non en
repartant du prototype « V2 Pro ». Le cahier des charges V4 reprend de ce
prototype la partie commerciale (écran NOVA Premium, identifiants de produits
centralisés, politique publicitaire respectueuse, prix indicatifs) et la
branche pour de vrai sur la V3 :

- `in_app_purchase` pour Google Play Billing (abonnements + achat à vie) ;
- `google_mobile_ads` pour AdMob (bannière / rewarded, jamais pendant une
  expérience) ;
- couche `lib/business/` (droits Premium, paywall, politique et config ads).

Le prototype V2 reste une **référence**, pas une base de code : ses écrans et
sa configuration commerciale ont servi de spécification, son `main.dart`
unique n'a pas été repris.

## 2. Ce qui a changé dans le périmètre Android / CI / docs

| Fichier | Changement V4 |
|---|---|
| `pubspec.yaml` | version `4.0.0+4` ; ajout `in_app_purchase: ^3.3.2` et `google_mobile_ads: ^8.0.0` ; assets inchangés (`assets/sounds/`, les nouvelles ambiances `.wav` y sont déjà ; aucun nouveau dossier audio premium n'existe, donc rien à déclarer — déclarer un dossier inexistant casserait le build) |
| `pubspec.lock` | régénéré par `flutter pub get` (résolution vérifiée : `in_app_purchase` 3.3.2 / `in_app_purchase_android` 0.5.5, `google_mobile_ads` 8.0.0) |
| `android/app/src/main/AndroidManifest.xml` | permissions `INTERNET` + `AD_ID` (justifiées en commentaire), meta-data AdMob avec l'**App ID de test Google** et avertissement de remplacement |
| `android/app/build.gradle.kts` | commentaires clarifiés (applicationId définitif, signature debug assumée) ; aucune valeur changée |
| `.github/workflows/build.yml` | ajout du build **AAB release**, artefacts APK debug + APK release + AAB, publication sur la Release GitHub **`v4.0.0-test`** ; canal Flutter **stable** et Java 17 conservés (ce qui marchait en V3) |
| `README.md` | réécrit en V4 business (modèle Premium/ads, permissions, état honnête) |
| `docs/MIGRATION_V4.md` | ce document (nouveau) |

Compatibilité vérifiée le 14/12/2026 (pub.dev + cache local) :

- `google_mobile_ads` 8.0.0 (déjà en cache pub) exige Dart ≥ 3.10,
  Flutter ≥ 3.38.1, **compileSdk 36 / minSdk 24** — ce sont exactement les
  valeurs par défaut Flutter du projet (compileSdk/targetSdk 36, minSdk 24).
  La ligne 8.x est épinglée (`^8.0.0`) ; la 9.3.0 existe mais n'apporte rien
  de requis et n'est pas en cache.
- `in_app_purchase` 3.3.2 (dernière version) exige Dart ^3.12.0 /
  Flutter ≥ 3.44.0. L'environnement de dev (Flutter 3.51 master, Dart 3.14.3)
  et le plancher déjà imposé par le lock (`flutter >=3.47.0`) le satisfont.
- Aucun secret dans le dépôt : ni keystore, ni `key.properties`, ni identifiant
  AdMob de production, ni clé d'API.

## 3. Produits NOVA Premium (à créer dans Play Console)

| Formule | ID produit | Type Play Console | Tarif indicatif de départ |
|---|---|---|---|
| Mensuel | `nova_premium (base plan monthly)` | Abonnement, base plan mensuel auto-renouvelable | 4,99 € / mois |
| Annuel | `nova_premium (base plan annual)` | Abonnement, base plan annuel auto-renouvelable | 29,99 € / an |
| À vie | `nova_premium_lifetime` | Produit intégré unique, non consommable | 49,99 € une fois |

⚠️ **Nommage `yearly` vs `annual`** : le cahier des charges parle d'une formule
« annual », mais l'identifiant de référence du prototype V2 (et sa
configuration commerciale) est `nova_premium (base plan annual)`. C'est celui-ci qui est
documenté partout (README, pubspec). **Avant de créer les produits**, l'équipe
doit confirmer que le code `lib/business/` utilise bien `nova_premium (base plan annual)` :
un ID produit Play Console est **immuable** une fois créé, et un écart d'une
lettre entre code et console = achats impossibles.

Autres points de vigilance :

- Dans le prototype, l'offre à vie était **désactivée par défaut**
  (`offerLifetimePurchase = false`). Décision à confirmer pour la V4 : vendre
  le lifetime dès le lancement ou le garder en réserve. S'il est vendu, il doit
  être restaurable (`restorePurchases`) et reconnu comme droit permanent.
- Les tarifs ci-dessus sont **indicatifs** : le prix affiché à l'utilisateur
  doit venir de la boutique (`ProductDetails.price`, devise locale), jamais
  d'une chaîne codée en dur. Prévoir les prix par pays / conversion Play.
- Afficher avant achat : prix, période, renouvellement automatique et
  procédure d'annulation (obligation Play pour les abonnements).
- Ne jamais faire confiance à un simple booléen « Premium » local : vérifier
  les droits via Play Billing à chaque lancement (et, à terme, vérification
  serveur / RTDN si les revenus le justifient).
- Les achats ne fonctionnent qu'avec une build signée uploadée sur une piste
  Play (test interne/fermé minimum) et un compte testeur licencié ; en local
  ou via l'APK GitHub, le paywall doit échouer proprement, sans crash et sans
  attribuer Premium.

Positionnement Premium (à ne vendre que si réellement livré) : sans publicité,
tous les thèmes premium, toutes les ambiances sonores, tous les programmes
guidés, personnalisation avancée. Le gratuit garde les 12 expériences.

## 4. AdMob : état actuel et remplacement des IDs de test

État actuel — **100 % test, 0 € de revenu possible** :

- `AndroidManifest.xml` contient l'App ID de test public de Google :
  `ca-app-pub-3940256099942544~3347511713` (commentaire d'avertissement en
  place). Même valeur côté Dart dans `lib/business/ads_config.dart`, avec les
  ad units de test bannière/rewarded et les champs de production à `null`.
- Politique : bannière hors expériences, rewarded uniquement sur action
  explicite de l'utilisateur, aucun interstitiel pendant une expérience,
  aucune pub pour un utilisateur Premium.

Pour passer en production (Mustapha, dans son compte AdMob) :

1. Créer l'application **NOVA Relax Studio** (Android,
   `com.elaprint.novarelax`) dans AdMob et récupérer l'**App ID** réel
   (format `ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`).
2. Créer les blocs d'annonces **bannière** et **rewarded** et récupérer leurs
   ad unit IDs (format `ca-app-pub-.../ZZZZZZZZZZ`).
3. Remplacer l'App ID de test dans `AndroidManifest.xml` **et** renseigner
   les IDs de production dans `lib/business/ads_config.dart` (les deux
   doivent correspondre, sinon l'app plante au démarrage du SDK).
4. Lier l'app AdMob à la fiche Play Console, configurer le message de
   consentement UMP (RGPD/EEE) et `app-ads.txt` si un site développeur est
   déclaré.
5. Ne jamais cliquer ses propres pubs de production (risque de suspension du
   compte AdMob) : garder les IDs de test sur les appareils de développement.

## 5. Permissions et conformité Play

Permissions du manifest fusionné, chacune justifiée :

- `INTERNET` — chargement des pubs AdMob + Google Play Billing. Les
  12 expériences restent 100 % hors-ligne.
- `com.google.android.gms.permission.AD_ID` — identifiant publicitaire pour
  AdMob, déclarée explicitement pour que le formulaire **Sécurité des
  données** corresponde au manifest.
- `com.android.vending.BILLING` — ajoutée automatiquement par le plugin
  `in_app_purchase_android` ; volontairement non déclarée à la main.
- Rien d'autre : pas de localisation, contacts, stockage, caméra, micro ni
  notifications.

Conséquences conformité (à faire avant soumission) :

- **Sécurité des données** : déclarer la collecte AdMob (identifiant
  publicitaire, adresse IP / localisation approximative, interactions avec
  les pubs, diagnostics) — la V3 pouvait déclarer « aucune donnée », ce n'est
  plus vrai en V4.
- **Politique de confidentialité** : URL publique obligatoire (pubs + achats),
  lien aussi dans l'app (paywall / réglages).
- **Consentement UMP** : le SDK est embarqué via `google_mobile_ads`
  (`user-messaging-platform`), le message RGPD doit être créé dans AdMob.
- **Public cible** : si l'app vise aussi les enfants/familles, règles
  renforcées (pubs non personnalisées, programme Families) — à trancher avant
  la fiche store ; à défaut, déclarer un public adulte/adolescent cohérent
  avec des pubs standard.

## 6. CI et signature — état honnête

- CI (`.github/workflows/build.yml`) : Flutter **stable**, Java 17,
  `pub get` → `analyze` → `test` → APK debug → APK release → **AAB release**,
  artefacts du run + publication sur la Release GitHub **`v4.0.0-test`**
  (remplace `v3.0.0-test`). En cas d'échec sur `main`, les logs de build sont
  publiés sur cette même release pour diagnostic.
- **Signature** : APK/AAB release signés avec la **clé debug** (aucun keystore
  dans le dépôt). Parfait pour tester sur un téléphone, **refusé par Google
  Play**. Avant soumission : créer un keystore d'upload, le garder hors dépôt
  (ainsi que ses mots de passe), configurer `android/key.properties` en local
  et/ou via les secrets CI, activer Play App Signing.
- Rien n'a été poussé sur GitHub dans le cadre de cette migration locale :
  l'intégrateur pousse après relecture, et la première CI V4 validera
  analyze + tests + les trois builds sur Flutter stable.

## 7. Checklist restante (hors code)

Pour Mustapha / l'intégrateur, dans l'ordre :

- [ ] Confirmer l'ID annuel (`nova_premium (base plan annual)`) et l'activation ou non du
      lifetime au lancement.
- [ ] Compte Google Play Console : créer l'app `com.elaprint.novarelax`,
      les 3 produits ci-dessus (base plans, prix par pays, offres d'essai
      éventuelles), testeurs licenciés.
- [ ] Keystore d'upload + Play App Signing ; build signée uploadée en test
      interne/fermé (test fermé 12 testeurs / 14 jours si le compte l'exige).
- [ ] Compte AdMob : app + blocs bannière/rewarded, remplacement des IDs de
      test (manifest + `ads_config.dart`), message de consentement UMP,
      liaison Play Console.
- [ ] Politique de confidentialité publique + formulaire Sécurité des données
      (déclaration AdMob) + public cible.
- [ ] Fiche store : titre, descriptions EN/FR/AR, captures, icône, feature
      graphic, classification du contenu.
- [ ] Tester un achat réel de bout en bout sur piste de test (achat, annulation,
      restauration, expiration) et une pub rewarded de test avant ouverture.

## 8. État honnête au 14/12/2026

- ✅ Base V3 conservée, version 4.0.0+4, SDK Billing + AdMob intégrés et
  résolus (`flutter pub get` OK), manifest Android prêt (permissions
  minimales, App ID de test signalé), CI étendue à l'AAB et à la release
  `v4.0.0-test`, README et ce document à jour.
- ⚠️ Build Android local non revalidé dans cette session (téléchargement du
  wrapper Gradle interrompu côté réseau) : la validation build complète se
  fera par la CI après push de l'intégrateur.
- ❌ Aucun produit Play Console créé, aucun ID AdMob de production, aucune
  signature de production, aucune politique de confidentialité publiée :
  **en l'état, l'app ne peut ni encaisser un achat ni générer de revenu
  publicitaire.** Ce sont des étapes de comptes, pas de code.
