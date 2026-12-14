// Accès Google Play Developer API (androidpublisher v3) via compte de service.
// Aucune dépendance : JWT RS256 signé avec WebCrypto, échange OAuth2 standard.
// Secrets UNIQUEMENT via variables d'environnement (wrangler secret), jamais dans le code :
//   GOOGLE_SERVICE_ACCOUNT_JSON        (JSON complet du compte de service), OU
//   GOOGLE_SERVICE_ACCOUNT_EMAIL + GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY (PEM, \n échappés acceptés)
import { base64UrlEncode, httpError, log } from './util.js';

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const API_BASE = 'https://androidpublisher.googleapis.com/androidpublisher/v3';
const SCOPE = 'https://www.googleapis.com/auth/androidpublisher';

// Cache mémoire par isolate Worker (le token OAuth vaut ~1 h). Jamais persisté.
let cachedToken = null; // { value, expiresAtMs }

function serviceAccount(env) {
  if (env.GOOGLE_SERVICE_ACCOUNT_JSON) {
    let parsed;
    try {
      parsed = JSON.parse(env.GOOGLE_SERVICE_ACCOUNT_JSON);
    } catch {
      throw httpError(500, 'server_misconfigured', 'GOOGLE_SERVICE_ACCOUNT_JSON illisible');
    }
    if (!parsed.client_email || !parsed.private_key) {
      throw httpError(500, 'server_misconfigured', 'Compte de service incomplet');
    }
    return { email: parsed.client_email, privateKeyPem: parsed.private_key };
  }
  if (env.GOOGLE_SERVICE_ACCOUNT_EMAIL && env.GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY) {
    return {
      email: env.GOOGLE_SERVICE_ACCOUNT_EMAIL,
      privateKeyPem: env.GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY.replace(/\\n/g, '\n'),
    };
  }
  throw httpError(500, 'server_misconfigured', 'Compte de service Google non configuré');
}

function pemToDer(pem) {
  const b64 = pem.replace(/-----BEGIN [^-]+-----/g, '').replace(/-----END [^-]+-----/g, '').replace(/\s+/g, '');
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function signServiceAccountJwt(env) {
  const { email, privateKeyPem } = serviceAccount(env);
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(new TextEncoder().encode(JSON.stringify({ alg: 'RS256', typ: 'JWT' })));
  const claims = base64UrlEncode(
    new TextEncoder().encode(
      JSON.stringify({ iss: email, scope: SCOPE, aud: TOKEN_URL, iat: now, exp: now + 3600 }),
    ),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(privateKeyPem),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  return `${header}.${claims}.${base64UrlEncode(new Uint8Array(signature))}`;
}

export async function getAccessToken(env) {
  if (cachedToken && cachedToken.expiresAtMs > Date.now() + 60_000) return cachedToken.value;
  const assertion = await signServiceAccountJwt(env);
  const res = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!res.ok) {
    // Ne pas relayer le corps d'erreur Google au client (peut contenir des détails internes).
    log('google_oauth_failed', { status: res.status });
    throw httpError(502, 'upstream_unavailable', 'Authentification Google Play impossible');
  }
  const data = await res.json();
  cachedToken = { value: data.access_token, expiresAtMs: Date.now() + (data.expires_in || 3600) * 1000 };
  return cachedToken.value;
}

/** Appel API authentifié. 404/410 Google = achat introuvable -> erreur métier, pas un 500. */
async function playApi(env, path, { method = 'GET', body } = {}) {
  const token = await getAccessToken(env);
  const res = await fetch(`${API_BASE}${path}`, {
    method,
    headers: {
      authorization: `Bearer ${token}`,
      ...(body ? { 'content-type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (res.status === 404 || res.status === 410) throw httpError(404, 'purchase_not_found');
  if (!res.ok) {
    log('google_play_api_failed', { status: res.status, method });
    // 429/5xx Google : transitoire, le client (ou Pub/Sub) doit réessayer.
    throw httpError(res.status === 429 ? 503 : 502, 'upstream_unavailable');
  }
  const text = await res.text();
  return text ? JSON.parse(text) : {};
}

/** Abonnement : purchases.subscriptionsv2.get (état, lineItems, expiryTime, basePlanId). */
export function getSubscription(env, packageName, purchaseToken) {
  return playApi(
    env,
    `/applications/${encodeURIComponent(packageName)}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`,
  );
}

/** Produit ponctuel (ex. nova_premium_lifetime) : purchases.products.get. */
export function getProductPurchase(env, packageName, productId, purchaseToken) {
  return playApi(
    env,
    `/applications/${encodeURIComponent(packageName)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`,
  );
}

/**
 * Accusé de réception côté serveur (optionnel, AUTO_ACKNOWLEDGE=true).
 * Sans acknowledge sous 3 jours, Google rembourse et révoque automatiquement.
 * Le client peut aussi acknowledger lui-même ; l'opération est idempotente côté Google.
 */
export async function acknowledge(env, packageName, productId, purchaseToken, isSubscription) {
  const kind = isSubscription ? 'subscriptions' : 'products';
  await playApi(
    env,
    `/applications/${encodeURIComponent(packageName)}/purchases/${kind}/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`,
    { method: 'POST', body: {} },
  );
}

// Pour les tests locaux uniquement (réinitialise le cache OAuth).
export function _resetTokenCache() {
  cachedToken = null;
}
