import { Context, Hono } from 'hono';
import { sign } from 'hono/jwt';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { hashPassword, verifyPassword } from '../helpers/password';
import { GoogleTokenError, verifyGoogleIdToken, verifyFirebaseIdToken, JwksFetcher, fetchGoogleJwks, fetchFirebaseJwks } from '../helpers/google';

const auth = new Hono<{ Bindings: Env }>();

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const TOKEN_TTL_SECONDS = 60 * 60 * 24 * 30; // 30 hari

type UserRow = { id: number; nama: string; email: string; photo: string | null; password_hash?: string | null };

const issueToken = (c: { env: Env }, user: UserRow) =>
  sign(
    { sub: String(user.id), email: user.email, exp: Math.floor(Date.now() / 1000) + TOKEN_TTL_SECONDS },
    c.env.JWT_SECRET
  );

const publicUser = (u: UserRow) => ({ id: u.id, nama: u.nama, email: u.email, photo: u.photo ?? '' });

// POST /api/v1/auth/register  { name, email, password }
auth.post('/register', async (c) => {
  try {
    const body = await c.req.json().catch(() => ({}));
    const name = String(body.name ?? '').trim();
    const email = String(body.email ?? '').trim().toLowerCase();
    const password = String(body.password ?? '');

    if (!name) return apiResponse(c, 422, false, 'Nama wajib diisi', null);
    if (!EMAIL_RE.test(email)) return apiResponse(c, 422, false, 'Format email tidak valid', null);
    if (password.length < 8) return apiResponse(c, 422, false, 'Kata sandi minimal 8 karakter', null);

    const existing = await c.env.DB.prepare('SELECT id, password_hash FROM users WHERE email = ?')
      .bind(email)
      .first<{ id: number; password_hash: string | null }>();
    if (existing) {
      // Termasuk akun Google tanpa kata sandi: kata sandi tidak boleh dipasang
      // oleh orang yang hanya tahu emailnya. Pemiliknya masuk lewat Google.
      const message = existing.password_hash
        ? 'Email sudah terdaftar. Silakan masuk.'
        : 'Email ini terdaftar lewat Google. Silakan masuk dengan Google.';
      return apiResponse(c, 409, false, message, null);
    }

    const hash = await hashPassword(password);
    await c.env.DB.prepare('INSERT INTO users (name, email, photo, password_hash) VALUES (?, ?, ?, ?)')
      .bind(name, email, '', hash)
      .run();

    const user = await c.env.DB.prepare('SELECT id, name as nama, email, photo FROM users WHERE email = ?')
      .bind(email)
      .first<UserRow>();
    if (!user) return apiResponse(c, 500, false, 'Gagal membuat akun', null);

    const token = await issueToken(c, user);
    return apiResponse(c, 201, true, 'Akun berhasil dibuat', { user: publicUser(user), token });
  } catch (e) {
    console.error('auth/register failed', e);
    return apiResponse(c, 500, false, 'Gagal membuat akun', null);
  }
});

// POST /api/v1/auth/login  { email, password }
auth.post('/login', async (c) => {
  try {
    const body = await c.req.json().catch(() => ({}));
    const email = String(body.email ?? '').trim().toLowerCase();
    const password = String(body.password ?? '');
    if (!email || !password) return apiResponse(c, 422, false, 'Email dan kata sandi wajib diisi', null);

    const user = await c.env.DB.prepare(
      'SELECT id, name as nama, email, photo, password_hash FROM users WHERE email = ?'
    )
      .bind(email)
      .first<UserRow>();

    const ok = user?.password_hash ? await verifyPassword(password, user.password_hash) : false;
    if (!user || !ok) return apiResponse(c, 401, false, 'Email atau kata sandi salah', null);

    const token = await issueToken(c, user);
    return apiResponse(c, 200, true, 'Berhasil masuk', { user: publicUser(user), token });
  } catch (e) {
    console.error('auth/login failed', e);
    return apiResponse(c, 500, false, 'Gagal masuk', null);
  }
});

/** Bisa diganti di tes. */
export const googleKeys: { fetch: JwksFetcher } = { fetch: fetchGoogleJwks };
export const firebaseKeys: { fetch: JwksFetcher } = { fetch: fetchFirebaseJwks };

type Identity = { sub: string; email: string; name: string; picture: string };

/** Cari/buat pengguna dari identitas Google terverifikasi (sub = users.google_id), lalu balas { user, token }. */
const loginWithGoogleIdentity = async (c: Context<{ Bindings: Env }>, g: Identity) => {
  try {
    const db = c.env.DB;
    const cols = 'SELECT id, name as nama, email, photo, google_id FROM users';
    let user = await db.prepare(`${cols} WHERE google_id = ?`).bind(g.sub).first<UserRow & { google_id: string | null }>();
    if (!user) {
      const byEmail = await db.prepare(`${cols} WHERE email = ?`).bind(g.email).first<UserRow & { google_id: string | null }>();
      if (byEmail?.google_id && byEmail.google_id !== g.sub) {
        return apiResponse(c, 409, false, 'Email ini sudah terhubung ke akun Google lain', null);
      }
      if (byEmail) {
        // Google sudah memverifikasi email ini, jadi akun dengan email sama boleh ditautkan.
        await db.prepare(
          "UPDATE users SET google_id = ?, photo = CASE WHEN COALESCE(photo, '') = '' THEN ? ELSE photo END, updated_at = CURRENT_TIMESTAMP WHERE id = ?"
        ).bind(g.sub, g.picture, byEmail.id).run();
      } else {
        await db.prepare('INSERT INTO users (google_id, name, email, photo) VALUES (?, ?, ?, ?)')
          .bind(g.sub, g.name || 'Pengguna', g.email, g.picture)
          .run();
      }
      user = await db.prepare(`${cols} WHERE google_id = ?`).bind(g.sub).first<UserRow & { google_id: string | null }>();
    }
    if (!user) return apiResponse(c, 500, false, 'Gagal masuk dengan Google', null);
    const token = await issueToken(c, user);
    return apiResponse(c, 200, true, 'Berhasil masuk', { user: publicUser(user), token });
  } catch (e) {
    console.error('auth/google failed', e);
    return apiResponse(c, 500, false, 'Gagal masuk dengan Google', null);
  }
};

const verifyFailure = (c: Context<{ Bindings: Env }>, e: unknown) => {
  if (e instanceof GoogleTokenError) return apiResponse(c, 401, false, 'Token Google tidak valid', null);
  console.error('auth token jwks failed', e);
  return apiResponse(c, 503, false, 'Layanan Google tidak tersedia, coba lagi', null);
};

/**
 * Masuk dengan Google: body { id_token }. Token diverifikasi ke kunci publik Google
 * dan aud harus salah satu GOOGLE_CLIENT_IDS. Membalas { user, token } seperti /login.
 */
export const googleLogin = async (c: Context<{ Bindings: Env }>) => {
  const audiences = (c.env.GOOGLE_CLIENT_IDS ?? '').split(',').map((s) => s.trim()).filter(Boolean);
  if (audiences.length === 0) return apiResponse(c, 503, false, 'Masuk dengan Google belum dikonfigurasi', null);

  const body = await c.req.json().catch(() => ({}));
  const idToken = String(body?.id_token ?? body?.idToken ?? '');
  if (!idToken) return apiResponse(c, 401, false, 'Token Google diperlukan', null);

  try {
    return await loginWithGoogleIdentity(c, await verifyGoogleIdToken(idToken, audiences, googleKeys.fetch));
  } catch (e) {
    return verifyFailure(c, e);
  }
};

/** Masuk lewat Firebase Auth (Google): body { id_token } = Firebase ID token; aud = FIREBASE_PROJECT_ID. */
export const firebaseLogin = async (c: Context<{ Bindings: Env }>) => {
  const projectId = (c.env.FIREBASE_PROJECT_ID ?? '').trim();
  if (!projectId) return apiResponse(c, 503, false, 'Masuk dengan Google belum dikonfigurasi', null);

  const body = await c.req.json().catch(() => ({}));
  const idToken = String(body?.id_token ?? body?.idToken ?? '');
  if (!idToken) return apiResponse(c, 401, false, 'Token Google diperlukan', null);

  try {
    const f = await verifyFirebaseIdToken(idToken, projectId, firebaseKeys.fetch);
    // google_id tetap ID Google asli, jadi pengguna lama dikenali tanpa migrasi.
    return await loginWithGoogleIdentity(c, { ...f, sub: f.googleSub });
  } catch (e) {
    return verifyFailure(c, e);
  }
};

// POST /api/v1/auth/google  { id_token }
auth.post('/google', googleLogin);

// POST /api/v1/auth/firebase  { id_token }
auth.post('/firebase', firebaseLogin);

export default auth;
