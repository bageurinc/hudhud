import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { reqLang } from '../helpers/translate';

const kisah = new Hono<{ Bindings: Env }>();

kisah.get('/kategori', async (c) => {
  const { results } = await c.env.DB.prepare(
    'SELECT id, slug, nama FROM kisah_kategori ORDER BY urutan, id'
  ).all();
  return apiResponse(c, 200, true, 'Success', results || []);
});

kisah.get('/', async (c) => {
  const page = Math.max(1, Number.parseInt(c.req.query('page') || '1', 10) || 1);
  const limit = Math.min(50, Math.max(1, Number.parseInt(c.req.query('limit') || '10', 10) || 10));
  const kategori = c.req.query('kategori');
  // ?lang=xx: terjemahan dari kisah_terjemahan(locale) bila ada, kalau tidak Indonesia. Tanpa ?lang, join ke locale kosong tidak pernah cocok.
  const lang = reqLang(c) ?? '';
  const params: unknown[] = [lang];
  const filter = kategori ? ' AND k.slug = ?' : '';
  if (kategori) params.push(kategori);
  const base = `FROM kisah s JOIN kisah_kategori k ON k.id = s.kategori_id
    JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    LEFT JOIN kisah_terjemahan tl ON tl.kisah_id = s.id AND tl.locale = ?
    WHERE s.status = 'published'${filter}`;
  const totalRow = await c.env.DB.prepare(`SELECT COUNT(*) AS total ${base}`).bind(...params).first<{ total: number }>();
  const { results } = await c.env.DB.prepare(
    `SELECT s.id, s.slug, s.published_at, k.slug AS kategori_slug,
      k.nama AS kategori_nama, COALESCE(tl.judul, t.judul) AS judul,
      COALESCE(tl.ringkasan, t.ringkasan) AS ringkasan,
      CASE WHEN tl.kisah_id IS NULL THEN 'id' ELSE tl.locale END AS bahasa ${base}
      ORDER BY s.published_at DESC, s.id DESC LIMIT ? OFFSET ?`
  ).bind(...params, limit, (page - 1) * limit).all();
  const total = totalRow?.total || 0;
  return apiResponse(c, 200, true, 'Success', results || [], {
    page, limit, total, totalPages: Math.ceil(total / limit),
  });
});

kisah.get('/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  const row = await c.env.DB.prepare(`
    SELECT s.id, s.slug, s.published_at, k.slug AS kategori_slug,
      k.nama AS kategori_nama, COALESCE(tl.judul, t.judul) AS judul,
      COALESCE(tl.ringkasan, t.ringkasan) AS ringkasan, COALESCE(tl.isi, t.isi) AS isi,
      COALESCE(tl.rujukan, t.rujukan) AS rujukan,
      CASE WHEN tl.kisah_id IS NULL THEN 'id' ELSE tl.locale END AS bahasa
    FROM kisah s JOIN kisah_kategori k ON k.id = s.kategori_id
    JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    LEFT JOIN kisah_terjemahan tl ON tl.kisah_id = s.id AND tl.locale = ?
    WHERE s.id = ? AND s.status = 'published'
  `).bind(reqLang(c) ?? '', id).first();
  if (!row) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  return apiResponse(c, 200, true, 'Success', row);
});

export default kisah;
