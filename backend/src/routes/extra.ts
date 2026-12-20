import { Context, Hono } from 'hono';
import { verify } from 'hono/jwt';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';

const extra = new Hono<{ Bindings: Env }>();

// GET /api/v1/event
extra.get('/event', async (c) => {
  try {
    const { results } = await c.env.DB.prepare('SELECT * FROM event ORDER BY tanggal_event ASC').all();
    return apiResponse(c, 200, true, 'Success', results || []);
  } catch (e: any) {
    return apiResponse(c, 200, true, 'Success', []);
  }
});

/** id pengguna dari Bearer JWT bila ada dan sah; 0 untuk tamu. */
const viewerId = async (c: Context<{ Bindings: Env }>) => {
  const header = c.req.header('Authorization') ?? '';
  if (!header.startsWith('Bearer ')) return 0;
  try {
    const payload = await verify(header.slice(7).trim(), c.env.JWT_SECRET, 'HS256');
    const id = Number(payload.sub);
    return Number.isInteger(id) && id > 0 ? id : 0;
  } catch {
    return 0;
  }
};

const NOTIF_COLS = 'id, judul, pesan, tipe, created_at';
const NOTIF_VISIBLE = '(user_id IS NULL OR (user_id = ?1 AND ?1 > 0))';

// GET /api/v1/notif/:id — siaran + notifikasi milik pengguna yang login (JWT).
// :id di path diabaikan (dulu dipakai app); pemilik diambil dari token.
extra.get('/notif/:id', async (c) => {
  try {
    const me = await viewerId(c);
    const { results } = await c.env.DB.prepare(
      `SELECT ${NOTIF_COLS} FROM notifikasi WHERE ${NOTIF_VISIBLE} ORDER BY id DESC LIMIT 20`
    ).bind(me).all();
    return apiResponse(c, 200, true, 'Daftar notifikasi', results || []);
  } catch (e) {
    console.error('notif/list failed', e);
    return apiResponse(c, 500, false, 'Gagal memuat notifikasi', []);
  }
});

// GET /api/v1/notif/detail/:id
extra.get('/notif/detail/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return apiResponse(c, 404, false, 'Notifikasi tidak ditemukan', null);
  try {
    const me = await viewerId(c);
    const item = await c.env.DB.prepare(
      `SELECT ${NOTIF_COLS} FROM notifikasi WHERE id = ?2 AND ${NOTIF_VISIBLE}`
    ).bind(me, id).first();
    if (!item) return apiResponse(c, 404, false, 'Notifikasi tidak ditemukan', null);
    return apiResponse(c, 200, true, 'Detail notifikasi', item);
  } catch (e) {
    console.error('notif/detail failed', e);
    return apiResponse(c, 500, false, 'Gagal memuat notifikasi', null);
  }
});

// POST /api/v1/fcm and /api/v1/fcm/set
const handleFcm = async (c: any) => {
  try {
    const body = await c.req.json();
    const token = body.token || body.fcm_token;
    if (token) {
      await c.env.DB.prepare(
        'INSERT INTO fcm_tokens (token, device_type) VALUES (?, ?) ON CONFLICT(token) DO NOTHING'
      ).bind(token, body.device_type || 'android').run();
    }
    return apiResponse(c, 200, true, 'FCM token berhasil disimpan', { token });
  } catch (e: any) {
    return apiResponse(c, 200, true, 'FCM token diterima', null);
  }
};
extra.post('/fcm', handleFcm);
extra.post('/fcm/set', handleFcm);

export default extra;
