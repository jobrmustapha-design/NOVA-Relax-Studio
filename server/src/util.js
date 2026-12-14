// Utilitaires sans dépendance (WebCrypto + TextEncoder, dispo Workers et Node >= 18).

export function jsonResponse(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
    },
  });
}

export function base64UrlEncode(bytes) {
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function base64UrlDecode(str) {
  const b64 = str.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(str.length / 4) * 4, '=');
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export function base64DecodeToString(b64) {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

/** SHA-256 hex. Sert à ne JAMAIS stocker/loguer un purchaseToken en clair. */
export async function sha256Hex(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** Comparaison à temps constant (longueurs différentes => false, sans court-circuit sur le contenu). */
export function timingSafeEqual(a, b) {
  const ea = new TextEncoder().encode(String(a));
  const eb = new TextEncoder().encode(String(b));
  let diff = ea.length ^ eb.length;
  const len = Math.max(ea.length, eb.length);
  for (let i = 0; i < len; i++) diff |= (ea[i % ea.length] || 0) ^ (eb[i % eb.length] || 0);
  return diff === 0;
}

/** Lit un corps JSON avec plafond de taille. Lève {status, code} en cas d'erreur client. */
export async function readJsonBody(request, maxBytes = 16384) {
  const declared = Number(request.headers.get('content-length') || 0);
  if (declared > maxBytes) throw httpError(413, 'body_too_large');
  const text = await request.text();
  if (text.length > maxBytes) throw httpError(413, 'body_too_large');
  if (!text) throw httpError(400, 'empty_body');
  try {
    return JSON.parse(text);
  } catch {
    throw httpError(400, 'invalid_json');
  }
}

export function httpError(status, code, message) {
  const err = new Error(message || code);
  err.status = status;
  err.code = code;
  return err;
}

/** Log structuré SANS secret : ne jamais passer de purchaseToken / clé ici. */
export function log(event, fields = {}) {
  console.log(JSON.stringify({ event, ...fields }));
}
