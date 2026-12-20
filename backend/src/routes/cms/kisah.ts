import { Hono } from 'hono';
import { Env } from '../../types/env';
import { apiResponse } from '../../helpers/response';
import { dashboardAdminAuth } from '../../middleware/dashboardAdminAuth';

const cmsKisah = new Hono<{ Bindings: Env }>();
cmsKisah.use('*', dashboardAdminAuth);

type StoryInput = {
  kategori_id?: number;
  slug?: string;
  judul?: string;
  ringkasan?: string;
  isi?: string;
  rujukan?: string;
  editorial_reviewed?: boolean;
};

cmsKisah.get('/kategori', async (c) => {
  const { results } = await c.env.DB.prepare(
    'SELECT id, slug, nama FROM kisah_kategori ORDER BY urutan, id'
  ).all();
  return apiResponse(c, 200, true, 'Success', results || []);
});

cmsKisah.get('/', async (c) => {
  const { results } = await c.env.DB.prepare(`
    SELECT s.id, s.slug, s.status, s.kategori_id, s.updated_at,
      k.nama AS kategori_nama, t.judul, t.ringkasan, t.isi, t.rujukan
    FROM kisah s JOIN kisah_kategori k ON k.id = s.kategori_id
    LEFT JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    ORDER BY s.updated_at DESC, s.id DESC
  `).all();
  return apiResponse(c, 200, true, 'Success', results || []);
});

cmsKisah.get('/:id', async (c) => {
  const row = await c.env.DB.prepare(`
    SELECT s.id, s.slug, s.status, s.kategori_id, s.updated_at,
      t.judul, t.ringkasan, t.isi, t.rujukan
    FROM kisah s LEFT JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    WHERE s.id = ?
  `).bind(c.req.param('id')).first();
  return row ? apiResponse(c, 200, true, 'Success', row)
    : apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
});

function validate(body: StoryInput): string | null {
  if (!Number.isInteger(body.kategori_id) || (body.kategori_id || 0) < 1) return 'Kategori wajib dipilih';
  if (!body.slug?.trim() || !/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(body.slug.trim())) return 'Slug wajib berupa huruf kecil, angka, dan tanda hubung';
  if (!body.judul?.trim()) return 'Judul wajib diisi';
  return null;
}

cmsKisah.post('/', async (c) => {
  const body = await c.req.json<StoryInput>();
  const error = validate(body);
  if (error) return apiResponse(c, 400, false, error, null);
  const category = await c.env.DB.prepare('SELECT id FROM kisah_kategori WHERE id = ?').bind(body.kategori_id).first();
  if (!category) return apiResponse(c, 400, false, 'Kategori tidak ditemukan', null);
  try {
    const result = await c.env.DB.prepare(
      'INSERT INTO kisah (kategori_id, slug) VALUES (?, ?)'
    ).bind(body.kategori_id, body.slug!.trim()).run();
    const id = result.meta.last_row_id;
    await c.env.DB.prepare(`
      INSERT INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan)
      VALUES (?, 'id', ?, ?, ?, ?)
    `).bind(id, body.judul!.trim(), body.ringkasan?.trim() || '', body.isi?.trim() || '', body.rujukan?.trim() || '').run();
    return apiResponse(c, 201, true, 'Draf kisah disimpan', { id });
  } catch (e: any) {
    if (e.message?.includes('UNIQUE')) return apiResponse(c, 409, false, 'Slug sudah digunakan', null);
    throw e;
  }
});

cmsKisah.put('/:id', async (c) => {
  const id = Number(c.req.param('id'));
  const body = await c.req.json<StoryInput>();
  const error = validate(body);
  if (error) return apiResponse(c, 400, false, error, null);
  const story = await c.env.DB.prepare('SELECT status FROM kisah WHERE id = ?').bind(id).first<{ status: string }>();
  if (!story) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  const category = await c.env.DB.prepare('SELECT id FROM kisah_kategori WHERE id = ?').bind(body.kategori_id).first();
  if (!category) return apiResponse(c, 400, false, 'Kategori tidak ditemukan', null);
  if (story.status === 'published' && (!body.isi?.trim() || !body.rujukan?.trim())) {
    return apiResponse(c, 400, false, 'Isi dan rujukan wajib untuk kisah terbit', null);
  }
  if (story.status === 'published' && !body.editorial_reviewed) {
    return apiResponse(c, 400, false, 'Perubahan kisah terbit harus diperiksa kembali', null);
  }
  try {
    await c.env.DB.batch([
      c.env.DB.prepare(`UPDATE kisah SET kategori_id = ?, slug = ?, updated_at = CURRENT_TIMESTAMP,
        reviewed_at = CASE WHEN status = 'published' THEN CURRENT_TIMESTAMP ELSE reviewed_at END WHERE id = ?`)
        .bind(body.kategori_id, body.slug!.trim(), id),
      c.env.DB.prepare(`UPDATE kisah_terjemahan SET judul = ?, ringkasan = ?, isi = ?, rujukan = ?
        WHERE kisah_id = ? AND locale = 'id'`)
        .bind(body.judul!.trim(), body.ringkasan?.trim() || '', body.isi?.trim() || '', body.rujukan?.trim() || '', id),
    ]);
    return apiResponse(c, 200, true, 'Kisah diperbarui', null);
  } catch (e: any) {
    if (e.message?.includes('UNIQUE')) return apiResponse(c, 409, false, 'Slug sudah digunakan', null);
    throw e;
  }
});

cmsKisah.post('/:id/publish', async (c) => {
  const id = Number(c.req.param('id'));
  const body: { editorial_reviewed?: boolean } =
    await c.req.json<{ editorial_reviewed?: boolean }>().catch(() => ({}));
  if (!body.editorial_reviewed) {
    return apiResponse(c, 400, false, 'Pemeriksaan editorial wajib dikonfirmasi', null);
  }
  const story = await c.env.DB.prepare(`SELECT t.judul, t.isi, t.rujukan
    FROM kisah s JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    WHERE s.id = ?`).bind(id).first<{ judul: string; isi: string; rujukan: string }>();
  if (!story) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  if (!story.judul?.trim() || !story.isi?.trim() || !story.rujukan?.trim()) {
    return apiResponse(c, 400, false, 'Judul, isi, dan rujukan wajib sebelum terbit', null);
  }
  await c.env.DB.prepare(`UPDATE kisah SET status = 'published',
    reviewed_at = CURRENT_TIMESTAMP, published_at = COALESCE(published_at, CURRENT_TIMESTAMP),
    updated_at = CURRENT_TIMESTAMP WHERE id = ?`).bind(id).run();
  return apiResponse(c, 200, true, 'Kisah diterbitkan', null);
});

cmsKisah.post('/:id/unpublish', async (c) => {
  const result = await c.env.DB.prepare(
    `UPDATE kisah SET status = 'draft', updated_at = CURRENT_TIMESTAMP WHERE id = ?`
  ).bind(c.req.param('id')).run();
  return result.meta.changes ? apiResponse(c, 200, true, 'Kisah dijadikan draf', null)
    : apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
});

export default cmsKisah;
