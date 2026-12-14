// Test local sans réseau ni secret réel : fetch est simulé, les clés sont éphémères.
// Lancer : node test/smoke.mjs   (depuis server/)
import assert from 'node:assert';
import worker from '../src/index.js';
import { _resetTokenCache } from '../src/googlePlay.js';
import { evaluateSubscription } from '../src/entitlement.js';

// --- Clés éphémères de test -------------------------------------------------
const rsa = await crypto.subtle.generateKey(
  { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
  true, ['sign', 'verify'],
);
const rsaDer = Buffer.from(await crypto.subtle.exportKey('pkcs8', rsa.privateKey)).toString('base64');
const rsaPem = `-----BEGIN PRIVATE KEY-----\n${rsaDer.match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n`;
const ed = await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']);
const edDerB64 = Buffer.from(await crypto.subtle.exportKey('pkcs8', ed.privateKey)).toString('base64');

// --- KV simulé ---------------------------------------------------------------
const kvStore = new Map();
const kv = {
  async put(k, v) { kvStore.set(k, v); },
  async get(k) { const v = kvStore.get(k); return v ? JSON.parse(v) : null; },
};

const env = {
  PACKAGE_NAME: 'com.elaprint.novarelax',
  GOOGLE_SERVICE_ACCOUNT_EMAIL: 'test@example.iam.gserviceaccount.com',
  GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY: rsaPem,
  ENTITLEMENT_SIGNING_KEY_PKCS8_B64: edDerB64,
  RTDN_SHARED_SECRET: 'secret-de-test-uniquement',
  ENTITLEMENTS: kv,
};

// --- Réponses Google simulées -------------------------------------------------
const future = new Date(Date.now() + 30 * 24 * 3600 * 1000).toISOString();
const past = new Date(Date.now() - 24 * 3600 * 1000).toISOString();
let subState = 'SUBSCRIPTION_STATE_ACTIVE';
let subExpiry = future;
globalThis.fetch = async (url) => {
  const u = String(url);
  if (u.includes('oauth2.googleapis.com/token')) {
    return Response.json({ access_token: 'fake', expires_in: 3600 });
  }
  if (u.includes('/purchases/subscriptionsv2/tokens/')) {
    return Response.json({
      subscriptionState: subState,
      acknowledgementState: 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED',
      latestOrderId: 'GPA.0000-0000-0000-00000',
      externalAccountIdentifiers: { obfuscatedExternalAccountId: 'hash-install-1' },
      lineItems: [{
        productId: 'nova_premium', expiryTime: subExpiry,
        offerDetails: { basePlanId: 'annual' },
        autoRenewingPlan: { autoRenewEnabled: true },
      }],
    });
  }
  if (u.includes('/purchases/products/nova_premium_lifetime/tokens/')) {
    return Response.json({ purchaseState: 0, acknowledgementState: 1, orderId: 'GPA.1111', quantity: 1 });
  }
  return new Response('not found', { status: 404 });
};

const post = (path, body) => worker.fetch(
  new Request(`https://worker.test${path}`, {
    method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
  }),
  env,
);

// 1. Santé
assert.equal((await worker.fetch(new Request('https://worker.test/healthz'), env)).status, 200);

// 2. Abonnement actif + assertion Ed25519 vérifiable avec la seule clé publique
let res = await post('/v1/validate', { productId: 'nova_premium', purchaseToken: 'token-abonnement-test-123' });
let data = await res.json();
assert.equal(res.status, 200);
assert.equal(data.entitled, true);
assert.equal(data.basePlanId, 'annual');
assert.ok(data.assertion, 'assertion signée attendue');
const [h, p, s] = data.assertion.split('.');
const ok = await crypto.subtle.verify(
  'Ed25519', ed.publicKey,
  Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64'),
  new TextEncoder().encode(`${h}.${p}`),
);
assert.equal(ok, true, 'signature Ed25519 invalide');
assert.ok(!JSON.stringify([...kvStore.keys()]).includes('token-abonnement'), 'token en clair dans KV !');

// 3. Mauvais compte (anti-partage de token)
res = await post('/v1/validate', {
  productId: 'nova_premium', purchaseToken: 'token-abonnement-test-123',
  expectedObfuscatedAccountId: 'autre-compte',
});
assert.equal(res.status, 403);

// 4. Produit à vie
res = await post('/v1/validate', { productId: 'nova_premium_lifetime', purchaseToken: 'token-lifetime-test-123' });
data = await res.json();
assert.equal(data.entitled, true);
assert.equal(data.expiresAt, null);

// 5. Produit inconnu refusé sans appel Google
res = await post('/v1/validate', { productId: 'produit_pirate', purchaseToken: 'token-quelconque-123' });
assert.equal(res.status, 400);

// 6. Logique d'états : annulé mais non expiré = accès ; expiré / on-hold = pas d'accès
const mk = (state, expiry) => evaluateSubscription(
  { subscriptionState: state, lineItems: [{ productId: 'nova_premium', expiryTime: expiry, offerDetails: { basePlanId: 'monthly' } }] },
  ['nova_premium'], ['monthly', 'annual'],
).entitled;
assert.equal(mk('SUBSCRIPTION_STATE_CANCELED', future), true);
assert.equal(mk('SUBSCRIPTION_STATE_CANCELED', past), false);
assert.equal(mk('SUBSCRIPTION_STATE_ON_HOLD', future), false);
assert.equal(mk('SUBSCRIPTION_STATE_IN_GRACE_PERIOD', future), true);
assert.equal(mk('SUBSCRIPTION_STATE_EXPIRED', past), false);

// 7. RTDN : sans secret = 401 ; notification test authentifiée = 200
const rtdnBody = (notif) => ({
  message: { data: Buffer.from(JSON.stringify(notif)).toString('base64'), messageId: '1' },
  subscription: 'projects/test/subscriptions/rtdn',
});
res = await post('/v1/rtdn', rtdnBody({ packageName: 'com.elaprint.novarelax', testNotification: { version: '1.0' } }));
assert.equal(res.status, 401);
res = await post('/v1/rtdn?token=secret-de-test-uniquement',
  rtdnBody({ packageName: 'com.elaprint.novarelax', testNotification: { version: '1.0' } }));
assert.equal(res.status, 200);

// 8. RTDN renouvellement : revalidation Google + persistance KV
res = await post('/v1/rtdn?token=secret-de-test-uniquement', rtdnBody({
  packageName: 'com.elaprint.novarelax',
  subscriptionNotification: { notificationType: 2, purchaseToken: 'token-abonnement-test-123', subscriptionId: 'nova_premium' },
}));
assert.equal(res.status, 200);
assert.equal((await res.json()).entitled, true);

// 9. RTDN voided (remboursement) : révocation immédiate lisible via /v1/entitlement
res = await post('/v1/rtdn?token=secret-de-test-uniquement', rtdnBody({
  packageName: 'com.elaprint.novarelax',
  voidedPurchaseNotification: { purchaseToken: 'token-lifetime-test-123', orderId: 'GPA.1111', productType: 2, refundType: 1 },
}));
assert.equal(res.status, 200);
res = await post('/v1/entitlement', { purchaseToken: 'token-lifetime-test-123' });
data = await res.json();
assert.equal(data.entitled, false);
assert.equal(data.state, 'VOIDED');

// 10. RTDN sans aucune auth configurée : fail-closed 503
res = await worker.fetch(
  new Request('https://worker.test/v1/rtdn', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify(rtdnBody({ packageName: 'com.elaprint.novarelax', testNotification: {} })),
  }),
  { PACKAGE_NAME: 'com.elaprint.novarelax' },
);
assert.equal(res.status, 503);

_resetTokenCache();
console.log('SMOKE OK — 10 scénarios verts (validation, assertion, anti-partage, RTDN, révocation, fail-closed)');
