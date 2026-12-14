// Réception des Real-time Developer Notifications (RTDN) via Pub/Sub push.
// Authentification, par ordre de préférence (fail-closed : rien configuré => 503) :
//   1. OIDC Google (recommandé) : RTDN_AUDIENCE défini => JWT Bearer vérifié
//      (signature RS256 via les certificats Google, iss, aud, exp, email optionnel).
//   2. Secret partagé en query (?token=...) : RTDN_SHARED_SECRET, repli plus faible
//      (le secret peut apparaître dans des logs d'accès) — seulement si OIDC absent.
// Le contenu de la notification n'est JAMAIS cru sur parole : l'état réel est
// toujours relu via l'API Play (voir index.js).
import { base64DecodeToString, base64UrlDecode, httpError, timingSafeEqual } from './util.js';

const GOOGLE_CERTS_URL = 'https://www.googleapis.com/oauth2/v3/certs';
let certsCache = null; // { keys, expiresAtMs }

async function googleJwks() {
  if (certsCache && certsCache.expiresAtMs > Date.now()) return certsCache.keys;
  const res = await fetch(GOOGLE_CERTS_URL);
  if (!res.ok) throw httpError(503, 'upstream_unavailable', 'Certificats Google indisponibles');
  const data = await res.json();
  const maxAge = /max-age=(\d+)/.exec(res.headers.get('cache-control') || '');
  certsCache = {
    keys: data.keys || [],
    expiresAtMs: Date.now() + (maxAge ? Number(maxAge[1]) * 1000 : 3600_000),
  };
  return certsCache.keys;
}

async function verifyOidcJwt(env, jwt) {
  const parts = jwt.split('.');
  if (parts.length !== 3) throw httpError(401, 'invalid_rtdn_auth');
  const [headerB64, payloadB64, signatureB64] = parts;
  let header, payload;
  try {
    header = JSON.parse(new TextDecoder().decode(base64UrlDecode(headerB64)));
    payload = JSON.parse(new TextDecoder().decode(base64UrlDecode(payloadB64)));
  } catch {
    throw httpError(401, 'invalid_rtdn_auth');
  }
  if (header.alg !== 'RS256' || !header.kid) throw httpError(401, 'invalid_rtdn_auth');

  const jwk = (await googleJwks()).find((k) => k.kid === header.kid);
  if (!jwk) throw httpError(401, 'invalid_rtdn_auth');
  const key = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    base64UrlDecode(signatureB64),
    new TextEncoder().encode(`${headerB64}.${payloadB64}`),
  );
  if (!valid) throw httpError(401, 'invalid_rtdn_auth');

  const nowSec = Math.floor(Date.now() / 1000);
  const issuers = ['https://accounts.google.com', 'accounts.google.com'];
  if (!issuers.includes(payload.iss)) throw httpError(401, 'invalid_rtdn_auth');
  if (payload.aud !== env.RTDN_AUDIENCE) throw httpError(401, 'invalid_rtdn_auth');
  if (!payload.exp || payload.exp < nowSec - 60) throw httpError(401, 'invalid_rtdn_auth');
  if (payload.iat && payload.iat > nowSec + 300) throw httpError(401, 'invalid_rtdn_auth');
  if (env.RTDN_SERVICE_ACCOUNT_EMAIL) {
    if (payload.email !== env.RTDN_SERVICE_ACCOUNT_EMAIL || payload.email_verified !== true) {
      throw httpError(401, 'invalid_rtdn_auth');
    }
  }
}

export async function authenticateRtdn(env, request) {
  if (env.RTDN_AUDIENCE) {
    const auth = request.headers.get('authorization') || '';
    if (!auth.startsWith('Bearer ')) throw httpError(401, 'invalid_rtdn_auth');
    await verifyOidcJwt(env, auth.slice('Bearer '.length));
    return 'oidc';
  }
  if (env.RTDN_SHARED_SECRET) {
    const token = new URL(request.url).searchParams.get('token') || '';
    if (!timingSafeEqual(token, env.RTDN_SHARED_SECRET)) throw httpError(401, 'invalid_rtdn_auth');
    return 'shared_secret';
  }
  // Fail-closed : sans authentification configurée, on refuse plutôt que d'accepter
  // des notifications forgées (fausse révocation ou faux renouvellement).
  throw httpError(503, 'rtdn_not_configured');
}

// Types de notification abonnement (documentation Google Play RTDN).
export const SUBSCRIPTION_NOTIFICATION_TYPES = {
  1: 'RECOVERED', 2: 'RENEWED', 3: 'CANCELED', 4: 'PURCHASED', 5: 'ON_HOLD',
  6: 'IN_GRACE_PERIOD', 7: 'RESTARTED', 8: 'PRICE_CHANGE_CONFIRMED', 9: 'DEFERRED',
  10: 'PAUSED', 11: 'PAUSE_SCHEDULE_CHANGED', 12: 'REVOKED', 13: 'EXPIRED',
  20: 'PENDING_PURCHASE_CANCELED',
};
export const ONE_TIME_NOTIFICATION_TYPES = { 1: 'PURCHASED', 2: 'CANCELED' };

/**
 * Décode l'enveloppe Pub/Sub push -> DeveloperNotification normalisée.
 * @returns {{kind:string, notificationType:number|null, purchaseToken:string|null,
 *            productId:string|null, packageName:string|null, orderId:string|null}}
 */
export function parseRtdnEnvelope(body) {
  const data = body?.message?.data;
  if (typeof data !== 'string' || !data) throw httpError(400, 'invalid_rtdn_payload');
  let notif;
  try {
    notif = JSON.parse(base64DecodeToString(data));
  } catch {
    throw httpError(400, 'invalid_rtdn_payload');
  }
  const base = { packageName: notif.packageName || null, orderId: null, notificationType: null };
  if (notif.testNotification) return { ...base, kind: 'test', purchaseToken: null, productId: null };
  if (notif.subscriptionNotification) {
    const n = notif.subscriptionNotification;
    return {
      ...base, kind: 'subscription', notificationType: n.notificationType ?? null,
      purchaseToken: n.purchaseToken || null, productId: n.subscriptionId || null,
    };
  }
  if (notif.oneTimeProductNotification) {
    const n = notif.oneTimeProductNotification;
    return {
      ...base, kind: 'one_time', notificationType: n.notificationType ?? null,
      purchaseToken: n.purchaseToken || null, productId: n.sku || null,
    };
  }
  if (notif.voidedPurchaseNotification) {
    const n = notif.voidedPurchaseNotification;
    return {
      ...base, kind: 'voided', purchaseToken: n.purchaseToken || null,
      productId: null, orderId: n.orderId || null,
      // productType: 1 = abonnement, 2 = produit ponctuel ; refundType: 1 = total, 2 = partiel.
      voidedProductType: n.productType ?? null, refundType: n.refundType ?? null,
    };
  }
  return { ...base, kind: 'unknown', purchaseToken: null, productId: null };
}
