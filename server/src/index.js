// NOVA Relax Studio — serveur de validation d'achats Google Play (Cloudflare Worker).
// Zéro dépendance, zéro service payant requis (palier gratuit Workers + KV optionnel).
//
// Routes :
//   GET  /healthz           -> { ok: true }
//   POST /v1/validate       -> { productId, purchaseToken, expectedObfuscatedAccountId? }
//                              revalide EN DIRECT auprès de Google Play, renvoie l'entitlement
//                              (+ assertion signée Ed25519 si la clé est configurée)
//   POST /v1/entitlement    -> { purchaseToken } lit le dernier état connu (KV, alimenté
//                              par /v1/validate et les RTDN) ; 501 si KV non lié
//   POST /v1/rtdn           -> webhook Pub/Sub push (Real-time Developer Notifications)
//
// Configuration : variables d'environnement uniquement (voir wrangler.toml.example
// et README.md). Aucun secret dans le code, aucun purchaseToken logué ou stocké en clair
// (clé KV = SHA-256 du token).
import { acknowledge, getProductPurchase, getSubscription } from './googlePlay.js';
import { evaluateProduct, evaluateSubscription } from './entitlement.js';
import { authenticateRtdn, parseRtdnEnvelope } from './rtdn.js';
import { signAssertion } from './assertion.js';
import { httpError, jsonResponse, log, readJsonBody, sha256Hex } from './util.js';

function config(env) {
  const csv = (v, fallback) => (v ? v.split(',').map((s) => s.trim()).filter(Boolean) : fallback);
  return {
    packageName: env.PACKAGE_NAME || 'com.elaprint.novarelax',
    subscriptionIds: csv(env.SUBSCRIPTION_PRODUCT_IDS, ['nova_premium']),
    inappIds: csv(env.INAPP_PRODUCT_IDS, ['nova_premium_lifetime']),
    basePlanIds: csv(env.BASE_PLAN_IDS, ['monthly', 'annual']),
    autoAcknowledge: env.AUTO_ACKNOWLEDGE === 'true',
  };
}

function assertPurchaseToken(token) {
  if (typeof token !== 'string' || token.length < 10 || token.length > 4096) {
    throw httpError(400, 'invalid_purchase_token');
  }
  return token;
}

/** Persiste l'état dans KV si lié (optionnel). Clé = hash du token, jamais le token. */
async function persist(env, purchaseToken, entitlement, source) {
  if (!env.ENTITLEMENTS) return;
  const key = `ent:${await sha256Hex(purchaseToken)}`;
  const record = { ...entitlement, source, updatedAt: new Date().toISOString() };
  delete record.obfuscatedAccountId;
  // TTL : jusqu'à expiration + 30 j (abonnement), sinon 400 j (à vie / tombstone révocation).
  let ttl = 400 * 24 * 3600;
  if (entitlement.expiresAt) {
    ttl = Math.max(3600, Math.floor((Date.parse(entitlement.expiresAt) - Date.now()) / 1000) + 30 * 24 * 3600);
  }
  await env.ENTITLEMENTS.put(key, JSON.stringify(record), { expirationTtl: ttl });
}

/** Validation en direct auprès de Google Play — seule source de vérité. */
async function validatePurchase(env, cfg, productId, purchaseToken) {
  const isSubscription = cfg.subscriptionIds.includes(productId);
  const isInapp = cfg.inappIds.includes(productId);
  if (!isSubscription && !isInapp) throw httpError(400, 'unknown_product');

  const entitlement = isSubscription
    ? evaluateSubscription(
        await getSubscription(env, cfg.packageName, purchaseToken),
        cfg.subscriptionIds,
        cfg.basePlanIds,
      )
    : evaluateProduct(
        await getProductPurchase(env, cfg.packageName, productId, purchaseToken),
        productId,
      );

  if (cfg.autoAcknowledge && entitlement.acknowledgementPending && entitlement.entitled) {
    try {
      await acknowledge(env, cfg.packageName, productId, purchaseToken, isSubscription);
      entitlement.acknowledgementPending = false;
    } catch (err) {
      log('acknowledge_failed', { productId, code: err.code || 'unknown' });
    }
  }
  return entitlement;
}

async function handleValidate(env, cfg, request) {
  const body = await readJsonBody(request);
  const productId = typeof body.productId === 'string' ? body.productId : '';
  const purchaseToken = assertPurchaseToken(body.purchaseToken);

  const entitlement = await validatePurchase(env, cfg, productId, purchaseToken);

  // Liaison anti-partage : si l'app a posé un obfuscatedAccountId à l'achat
  // (hash d'identifiant d'installation/compte), le token d'un autre compte est refusé.
  if (
    body.expectedObfuscatedAccountId &&
    entitlement.obfuscatedAccountId &&
    body.expectedObfuscatedAccountId !== entitlement.obfuscatedAccountId
  ) {
    log('obfuscated_account_mismatch', { productId });
    throw httpError(403, 'account_mismatch');
  }

  await persist(env, purchaseToken, entitlement, 'validate');
  const tokenHash = await sha256Hex(purchaseToken);
  const { obfuscatedAccountId, ...publicEntitlement } = entitlement;
  return jsonResponse(200, {
    ...publicEntitlement,
    assertion: entitlement.entitled ? await signAssertion(env, entitlement, tokenHash) : null,
    checkedAt: new Date().toISOString(),
  });
}

async function handleEntitlementLookup(env, request) {
  if (!env.ENTITLEMENTS) throw httpError(501, 'entitlement_store_not_configured');
  const body = await readJsonBody(request);
  const purchaseToken = assertPurchaseToken(body.purchaseToken);
  const record = await env.ENTITLEMENTS.get(`ent:${await sha256Hex(purchaseToken)}`, 'json');
  if (!record) throw httpError(404, 'entitlement_not_found');
  // Un abonnement expiré depuis la dernière notification ne doit pas rester "entitled".
  if (record.entitled && record.expiresAt && Date.parse(record.expiresAt) <= Date.now()) {
    record.entitled = false;
    record.state = 'SUBSCRIPTION_STATE_EXPIRED';
  }
  return jsonResponse(200, record);
}

async function handleRtdn(env, cfg, request) {
  const authMode = await authenticateRtdn(env, request);
  const body = await readJsonBody(request, 65536);
  const notif = parseRtdnEnvelope(body);

  if (notif.packageName && notif.packageName !== cfg.packageName) {
    log('rtdn_wrong_package', { authMode });
    return jsonResponse(200, { ok: true, ignored: 'wrong_package' });
  }
  if (notif.kind === 'test' || notif.kind === 'unknown' || !notif.purchaseToken) {
    log('rtdn_ignored', { kind: notif.kind, authMode });
    return jsonResponse(200, { ok: true, ignored: notif.kind });
  }

  // Révocation (remboursement / chargeback) : tombstone immédiat, sans attendre
  // une revalidation qui peut encore afficher l'ancien état quelques instants.
  if (notif.kind === 'voided') {
    await persist(env, notif.purchaseToken, {
      entitled: false, productType: notif.voidedProductType === 1 ? 'subscription' : 'inapp',
      productId: null, basePlanId: null, state: 'VOIDED', expiresAt: null,
      autoRenewEnabled: null, acknowledgementPending: false,
      orderId: notif.orderId, isTestPurchase: false,
    }, 'rtdn_voided');
    log('rtdn_voided', { authMode, refundType: notif.refundType });
    return jsonResponse(200, { ok: true, kind: 'voided' });
  }

  // Abonnement / produit ponctuel : ne jamais croire le payload, relire l'état chez Google.
  // Erreur transitoire => 503 pour que Pub/Sub réessaie ; achat introuvable => tombstone + 200.
  const productId = notif.productId;
  try {
    const entitlement = await validatePurchase(env, cfg, productId, notif.purchaseToken);
    await persist(env, notif.purchaseToken, entitlement, `rtdn_${notif.kind}`);
    log('rtdn_processed', {
      kind: notif.kind, notificationType: notif.notificationType,
      entitled: entitlement.entitled, state: entitlement.state, authMode,
    });
    return jsonResponse(200, { ok: true, kind: notif.kind, entitled: entitlement.entitled });
  } catch (err) {
    if (err.code === 'purchase_not_found' || err.code === 'unknown_product') {
      await persist(env, notif.purchaseToken, {
        entitled: false, productType: notif.kind === 'subscription' ? 'subscription' : 'inapp',
        productId, basePlanId: null, state: 'NOT_FOUND', expiresAt: null,
        autoRenewEnabled: null, acknowledgementPending: false,
        orderId: null, isTestPurchase: false,
      }, 'rtdn_not_found');
      return jsonResponse(200, { ok: true, kind: notif.kind, entitled: false });
    }
    throw err; // 502/503 : Pub/Sub réessaiera avec backoff
  }
}

export default {
  async fetch(request, env) {
    const cfg = config(env);
    const { pathname } = new URL(request.url);
    try {
      if (pathname === '/healthz' && request.method === 'GET') return jsonResponse(200, { ok: true });
      if (request.method !== 'POST') throw httpError(405, 'method_not_allowed');
      if (pathname === '/v1/validate') return await handleValidate(env, cfg, request);
      if (pathname === '/v1/entitlement') return await handleEntitlementLookup(env, request);
      if (pathname === '/v1/rtdn') return await handleRtdn(env, cfg, request);
      throw httpError(404, 'not_found');
    } catch (err) {
      const status = err.status || 500;
      if (status >= 500) log('request_failed', { pathname, status, code: err.code || 'internal' });
      return jsonResponse(status, { error: err.code || 'internal_error' });
    }
  },
};
