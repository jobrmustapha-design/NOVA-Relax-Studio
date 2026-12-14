# Serveur de validation des achats — NOVA Relax Studio

Cloudflare Worker en JavaScript pur, **zéro dépendance**, prêt à déployer mais
**non déployé** (aucun compte, aucun secret réel dans ce dépôt). Il valide les
achats Google Play côté serveur — la seule validation digne de confiance — et
reçoit les notifications temps réel (RTDN) pour les renouvellements,
expirations et révocations. Modèle de menace et flux complet : `../docs/SECURITY.md`.

## Routes

| Route | Rôle |
|---|---|
| `GET /healthz` | Santé du service |
| `POST /v1/validate` | `{productId, purchaseToken, expectedObfuscatedAccountId?}` → revalide en direct via l'API Play (`subscriptionsv2` ou `products`), renvoie l'entitlement + assertion signée Ed25519 si configurée |
| `POST /v1/entitlement` | `{purchaseToken}` → dernier état connu en KV (501 si KV non lié) |
| `POST /v1/rtdn` | Webhook Pub/Sub push (RTDN), authentifié OIDC ou secret partagé |

Produits reconnus par défaut : abonnement `nova_premium` (base plans
`monthly`, `annual`), produit à vie `nova_premium_lifetime`, package
`com.elaprint.novarelax`. Tout est surchargeable par variables d'environnement.

## Fichiers

- `src/index.js` — routage, validation, persistance KV (clé = SHA-256 du token)
- `src/googlePlay.js` — OAuth2 compte de service (JWT RS256 WebCrypto) + API Play
- `src/entitlement.js` — décision d'accès (fonctions pures)
- `src/rtdn.js` — authentification OIDC Pub/Sub + décodage des notifications
- `src/assertion.js` — assertion d'entitlement signée Ed25519 (cache hors-ligne côté app)
- `test/smoke.mjs` — test local sans réseau ni secret réel (`npm test`)

## Variables d'environnement

Secrets (jamais dans le code ni dans Git) — `npx wrangler secret put <NOM>` :

| Nom | Rôle |
|---|---|
| `GOOGLE_SERVICE_ACCOUNT_JSON` | JSON complet du compte de service Play (ou `GOOGLE_SERVICE_ACCOUNT_EMAIL` + `GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY`) |
| `ENTITLEMENT_SIGNING_KEY_PKCS8_B64` | Clé privée Ed25519 (PKCS8 DER base64) pour signer les assertions — optionnel mais recommandé |
| `RTDN_SHARED_SECRET` | Repli d'authentification RTDN si OIDC non configuré (plus faible) |

Variables non secrètes (`wrangler.toml`, voir `wrangler.toml.example`) :
`PACKAGE_NAME`, `SUBSCRIPTION_PRODUCT_IDS`, `INAPP_PRODUCT_IDS`,
`BASE_PLAN_IDS`, `AUTO_ACKNOWLEDGE`, `RTDN_AUDIENCE`,
`RTDN_SERVICE_ACCOUNT_EMAIL`. Binding optionnel : KV `ENTITLEMENTS`.

## Provisionnement (étapes pour Mustapha, dans l'ordre)

Prérequis Play Console (compte développeur, produits, compte de service) :
voir la liste exacte dans `../docs/SECURITY.md` § « À provisionner ».

1. **Compte Cloudflare** (gratuit) → créer un Worker, ou en CLI :
   `cd server && cp wrangler.toml.example wrangler.toml` puis
   `npx wrangler login`.
2. **KV (recommandé)** : `npx wrangler kv namespace create ENTITLEMENTS`,
   reporter l'id dans `wrangler.toml` (bloc commenté).
3. **Clé de signature Ed25519** (une fois, garder la privée hors Git) :
   ```bash
   openssl genpkey -algorithm ed25519 -out nova-entitlement-private.pem
   # valeur du secret (PKCS8 DER base64) :
   openssl pkcs8 -topk8 -nocrypt -in nova-entitlement-private.pem -outform DER | base64 -w0
   # clé publique brute à embarquer dans l'app (32 octets, base64) :
   openssl pkey -in nova-entitlement-private.pem -pubout -outform DER | tail -c 32 | base64
   ```
4. **Secrets** :
   ```bash
   npx wrangler secret put GOOGLE_SERVICE_ACCOUNT_JSON   # coller le JSON du compte de service
   npx wrangler secret put ENTITLEMENT_SIGNING_KEY_PKCS8_B64
   ```
5. **Déployer** : `npx wrangler deploy` → noter l'URL `https://…workers.dev`.
   Vérifier `GET /healthz`. (Domaine personnalisé optionnel, plus tard.)
6. **RTDN** : dans Google Cloud, créer un topic Pub/Sub, accorder à
   `google-play-developer-notifications@system.gserviceaccount.com` le rôle
   *Pub/Sub Publisher* sur le topic ; créer une subscription **push** vers
   `https://<worker>/v1/rtdn` avec authentification OIDC (compte de service
   dédié, audience = cette URL exacte) ; reporter `RTDN_AUDIENCE` et
   `RTDN_SERVICE_ACCOUNT_EMAIL` dans `wrangler.toml`, redéployer. Puis dans
   Play Console → Monétisation → Configuration → Notifications temps réel :
   renseigner le topic et envoyer une notification test (doit répondre 200).
7. **Brancher l'app** : après chaque achat/restauration, l'app envoie
   `productId` + `purchaseToken` à `POST /v1/validate`, pose un
   `obfuscatedAccountId` (hash d'identifiant d'installation) à l'achat et le
   transmet en `expectedObfuscatedAccountId`, puis met en cache l'assertion
   signée (vérifiée avec la clé publique embarquée) jusqu'à son `exp`.
8. **Durcir** : règle de rate limiting Cloudflare sur `/v1/validate`
   (ex. 30 req/min/IP), alertes sur les logs `request_failed` / `rtdn_voided`.

Coût : palier gratuit Workers (100 000 req/jour) + KV gratuit largement
suffisants au lancement. Aucun service payant requis.

## Développement local

```bash
npm run check   # node --check sur toutes les sources
npm test        # smoke test simulé (aucun réseau, clés éphémères)
cp .dev.vars.example .dev.vars   # remplir avec de VRAIS secrets de test, jamais commité
npx wrangler dev
```

## Limites connues

- Sans KV, `/v1/entitlement` répond 501 et les RTDN ne persistent rien :
  la validation en direct reste la source de vérité, mais une révocation
  n'est visible qu'à la prochaine revalidation du client.
- `products.get` n'expose pas l'`obfuscatedAccountId` : l'anti-partage par
  liaison de compte ne s'applique qu'aux abonnements.
- Pas de comptes utilisateurs : le `purchaseToken` est le justificatif
  (modèle standard Google Play sans backend de comptes).
