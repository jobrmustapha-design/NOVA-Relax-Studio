# Sécurité & monétisation — NOVA Relax Studio

> Périmètre : achats Google Play (`nova_premium`, `nova_premium_lifetime`),
> validation serveur (`server/`), notifications temps réel (RTDN), AdMob,
> signature de l'app. État au moment de l'écriture : le serveur de validation
> est **prêt à déployer mais non déployé**, aucun secret réel n'existe dans le
> dépôt, et la monétisation est branchée dans l'app depuis la V4 (4.0.2+6 au 15/12/2026) mais en identifiants de test AdMob et sans produits Play Console créés : aucun revenu réel possible en l'état. État officiel : voir CAHIER_DES_CHARGES.md.
> Rien ici ne doit être présenté comme « en production » avant provisionnement
> réel et test avec un achat de testeur licence.

## Principe directeur

**Le client ne décide jamais seul qu'un achat est valide.** Un téléphone peut
être rooté, l'APK patché, l'horloge reculée, un reçu fabriqué. La seule
source de vérité est l'API Google Play Developer interrogée depuis le
serveur avec un compte de service. Le client propose un `purchaseToken`,
le serveur tranche, et renvoie un droit (entitlement) signé que le client
peut mettre en cache mais pas forger.

## Flux complet : achat → validation → entitlement

```text
1. ACHAT (app, Google Play Billing)
   L'utilisateur achète nova_premium (base plan monthly/annual)
   ou nova_premium_lifetime dans le flux officiel Play.
   L'app pose un obfuscatedAccountId = hash(identifiant d'installation)
   (jamais un e-mail en clair) et reçoit un purchaseToken.

2. VALIDATION (app -> serveur POST /v1/validate {productId, purchaseToken})
   Le serveur, authentifié par compte de service (OAuth2, scope
   androidpublisher), relit l'achat chez Google :
     - abonnement : purchases.subscriptionsv2.get
       (état, lineItems, expiryTime, basePlanId, acknowledgementState)
     - produit à vie : purchases.products.get
       (purchaseState 0=acheté / 1=annulé / 2=en attente)
   Décision : accès si ACTIVE, IN_GRACE_PERIOD, ou CANCELED non expiré
   (renouvellement coupé mais période payée en cours) ; refus si
   PAUSED, ON_HOLD, EXPIRED, remboursé, produit/base plan hors liste
   autorisée, ou obfuscatedAccountId différent (anti-partage de token).
   Si l'achat n'est pas encore acknowledgé et AUTO_ACKNOWLEDGE=true,
   le serveur accuse réception (sinon Google rembourse sous 3 jours).

3. ENTITLEMENT (serveur -> app)
   Réponse : {entitled, productId, basePlanId, state, expiresAt, ...}
   + assertion signée Ed25519 (exp <= 7 jours, jamais au-delà de
   l'expiration réelle, liée au hash du token). L'app vérifie la
   signature avec la clé publique embarquée et met en cache le droit
   pour fonctionner hors-ligne jusqu'à exp, puis revalide.
   État aussi persisté en KV sous clé SHA-256(purchaseToken) —
   le token n'est jamais stocké ni logué en clair.

4. VIE DE L'ABONNEMENT (Google -> serveur POST /v1/rtdn, Pub/Sub push)
   Renouvellement, annulation, pause, grace period, expiration,
   révocation : chaque notification authentifiée (OIDC Google vérifié :
   signature, issuer, audience, expiration, e-mail du compte de service)
   déclenche une RELECTURE de l'état chez Google (le payload seul n'est
   jamais cru) et met à jour l'état KV. Un remboursement/chargeback
   (voidedPurchaseNotification) écrit immédiatement un tombstone
   entitled=false. Erreur transitoire => HTTP 503, Pub/Sub réessaie.

5. RESTAURATION / NOUVEL APPAREIL
   L'app interroge Play Billing (achats existants du compte Google),
   récupère le purchaseToken et repasse par l'étape 2. Aucun compte
   NOVA, aucun mot de passe : le compte Google de l'utilisateur est
   l'identité, le token est le justificatif.
```

## Menaces et réponses

| Menace | Réponse |
|---|---|
| APK patché / flag premium local forcé | Le droit vient du serveur + assertion signée Ed25519 ; un flag local ne vaut rien. Reste vrai : un APK patché peut ignorer toute vérification — c'est inévitable pour du contenu 100 % local ; on protège le flux honnête, on ne promet pas l'impénétrable. |
| Faux reçu / token inventé | Relecture systématique chez Google ; token inconnu = 404, aucun droit. |
| Partage d'un token entre appareils/comptes | Liaison `obfuscatedAccountId` (abonnements) ; le token reste un justificatif porteur, comme le prévoit le modèle Play sans comptes. |
| Rejeu d'un ancien token après remboursement/expiration | Revalidation en direct à chaque demande + tombstone RTDN `VOIDED` + expiration vérifiée à la lecture KV. |
| Notification RTDN forgée (fausse révocation ou faux renouvellement) | Authentification OIDC obligatoire si configurée, repli secret partagé, **fail-closed 503 si rien n'est configuré** ; état relu chez Google dans tous les cas. |
| Vol de la clé du compte de service | Secret uniquement en variable d'environnement Cloudflare (`wrangler secret`), jamais dans Git ; permissions Play minimales limitées à l'app ; rotation = nouvelle clé + révocation de l'ancienne. Si une clé a fuité dans un commit : la considérer compromise et la révoquer, pas seulement la retirer. |
| Vol de la clé de signature des assertions | Même traitement ; la clé publique embarquée dans l'app ne permet que de vérifier. Rotation = nouvelle paire + mise à jour de l'app. |
| Énumération / abus de `/v1/validate` | Corps plafonné (16 Ko), produit en liste blanche, erreurs génériques sans détail Google, rate limiting Cloudflare à activer au déploiement (voir `server/README.md`). |
| Fuite de données personnelles | Aucun compte, aucun e-mail collecté ; token haché en base et absent des logs ; `obfuscatedAccountId` = hash, pas d'identifiant direct. |
| Clics frauduleux AdMob / trafic invalide | Jamais cliquer ses propres pubs ; appareils de test déclarés dans AdMob ; formats non intrusifs, pas de pub déguisée en contenu. |
| Perte du keystore de production | Sauvegarde chiffrée hors dépôt + Play App Signing (Google garde la clé de signature finale, on ne gère que la clé d'upload, réinitialisable via le support). |

## Ce qui est provisoire côté client (à ne pas confondre avec du fini)

- **V3 livrée : aucune monétisation branchée** (ni AdMob, ni achat intégré),
  annoncée honnêtement dans `docs/LIVRAISON.md`.
- Si une version ultérieure ajoute un **état premium local** (préférence
  stockée, vérification uniquement via le plugin Billing dans l'app,
  date d'expiration lue sur l'appareil), c'est un **provisoire de
  développement** : utile pour tester l'UX, **non fiable** face à un
  appareil rooté ou un APK modifié, et incapable de voir un remboursement.
  Il ne doit pas être livré comme protection réelle.
- Le passage en « réel » exige, ensemble : produits créés dans Play
  Console, serveur déployé avec ses secrets, app branchée sur
  `/v1/validate` + assertion signée, RTDN actif, et un achat de bout en
  bout par un testeur licence (achat, renouvellement accéléré, annulation,
  remboursement) observé côté serveur.
- Les **IDs AdMob de test Google** (pubs factices) sont faits pour le
  développement ; les IDs de production ne doivent apparaître qu'au moment
  de la soumission, et jamais un clic réel sur ses propres annonces.

## À provisionner par Mustapha (liste exacte)

Rien ci-dessous ne peut être créé par Muse à sa place : ce sont ses comptes,
son identité, ses moyens de paiement. Aucune dépense au-delà du compte
développeur n'est requise par ce design (Worker + KV en palier gratuit).

### 1. Compte Google Play Console — 25 $ (une fois)
- Inscription développeur (25 $ US, paiement unique), identité vérifiée,
  profil de paiement pour recevoir les revenus des achats.
- Créer l'application `com.elaprint.novarelax` (le package définitif — il ne
  pourra plus changer après publication).
- Fiche store, classification du contenu, formulaire « Sécurité des
  données » cohérent avec la réalité (achats, identifiants publicitaires si
  AdMob), politique de confidentialité hébergée (URL publique).
- Vérifier l'exigence de test fermé en vigueur pour les nouveaux comptes
  personnels (testeurs pendant une durée minimale avant production).

### 2. Produits d'achat intégré (Play Console → Monétisation)
- Abonnement **`nova_premium`** avec deux base plans auto-renouvelables :
  **`monthly`** et **`annual`** (prix à fixer par Mustapha, par pays si
  besoin ; offres d'essai/introduction optionnelles, à décider).
- Produit ponctuel non consommable **`nova_premium_lifetime`** (prix à fixer).
- Activer les produits ; ils ne sont testables qu'avec une build signée
  uploadée sur une piste de test et des testeurs licence (point 6).

### 3. Compte de service Google (validation serveur + RTDN)
- Projet Google Cloud lié à Play Console ; activer l'API
  *Google Play Developer API*.
- Créer un compte de service dédié à la validation, générer sa clé JSON,
  l'inviter dans Play Console (Utilisateurs et autorisations) avec accès à
  la seule app NOVA et permissions minimales : consultation des commandes /
  données financières et gestion des commandes et abonnements (nécessaire
  pour l'acknowledge côté serveur). Prévoir un délai de propagation.
- Topic Pub/Sub pour les RTDN : rôle *Pub/Sub Publisher* accordé à
  `google-play-developer-notifications@system.gserviceaccount.com`,
  subscription push OIDC vers l'URL du Worker (détail : `server/README.md`),
  topic renseigné dans Play Console → Notifications temps réel.
- La clé JSON part **uniquement** en secret Cloudflare
  (`wrangler secret put GOOGLE_SERVICE_ACCOUNT_JSON`), jamais dans Git,
  jamais dans le chat.

### 4. Compte Cloudflare (gratuit) + déploiement du serveur
- Compte Cloudflare, déploiement du Worker `server/`, namespace KV,
  secrets posés, clé Ed25519 générée (privée en secret, publique dans l'app).
- Étapes pas à pas : `server/README.md` § Provisionnement.

### 5. AdMob
- Compte AdMob (celui déjà créé pour FROST RUN peut héberger une app de
  plus ; pays de paiement déjà figé).
- Déclarer l'app NOVA Relax Studio → récupérer l'**App ID**
  (`ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`, format — pas un vrai ID ici).
- Créer les blocs d'annonces choisis (par ex. bannière / interstitiel /
  récompensé, selon le design retenu) → **unit IDs**
  (`ca-app-pub-XXXXXXXXXXXXXXXX/ZZZZZZZZZZ`).
- Lier l'app AdMob à la fiche Play une fois publiée, publier `app-ads.txt`
  sur le domaine du développeur déclaré, configurer le consentement
  (UMP / RGPD) et déclarer ses appareils comme appareils de test.
- App ID et unit IDs ne sont pas des secrets, mais ils identifient le
  compte : ne les publier que dans l'app et la fiche, pas les diffuser.

### 6. Keystore de production (signature Android)
- Générer la clé d'upload (`keytool`), `key.properties` local **hors Git**
  (déjà couvert par les règles du dépôt : `*.keystore`, `*.jks`,
  `key.properties` ne se commitent jamais).
- Sauvegarde chiffrée du keystore + mots de passe (gestionnaire de mots de
  passe), activer **Play App Signing** dès la première soumission.
- Ne jamais signer une build de production avec la clé debug.

### 7. Testeurs licence
- Play Console → Configuration → Test de licence : ajouter les e-mails
  Google des testeurs (dont le sien), réponse de licence « LICENSED ».
- Piste de test interne/fermé avec la build signée contenant la
  monétisation ; les testeurs achètent sans être débités (renouvellements
  d'abonnement accélérés pour tester expiration/annulation).
- Scénarios à valider avant production : achat mensuel, annuel, lifetime,
  restauration sur réinstallation, annulation (accès jusqu'à expiration),
  remboursement (révocation via RTDN), achat en attente (paiement différé).

## Règles permanentes

1. Aucun secret (clé de service, clé Ed25519 privée, secret RTDN, keystore,
   mots de passe) dans Git, dans le chat ou dans un document — variables
   d'environnement et saisie sécurisée uniquement.
2. Aucune fonctionnalité monétisée déclarée « terminée » sans test réel
   d'achat par testeur licence et preuve côté serveur (logs de validation).
3. Prix, essais gratuits et formats publicitaires : décisions de Mustapha.
4. Toute clé suspectée d'avoir fuité est révoquée et régénérée, pas
   simplement supprimée du fichier.
