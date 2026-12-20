import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { userAuth, UserVars } from '../middleware/userAuth';
import { googleLogin } from './auth';

const profile = new Hono<{ Bindings: Env; Variables: UserVars }>();

const MAX_NAME = 80;
const MAX_PHOTO = 500;

// PUT /api/v1/profile/:id — hanya pemilik akun (JWT) yang boleh mengubah profilnya.
// Body { nama, photo }. photo kosong/tidak ada = foto lama dipertahankan.
profile.put('/:id', userAuth, async (c) => {
  const userId = c.get('userId');
  if (Number(c.req.param('id')) !== userId) {
    return apiResponse(c, 403, false, 'Tidak boleh mengubah profil pengguna lain', null);
  }
  const body = await c.req.json().catch(() => null);
  if (!body || typeof body !== 'object') return apiResponse(c, 422, false, 'Data profil tidak valid', null);

  const nama = String(body.nama ?? body.name ?? '').trim();
  const photo = String(body.photo ?? '').trim();
  if (!nama || nama.length > MAX_NAME) {
    return apiResponse(c, 422, false, `Nama wajib diisi, maksimal ${MAX_NAME} karakter`, null);
  }
  if (photo && (photo.length > MAX_PHOTO || !/^https:\/\//.test(photo))) {
    return apiResponse(c, 422, false, 'Alamat foto tidak valid', null);
  }

  try {
    await c.env.DB.prepare(
      `UPDATE users SET name = ?, photo = CASE WHEN ? = '' THEN photo ELSE ? END,
         updated_at = CURRENT_TIMESTAMP WHERE id = ?`
    ).bind(nama, photo, photo, userId).run();
    const user = await c.env.DB.prepare('SELECT id, name as nama, email, photo FROM users WHERE id = ?')
      .bind(userId)
      .first();
    if (!user) return apiResponse(c, 404, false, 'Pengguna tidak ditemukan', null);
    return apiResponse(c, 200, true, 'Profil berhasil diperbarui', user);
  } catch (e) {
    console.error('profile/put failed', e);
    return apiResponse(c, 500, false, 'Gagal memperbarui profil', null);
  }
});

const PHOTO_TYPES: Record<string, string> = { 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp' };
const MAX_PHOTO_BYTES = 2 * 1024 * 1024;

// POST /api/v1/profile/photo — unggah foto profil (body = byte gambar, Content-Type
// image/png|jpeg|webp, maks 2 MB) ke R2; disajikan lewat /media/avatar/...
// Pengganti unggahan langsung dari app ke object storage dengan kunci di dalam APK.
profile.post('/photo', userAuth, async (c) => {
  const userId = c.get('userId');
  const type = (c.req.header('Content-Type') ?? '').split(';')[0].trim().toLowerCase();
  const ext = PHOTO_TYPES[type];
  if (!ext) return apiResponse(c, 415, false, 'Foto harus PNG, JPEG, atau WebP', null);
  if (!c.env.MEDIA_BUCKET) return apiResponse(c, 503, false, 'Penyimpanan foto belum dikonfigurasi', null);

  const bytes = await c.req.arrayBuffer();
  if (bytes.byteLength === 0 || bytes.byteLength > MAX_PHOTO_BYTES) {
    return apiResponse(c, 413, false, 'Ukuran foto maksimal 2 MB', null);
  }
  try {
    const key = `avatar/${userId}-${Date.now()}.${ext}`;
    await c.env.MEDIA_BUCKET.put(key, bytes, { httpMetadata: { contentType: type } });
    const url = `${new URL(c.req.url).origin}/media/${key}`;
    await c.env.DB.prepare('UPDATE users SET photo = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?')
      .bind(url, userId)
      .run();
    const user = await c.env.DB.prepare('SELECT id, name as nama, email, photo FROM users WHERE id = ?')
      .bind(userId)
      .first();
    return apiResponse(c, 200, true, 'Foto profil diperbarui', user);
  } catch (e) {
    console.error('profile/photo failed', e);
    return apiResponse(c, 500, false, 'Gagal mengunggah foto', null);
  }
});

// POST /api/v1/profile — dulu membuat akun dari email tanpa verifikasi.
// Sekarang sama dengan POST /auth/google: wajib { id_token } dari Google.
profile.post('/', googleLogin);

export default profile;
