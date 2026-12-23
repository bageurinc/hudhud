// Verifikasi Google ID token (RS256) dengan kunci publik Google.
// https://developers.google.com/identity/sign-in/android/backend-auth
const JWKS_URL = 'https://www.googleapis.com/oauth2/v3/certs';
const ISSUERS = new Set(['accounts.google.com', 'https://accounts.google.com']);

export type GoogleJwk = JsonWebKey & { kid: string };
export type JwksFetcher = () => Promise<GoogleJwk[]>;

export type GoogleIdentity = { sub: string; email: string; name: string; picture: string };

/** Token Firebase: `sub` = uid Firebase, `googleSub` = ID Google asli (cocok dengan users.google_id lama). */
export type FirebaseIdentity = GoogleIdentity & { googleSub: string };

const FIREBASE_JWKS_URL = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

const caches = new Map<string, { keys: GoogleJwk[]; until: number }>();

/** Kunci publik, disimpan di memori isolate sesuai Cache-Control max-age. */
const jwksFetcher = (url: string): JwksFetcher => async () => {
  const hit = caches.get(url);
  if (hit && hit.until > Date.now()) return hit.keys;
  const res = await fetch(url);
  if (!res.ok) throw new Error(`JWKS HTTP ${res.status}`);
  const body = (await res.json()) as { keys?: GoogleJwk[] };
  const maxAge = Number(/max-age=(\d+)/.exec(res.headers.get('cache-control') ?? '')?.[1] ?? 3600);
  const keys = body.keys ?? [];
  caches.set(url, { keys, until: Date.now() + maxAge * 1000 });
  return keys;
};
export const fetchGoogleJwks = jwksFetcher(JWKS_URL);
export const fetchFirebaseJwks = jwksFetcher(FIREBASE_JWKS_URL);

const b64urlBytes = (s: string) => {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/');
  return Uint8Array.from(atob(b64 + '='.repeat((4 - (b64.length % 4)) % 4)), (c) => c.charCodeAt(0));
};
const b64urlJson = (s: string) => JSON.parse(new TextDecoder().decode(b64urlBytes(s)));

export class GoogleTokenError extends Error {}

/**
 * Kembalikan identitas pengguna bila token sah: tanda tangan cocok dengan kunci
 * Google, iss Google, aud salah satu [audiences], belum kedaluwarsa, email terverifikasi.
 */
export async function verifyGoogleIdToken(
  token: string,
  audiences: string[],
  fetchKeys: JwksFetcher = fetchGoogleJwks,
  nowSec: number = Math.floor(Date.now() / 1000),
  issuers: Set<string> = ISSUERS
): Promise<GoogleIdentity & { claims: any }> {
  const parts = token.split('.');
  if (parts.length !== 3) throw new GoogleTokenError('format token');
  let header: any;
  let payload: any;
  try {
    header = b64urlJson(parts[0]);
    payload = b64urlJson(parts[1]);
  } catch {
    throw new GoogleTokenError('format token');
  }
  if (header.alg !== 'RS256' || typeof header.kid !== 'string') throw new GoogleTokenError('alg');

  const jwk = (await fetchKeys()).find((k) => k.kid === header.kid);
  if (!jwk) throw new GoogleTokenError('kid tidak dikenal');
  const key = await crypto.subtle.importKey(
    'jwk',
    { kty: jwk.kty, n: jwk.n, e: jwk.e, alg: 'RS256', ext: true },
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify']
  );
  const ok = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    b64urlBytes(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`)
  );
  if (!ok) throw new GoogleTokenError('tanda tangan');

  if (!issuers.has(payload.iss)) throw new GoogleTokenError('iss');
  if (!audiences.includes(payload.aud)) throw new GoogleTokenError('aud');
  if (typeof payload.exp !== 'number' || payload.exp < nowSec) throw new GoogleTokenError('kedaluwarsa');
  if (typeof payload.sub !== 'string' || !payload.sub) throw new GoogleTokenError('sub');
  if (typeof payload.email !== 'string' || payload.email_verified !== true) {
    throw new GoogleTokenError('email belum terverifikasi');
  }
  return {
    sub: payload.sub,
    email: payload.email.trim().toLowerCase(),
    name: String(payload.name ?? '').trim(),
    picture: String(payload.picture ?? ''),
    claims: payload,
  };
}

/** Firebase ID token: iss `https://securetoken.google.com/<projectId>`, aud = projectId, masuk lewat Google. */
export async function verifyFirebaseIdToken(
  token: string,
  projectId: string,
  fetchKeys: JwksFetcher = fetchFirebaseJwks,
  nowSec?: number
): Promise<FirebaseIdentity> {
  const { claims, ...id } = await verifyGoogleIdToken(
    token,
    [projectId],
    fetchKeys,
    nowSec,
    new Set([`https://securetoken.google.com/${projectId}`])
  );
  const googleSub = claims?.firebase?.identities?.['google.com']?.[0];
  if (claims?.firebase?.sign_in_provider !== 'google.com' || typeof googleSub !== 'string') {
    throw new GoogleTokenError('bukan login Google');
  }
  return { ...id, googleSub };
}
