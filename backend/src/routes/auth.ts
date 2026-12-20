import { Hono } from 'hono';
import { sign } from 'hono/jwt';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { hashPassword, verifyPassword } from '../helpers/password';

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
    if (existing?.password_hash) {
      return apiResponse(c, 409, false, 'Email sudah terdaftar. Silakan masuk.', null);
    }

    const hash = await hashPassword(password);
    if (existing) {
      // Akun lama (mis. dari Google) belum punya kata sandi: tambahkan.
      await c.env.DB.prepare(
        'UPDATE users SET name = ?, password_hash = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?'
      ).bind(name, hash, existing.id).run();
    } else {
      await c.env.DB.prepare('INSERT INTO users (name, email, photo, password_hash) VALUES (?, ?, ?, ?)')
        .bind(name, email, '', hash)
        .run();
    }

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

export default auth;
