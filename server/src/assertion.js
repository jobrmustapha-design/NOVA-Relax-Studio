// Assertion d'entitlement signée Ed25519 (optionnelle).
// Le serveur signe avec la clé privée (secret env) ; l'app embarque UNIQUEMENT la
// clé publique et peut ainsi mettre en cache un droit premium vérifiable hors-ligne,
// sans pouvoir le forger. Sans clé configurée, assertion = null (le client revalide en ligne).
//   ENTITLEMENT_SIGNING_KEY_PKCS8_B64 : clé privée Ed25519 au format PKCS8 DER, base64.
// Génération : voir server/README.md.
import { base64UrlEncode, log } from './util.js';

function b64ToBytes(b64) {
  const bin = atob(b64.replace(/\s+/g, ''));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/**
 * @returns {Promise<string|null>} JWT-like "header.payload.signature" (alg EdDSA), ou null.
 */
export async function signAssertion(env, entitlement, purchaseTokenHash) {
  const keyB64 = env.ENTITLEMENT_SIGNING_KEY_PKCS8_B64;
  if (!keyB64) return null;
  try {
    const nowSec = Math.floor(Date.now() / 1000);
    // Durée de vie courte : au plus 7 jours, et jamais au-delà de l'expiration réelle.
    const entitlementExpSec = entitlement.expiresAt
      ? Math.floor(Date.parse(entitlement.expiresAt) / 1000)
      : nowSec + 7 * 24 * 3600;
    const exp = Math.min(entitlementExpSec, nowSec + 7 * 24 * 3600);
    const header = base64UrlEncode(new TextEncoder().encode(JSON.stringify({ alg: 'EdDSA', typ: 'JWT' })));
    const payload = base64UrlEncode(
      new TextEncoder().encode(
        JSON.stringify({
          v: 1,
          entitled: entitlement.entitled,
          productId: entitlement.productId,
          basePlanId: entitlement.basePlanId,
          expiresAt: entitlement.expiresAt,
          // Lie l'assertion à ce purchaseToken sans l'exposer.
          tokenHash: purchaseTokenHash,
          iat: nowSec,
          exp,
        }),
      ),
    );
    const key = await crypto.subtle.importKey('pkcs8', b64ToBytes(keyB64), { name: 'Ed25519' }, false, ['sign']);
    const signature = await crypto.subtle.sign('Ed25519', key, new TextEncoder().encode(`${header}.${payload}`));
    return `${header}.${payload}.${base64UrlEncode(new Uint8Array(signature))}`;
  } catch (err) {
    // Une clé mal configurée ne doit pas casser la validation elle-même.
    log('assertion_signing_failed', { message: String(err?.message || err) });
    return null;
  }
}
